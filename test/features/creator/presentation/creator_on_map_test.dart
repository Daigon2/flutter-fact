import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_on_map.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_story_images.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// Der Creator auf der Hauptkarte (P107, Teil 2): „Hier weiß ich was“ nach
/// einem langen Druck und die eigenen Geschichten als blasse Ballons.
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  late FakePressMap map;
  late List<CreatorSpotEntry> opened;
  setUp(() {
    phone = CreatorHarness();
    map = FakePressMap();
    opened = <CreatorSpotEntry>[];
  });

  late ValueNotifier<bool> isFree;
  setUp(() => isFree = ValueNotifier<bool>(true));
  tearDown(() => isFree.dispose());

  /// Ob die Karte der sichtbare Reiter ist, wie in der `StatefulShellRoute`.
  late ValueNotifier<bool> isTabShown;
  setUp(() => isTabShown = ValueNotifier<bool>(true));
  tearDown(() => isTabShown.dispose());

  Widget prompt() => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[isFree, isTabShown]),
    builder: (_, _) => Offstage(
      offstage: !isTabShown.value,
      child: TickerMode(
        enabled: isTabShown.value,
        child: CreatorMapPrompt(isEnabled: isFree.value, onOpen: opened.add),
      ),
    ),
  );

  group('Hier weiß ich was', () {
    testWidgets('steht nach einem langen Druck an der Stelle und führt mit ihr '
        'in den Creator', (tester) async {
      await phone.pump(tester, child: prompt(), host: map);
      expect(find.byKey(CreatorMapPrompt.openKey), findsNothing);

      await map.press(tester, latitude: 48.15, longitude: 11.55);
      final CreatorBalloon balloon = tester.widget(find.byType(CreatorBalloon));
      final Offset at = tester.getTopLeft(find.byType(CreatorBalloon));
      // 0,05 Grad sind 50 Punkte, also 250 | 350.
      expect(at.dx + balloon.size.width / 2, closeTo(250, 0.5));
      expect(at.dy + balloon.groundY, closeTo(350, 0.5));

      await tester.tap(find.byKey(CreatorMapPrompt.openKey));
      await tester.pumpAndSettle();
      expect(
        opened.single.place,
        const StoryPlace(latitude: 48.15, longitude: 11.55),
      );
      expect(opened.single.isExact, isTrue);
      expect(find.byKey(CreatorMapPrompt.openKey), findsNothing);
    });

    testWidgets('auch ein Tipp auf den Ballon öffnet', (tester) async {
      await phone.pump(tester, child: prompt(), host: map);
      await map.press(tester);
      final CreatorBalloon balloon = tester.widget(find.byType(CreatorBalloon));
      await tester.tapAt(Offset(200, 400 - balloon.groundY + balloon.headY));
      expect(opened, hasLength(1));
    });

    testWidgets('aus der Ferne ist die Stelle nicht genau', (tester) async {
      map.zoom = 12;
      await phone.pump(tester, child: prompt(), host: map);
      await map.press(tester);
      await tester.tap(find.byKey(CreatorMapPrompt.openKey));
      expect(opened.single.isExact, isFalse);
    });

    testWidgets('wandert mit der Karte und geht mit ihr aus dem Bild', (
      tester,
    ) async {
      await phone.pump(tester, child: prompt(), host: map);
      await map.press(tester);
      final double before = tester.getTopLeft(find.byType(CreatorBalloon)).dy;
      await map.moveTo(tester, latitude: 48.15);
      expect(
        tester.getTopLeft(find.byType(CreatorBalloon)).dy - before,
        closeTo(50, 0.5),
      );
      await map.moveTo(tester, latitude: 49.1);
      expect(find.byType(CreatorBalloon), findsNothing);
      await map.moveTo(tester, latitude: 48.1);
      expect(find.byType(CreatorBalloon), findsNothing);
    });

    testWidgets('geht mit dem Kreuz, einem Fakt und einer Jagd weg', (
      tester,
    ) async {
      await phone.pump(tester, child: prompt(), host: map);
      await map.press(tester);
      await tester.tap(find.byKey(CreatorMapPrompt.closeKey));
      await tester.pumpAndSettle();
      expect(find.byType(CreatorBalloon), findsNothing);

      await map.press(tester);
      await map.tapFact(tester);
      expect(find.byType(CreatorBalloon), findsNothing);

      await map.press(tester);
      await map.tapCluster(tester);
      expect(find.byType(CreatorBalloon), findsNothing);

      await map.press(tester);
      isFree.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(CreatorBalloon), findsNothing);
      await map.press(tester);
      expect(find.byType(CreatorBalloon), findsNothing);
      // Nach der Jagd kommt der alte Knopf nicht wieder.
      isFree.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(CreatorBalloon), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('nach einem anderen Reiter steht er nicht mehr da', (
      tester,
    ) async {
      await phone.pump(tester, child: prompt(), host: map);
      await map.press(tester);
      expect(find.byType(CreatorBalloon), findsOneWidget);
      isTabShown.value = false;
      await tester.pumpAndSettle();
      isTabShown.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(CreatorBalloon), findsNothing);
      await map.press(tester);
      expect(find.byType(CreatorBalloon), findsOneWidget);
    });

    testWidgets('am Rand und oben bleibt der Knopf ganz im Bild', (
      tester,
    ) async {
      await phone.pump(
        tester,
        child: prompt(),
        host: map,
        size: const Size(320, 568),
        textScale: 2,
      );
      for (final (double lat, double lng) in <(double, double)>[
        (48.1, 11.31),
        (48.1, 11.61),
        (48.42, 11.5),
        (47.94, 11.5),
      ]) {
        await map.press(tester, latitude: lat, longitude: lng);
        expect(tester.takeException(), isNull);
        final Rect at = tester.getRect(find.byKey(CreatorMapPrompt.cardKey));
        expect(at.left, greaterThanOrEqualTo(12));
        expect(at.right, lessThanOrEqualTo(308));
        expect(at.top, greaterThanOrEqualTo(0));
        expect(at.bottom, lessThanOrEqualTo(568));
      }
    });

    testWidgets('ein Vorleser schreibt zur Kartenmitte und beginnt dort beim '
        'Ort', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await phone.pump(tester, child: prompt(), host: map);
      final Finder button = find.bySemanticsLabel(
        'Geschichte zur Kartenmitte schreiben',
      );
      tester.semantics.performAction(
        find.semantics.byLabel('Geschichte zur Kartenmitte schreiben'),
        SemanticsAction.tap,
      );
      expect(
        opened.single.place,
        const StoryPlace(latitude: 48.1, longitude: 11.5),
      );
      expect(opened.single.isExact, isFalse);

      // Der Finger erreicht darunter die Karte.
      await tester.tapAt(tester.getCenter(button));
      expect(opened, hasLength(1));

      isFree.value = false;
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      handle.dispose();
    });
  });

  group('Meine Geschichten auf der Karte', () {
    MySubmission mine(
      String id, {
      double latitude = 48.1,
      String title = 'Klavier',
      String? category = 'myth',
    }) => MySubmission(
      id: id,
      state: SubmissionState.submitted,
      createdAt: DateTime.utc(2026, 12, 22),
      title: title,
      categoryId: category,
      place: StoryPlace(latitude: latitude, longitude: 11.5),
      isReadable: true,
    );
    final List<String> read = <String>[];
    setUp(read.clear);
    Widget layer() => ValueListenableBuilder<bool>(
      valueListenable: isFree,
      builder: (_, bool isFree, _) =>
          CreatorMapStories(isShown: isFree, onOpen: read.add, below: 'fakten'),
    );

    /// Die Bilder zeichnet die Engine außerhalb der Testuhr.
    Future<void> settle(WidgetTester tester) async {
      for (int i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
    }

    MapOverlay? far() => map.overlays[CreatorMapStories.farOverlayId];
    MapOverlay? near() => map.overlays[CreatorMapStories.nearOverlayId];
    List<String> ids(MapOverlay? overlay) => <String>[
      for (final MapOverlayPoint point in overlay!.points) point.id,
    ];

    testWidgets('liegt in der Karte, unter der genannten Überlagerung, ein '
        'Tipp öffnet', (tester) async {
      phone.server.list = <MySubmission>[mine('a'), mine('b', category: null)];
      await phone.pump(tester, child: layer(), host: map);
      await settle(tester);
      expect(ids(far()), <String>['a', 'b']);
      expect(ids(near()), <String>['a', 'b']);
      expect(
        far()!.points.first.position,
        const MapPosition(latitude: 48.1, longitude: 11.5),
      );
      for (final MapOverlay overlay in <MapOverlay>[far()!, near()!]) {
        expect(overlay.below, 'fakten');
        expect(overlay.grouping, isNull);
        expect(overlay.hasFixedSize, isTrue);
        for (final MapOverlayPoint point in overlay.points) {
          expect(map.images, contains(point.styleId));
        }
      }
      // Aus der Ferne nichts, von mittlerer Höhe ohne Schild.
      expect((far()!.minZoom, far()!.maxZoom), (11, 14));
      expect((near()!.minZoom, near()!.maxZoom), (14, null));

      await map.tapPoint(tester, 'a', overlay: far()!.id);
      await map.tapPoint(tester, 'b', overlay: near()!.id);
      await map.tapFact(tester);
      expect(read, <String>['a', 'b']);
    });

    testWidgets('rechnet nichts, wenn die Karte sich bewegt', (tester) async {
      phone.server.list = <MySubmission>[mine('a')];
      await phone.pump(tester, child: layer(), host: map);
      await settle(tester);
      final int before = map.overlayCalls;
      await map.moveTo(tester, latitude: 48.15);
      await map.moveTo(tester, zoom: 9);
      expect(map.projections, 0);
      expect(map.overlayCalls, before);
    });

    testWidgets('mit dem Abmelden und während einer Jagd sind sie weg', (
      tester,
    ) async {
      phone.server.list = <MySubmission>[mine('a')];
      await phone.pump(tester, child: layer(), host: map);
      await settle(tester);
      expect(ids(far()), <String>['a']);
      await phone.signIn(tester, null);
      expect(map.overlays, isEmpty);
      await phone.signIn(tester, 'anna');
      await settle(tester);
      expect(ids(far()), <String>['a']);
      isFree.value = false;
      await tester.pump();
      expect(map.overlays, isEmpty);
      isFree.value = true;
      await tester.pump();
      // Weg, bevor die Bilder fertig sind: dann kommt auch nichts mehr.
      isFree.value = false;
      await settle(tester);
      expect(map.overlays, isEmpty);
    });

    testWidgets('geht die Karte zu, bleibt keine liegen', (tester) async {
      phone.server.list = <MySubmission>[mine('a')];
      await phone.pump(tester, child: layer(), host: map);
      await settle(tester);
      expect(map.overlays, hasLength(2));
      await tester.pumpWidget(const SizedBox());
      expect(map.overlays, isEmpty);
    });

    testWidgets('kommt die App nach vorn, ist eine freigegebene weg', (
      tester,
    ) async {
      phone.server.list = <MySubmission>[mine('a')];
      await phone.pump(tester, child: layer(), host: map);
      await settle(tester);
      phone.server.list = const <MySubmission>[];
      Future<void> leaveAndReturn() async {
        for (final AppLifecycleState state in <AppLifecycleState>[
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
      }

      await leaveAndReturn();
      expect(map.overlays, hasLength(2));
      phone.now = phone.now.add(const Duration(minutes: 1));
      await leaveAndReturn();
      expect(map.overlays, isEmpty);
      expect(phone.server.waitingLoads, 2);
    });

    for (final (String name, ThemeData theme) in <(String, ThemeData)>[
      ('hell', FactTheme.light()),
      ('dunkel', FactTheme.dark()),
    ]) {
      testWidgets('Barrierefreiheit $name', (tester) async {
        await phone.pump(
          tester,
          theme: theme,
          language: AppLanguage.en,
          host: map,
          child: prompt(),
        );
        await map.press(tester);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      });
    }
  });

  group('Die Bilder', () {
    CreatorStoryImages look({
      bool isDark = false,
      String language = 'de',
      String tag = 'Wird geprüft',
      double scale = 1,
    }) => CreatorStoryImages(
      isDark: isDark,
      languageCode: language,
      tag: tag,
      textScaler: TextScaler.linear(scale),
      pixelRatio: 2,
    );

    test('jedes Aussehen hat seine eigene Kennung', () {
      final Set<String> ids = <String>{
        look().idOf('myth', hasTag: true),
        look().idOf('myth', hasTag: false),
        look().idOf('hist', hasTag: true),
        look().idOf(null, hasTag: true),
        look(isDark: true).idOf('myth', hasTag: true),
        look(language: 'en').idOf('myth', hasTag: true),
        look(scale: 1.3).idOf('myth', hasTag: true),
      };
      expect(ids, hasLength(7));
    });

    testWidgets('blass in ihrer Farbe, darunter das Schild', (tester) async {
      Future<(int, int, Color)> draw({required bool hasTag}) async {
        final MapOverlayImage drawn = await look().draw('myth', hasTag: hasTag);
        final ui.Codec codec = await ui.instantiateImageCodec(drawn.bytes);
        final ui.Image image = (await codec.getNextFrame()).image;
        final ByteData bytes = (await image.toByteData())!;
        // Der Rand des Kopfes links, neben dem Zeichen.
        const CreatorBalloon balloon = CreatorBalloon(
          headSize: 32,
          isGlowing: false,
        );
        final int x = image.width ~/ 2 - 26;
        final int y = (balloon.headY * 2).round();
        final int at = (y * image.width + x) * 4;
        return (
          image.width,
          image.height,
          Color.fromARGB(
            bytes.getUint8(at + 3),
            bytes.getUint8(at),
            bytes.getUint8(at + 1),
            bytes.getUint8(at + 2),
          ),
        );
      }

      final (int, int, Color) plain = (await tester.runAsync(
        () => draw(hasTag: false),
      ))!;
      final (int, int, Color) tagged = (await tester.runAsync(
        () => draw(hasTag: true),
      ))!;
      expect(tagged.$1, greaterThan(plain.$1));
      expect(tagged.$2, plain.$2);
      expect(tagged.$3, plain.$3);
      final Color full = Color(FactCategory.ofId('myth').colorArgb);
      expect(plain.$3.a, 1);
      expect(
        plain.$3.computeLuminance(),
        greaterThan(full.computeLuminance() + 0.1),
      );
    });
  });
}
