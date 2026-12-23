import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/pages/then_and_now_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/then_and_now_stage.dart';
import 'package:fact_app/features/facts/presentation/widgets/viewing_guide_row.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/orientation/device_heading.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:fact_app/services/orientation/orientation_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/fake_then_and_now.dart';

/// Die Ansicht „Damals & Heute“ (H5 bis H14 in
/// `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);
  final DateTime measured = DateTime.utc(2026, 12, 23, 12);
  final Finder arrow = find.byKey(ViewingGuideRow.arrowKey);

  /// Am Standpunkt (48, 11) oder [north] Grad nördlich davon.
  DevicePosition at({double north = 0}) => DevicePosition(
    latitude: 48 + north,
    longitude: 11,
    accuracyInMeters: 5,
    measuredAtUtc: measured,
  );

  final Finder thenImage = find.byKey(ThenAndNowStage.thenKey);
  final Finder nowImage = find.byKey(ThenAndNowStage.nowKey);
  final Finder handle = find.byKey(ThenAndNowStage.handleKey);
  final Finder area = find.byKey(ThenAndNowPage.pictureAreaKey);

  Future<PictureServer> pump(
    WidgetTester tester, {
    ThenAndNow? shown,
    Set<String> failing = const <String>{},
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    ValueListenable<DevicePosition?>? position,
    FakeCompass? compass,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final PictureServer server = await PictureServer.start(tester);
    server.failing.addAll(failing);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          thenAndNowRepositoryProvider.overrideWithValue(
            FakeThenAndNowRepository(shown ?? ThenAndNow(then: thenPicture())),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(<FactId>[id]),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          if (compass != null)
            orientationServiceProvider.overrideWithValue(compass),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: ValueListenableBuilder<DevicePosition?>(
            valueListenable: position ?? ValueNotifier<DevicePosition?>(null),
            builder: (_, DevicePosition? here, _) => ThenAndNowPage(
              factId: id,
              onClose: () {},
              onUnavailable: () => fail('es gibt ein Bild'),
              position: here,
              now: () => measured,
            ),
          ),
        ),
      ),
    );
    await settlePictures(tester);
    return server;
  }

  ThenAndNow pair() => ThenAndNow(then: thenPicture(), now: nowPicture());

  double zoom(WidgetTester tester) => tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer))
      .transformationController!
      .value
      .getMaxScaleOnAxis();

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  testWithPictures('H5: Bild, Jahr, Bildtext und Nachweis, ohne Vorhang', (
    tester,
  ) async {
    final PictureServer server = await pump(tester);

    expect(thenImage, findsOneWidget);
    expect(handle, findsNothing);
    expect(find.text('Damals · um 1890'), findsOneWidget);
    expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);
    expect(find.text('„Marktplatz“ von Erika Beispiel'), findsOneWidget);
    expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('Quelle: Wikimedia Commons'), findsOneWidget);
    // Erst die kleine, dann die große Fassung.
    expect(server.asked.map((Uri u) => u.path), <String>[
      '/damals_480.png',
      '/damals_1600.png',
    ]);
  });

  testWithPictures('H6: der Griff schiebt den Vorhang, der Zoom bleibt', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pump(tester, shown: pair());
    await tap(tester, 'Vergrößern');
    expect(zoom(tester), closeTo(2, 0.01));

    // Das Bild ist 390 breit, die Mitte steht bei 50 Prozent.
    await tester.drag(handle, const Offset(-0.3 * 390, 0));
    await tester.pump();
    expect(tester.getCenter(handle).dx, closeTo(0.2 * 390, 1));
    expect(
      tester.getSemantics(handle),
      isSemantics(value: 'Damals 20 Prozent'),
    );
    expect(zoom(tester), closeTo(2, 0.01));

    // Neben dem Griff verschiebt man das Bild.
    await tester.dragFrom(
      tester.getCenter(area) + const Offset(60, 0),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle).dx, closeTo(0.2 * 390, 1));
    semantics.dispose();
  });

  testWithPictures(
    'H7: das Heute-Bild liegt im Rahmen des alten, beschnitten',
    (tester) async {
      await pump(tester, shown: pair());

      expect(tester.getRect(nowImage), tester.getRect(thenImage));
      final Size frame = tester.getSize(thenImage);
      expect(frame.width / frame.height, closeTo(4 / 3, 0.01));
      expect(tester.widget<Image>(nowImage).fit, BoxFit.cover);
      expect(find.textContaining('Ausschnitt'), findsOneWidget);
    },
  );

  testWithPictures('H8: lädt das Heute-Bild nicht, gibt es keinen Vorhang', (
    tester,
  ) async {
    await pump(tester, shown: pair(), failing: <String>{'heute'});

    expect(thenImage, findsOneWidget);
    expect(handle, findsNothing);
    expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
  });

  testWithPictures('H9: „Nochmal“ holt das Bild, der Text steht schon da', (
    tester,
  ) async {
    final PictureServer server = await pump(
      tester,
      failing: <String>{'damals'},
    );
    expect(find.text('Das Bild lädt gerade nicht'), findsOneWidget);
    expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);
    expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);

    server.failing.clear();
    await tester.tap(find.text('Nochmal'));
    await settlePictures(tester);
    expect(thenImage, findsOneWidget);
    expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
  });

  testWithPictures(
    'scheitert nur die große Fassung, bleibt die kleine stehen',
    (tester) async {
      await pump(tester, failing: <String>{'damals_1600'});
      expect(thenImage, findsOneWidget);
      expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
    },
  );

  testWithPictures('H10: „Drehen“ legt das Querbild auf die lange Seite', (
    tester,
  ) async {
    await pump(tester);
    final Rect before = tester.getRect(thenImage);

    await tap(tester, 'Drehen');
    final Rect after = tester.getRect(thenImage);
    expect(before.width, greaterThan(before.height));
    expect(after.height, greaterThan(after.width));
    expect(after.height, greaterThan(before.width));

    await tap(tester, 'Drehen');
    expect(tester.getRect(thenImage), before);
  });

  testWithPictures('auch gedreht folgt der Vorhang dem Finger', (tester) async {
    await pump(tester, shown: pair());
    await tap(tester, 'Drehen');
    final Offset before = tester.getCenter(handle);

    await tester.drag(handle, const Offset(0, 80));
    await tester.pump();
    expect(tester.getCenter(handle).dy, closeTo(before.dy + 80, 1));
    expect(tester.getCenter(handle).dx, closeTo(before.dx, 0.1));
    // Die Knöpfe liegen auf keiner Beschriftung.
    for (final String word in <String>['Damals', 'Heute']) {
      for (final String button in <String>['Vergrößern', 'Drehen']) {
        expect(
          tester
              .getRect(find.text(word))
              .overlaps(tester.getRect(find.byTooltip(button))),
          isFalse,
        );
      }
    }
  });

  testWithPictures('H11: bei Vierfach ist Schluss, Doppeltipp führt zurück', (
    tester,
  ) async {
    await pump(tester);
    for (int i = 0; i < 3; i++) {
      await tap(tester, 'Vergrößern');
    }
    expect(zoom(tester), closeTo(4, 0.01));

    Future<void> doubleTap() async {
      await tester.tapAt(tester.getCenter(area));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(tester.getCenter(area));
      await tester.pumpAndSettle();
    }

    await doubleTap();
    expect(zoom(tester), closeTo(1, 0.01));
    await doubleTap();
    expect(zoom(tester), closeTo(2, 0.01));
    await tap(tester, 'Verkleinern');
    await tap(tester, 'Verkleinern');
    expect(zoom(tester), closeTo(1, 0.01));
  });

  testWithPictures('mit weniger Bewegung springt der Zoom sofort', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);
    await tester.tap(find.byTooltip('Vergrößern'));
    await tester.pump();
    expect(zoom(tester), closeTo(2, 0.01));
  });

  testWithPictures('H12: der Screenreader stellt den Vorhang in Zehnteln', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pump(tester, shown: pair());

    expect(
      tester.getSemantics(handle),
      isSemantics(
        label: 'Vorhang',
        value: 'Damals 50 Prozent',
        increasedValue: 'Damals 60 Prozent',
        decreasedValue: 'Damals 40 Prozent',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    tester.semantics.increase(find.semantics.byLabel('Vorhang'));
    await tester.pump();
    expect(
      tester.getSemantics(handle),
      isSemantics(value: 'Damals 60 Prozent'),
    );
    expect(find.bySemanticsLabel('Ein Platz mit Kutschen'), findsOneWidget);
    expect(find.bySemanticsLabel('Derselbe Platz mit Tram'), findsOneWidget);
    expect(find.byTooltip('Schließen'), findsOneWidget);
    semantics.dispose();
  });

  testWithPictures(
    'H13: 320 breit, Schrift 3.0, langer Text: 40 Prozent Bild',
    (tester) async {
      final PlacePicture long = PlacePicture(
        small: thenPicture().small,
        large: thenPicture().large,
        width: 1600,
        height: 1200,
        author: 'Eine sehr lange Angabe zum Urheber aus dem Stadtarchiv',
        license: 'CC BY-SA 4.0',
        texts: <String, PlacePictureText>{
          'de': PlacePictureText(
            year: 'um 1890',
            caption: 'Langer Text. ' * 40,
          ),
        },
      );
      for (final double scale in <double>[1, 3]) {
        await pump(
          tester,
          shown: ThenAndNow(then: long, now: nowPicture()),
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(area).height, greaterThanOrEqualTo(568 * 0.4));
        await expectMeetsGuidelines(tester);
      }
    },
  );

  testWithPictures('H14: auf Englisch steht nichts Deutsches', (tester) async {
    await pump(tester, shown: pair(), language: AppLanguage.en);

    expect(find.text('Then & Now'), findsOneWidget);
    expect(find.text('Then · around 1890'), findsOneWidget);
    expect(find.text('Now · 2026'), findsOneWidget);
    expect(find.text('The market before it was rebuilt.'), findsOneWidget);
    expect(find.text('Licence: CC BY-SA 4.0'), findsOneWidget);
    for (final String label in <String>['Zoom in', 'Zoom out', 'Rotate']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
  });

  group('Der Pfeil zum Standpunkt (F3)', () {
    final ThenAndNow shown = ThenAndNow(
      then: thenPicture(),
      standpoint: standpointNortheast,
    );

    Future<void> look(
      WidgetTester tester,
      FakeCompass compass,
      double to,
    ) async {
      // Der Kompass wird geglättet, es dauert ein paar Werte.
      for (int i = 0; i < 40; i++) {
        compass.turnTo(to);
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    testWithPictures('unterwegs stehen Pfeil und Entfernung da', (
      tester,
    ) async {
      final FakeCompass compass = FakeCompass();
      await pump(
        tester,
        shown: shown,
        compass: compass,
        // 0,00036 Grad sind rund 40 m; der Standpunkt liegt im Süden.
        position: ValueNotifier<DevicePosition?>(at(north: 0.00036)),
      );
      expect(
        find.text('Noch 40 m, dann nach Nordosten schauen'),
        findsOneWidget,
      );
      expect(arrow, findsNothing);

      await look(tester, compass, 180);
      expect(
        tester.widget<Transform>(arrow).transform.getRotation().entry(1, 0),
        closeTo(0, 0.02),
      );
    });

    testWithPictures('V14: steht man richtig, sagt sie es einmal', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final FakeCompass compass = FakeCompass();
      await pump(
        tester,
        shown: shown,
        compass: compass,
        position: ValueNotifier<DevicePosition?>(at()),
      );
      expect(find.text('Schau nach Nordosten'), findsOneWidget);

      await look(tester, compass, 0);
      expect(find.text('Dreh dich nach rechts'), findsOneWidget);
      await look(tester, compass, 90);
      expect(find.text('Dreh dich nach links'), findsOneWidget);

      await look(tester, compass, 45);
      final Finder done = find.text('Ungefähr hier stand die Kamera');
      expect(done, findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(
        tester.widget<ThenAndNowStage>(find.byType(ThenAndNowStage)).frameColor,
        isNotNull,
      );
      // Dieselbe Zeile, derselbe Text: Bildschirmleser melden nur Wechsel.
      final int node = tester.getSemantics(done).id;
      expect(tester.getSemantics(done), isSemantics(isLiveRegion: true));
      await look(tester, compass, 46);
      expect(tester.getSemantics(done).id, node);
      semantics.dispose();
    });

    testWithPictures('V13: ohne Freigabe kein Pfeil, im Hintergrund kein '
        'Kompass', (tester) async {
      final FakeCompass compass = FakeCompass();
      final ValueNotifier<DevicePosition?> position =
          ValueNotifier<DevicePosition?>(at(north: 0.00036));
      await pump(tester, shown: shown, compass: compass, position: position);
      await look(tester, compass, 0);
      expect(arrow, findsOneWidget);

      position.value = null;
      await tester.pump();
      expect(arrow, findsNothing);
      expect(find.text('Aufgenommen mit Blick nach Nordosten'), findsOneWidget);

      final AppForegroundNotifier foreground = ProviderScope.containerOf(
        tester.element(find.byType(ThenAndNowPage)),
      ).read(appForegroundProvider.notifier);
      foreground.apply(AppLifecycleState.paused);
      await tester.pump();
      expect(compass.running, isFalse);
      foreground.apply(AppLifecycleState.resumed);
      await tester.pump();
      expect(compass.running, isTrue);
    });

    testWithPictures('schweigt der Kompass fünf Sekunden, fehlt der Pfeil', (
      tester,
    ) async {
      final FakeCompass compass = FakeCompass();
      await pump(
        tester,
        shown: shown,
        compass: compass,
        position: ValueNotifier<DevicePosition?>(at(north: 0.00036)),
      );
      await look(tester, compass, 0);
      expect(arrow, findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(arrow, findsNothing);
      expect(find.textContaining('Noch 40 m'), findsOneWidget);
    });

    testWithPictures('ohne Standpunkt läuft kein Kompass', (tester) async {
      final FakeCompass compass = FakeCompass();
      await pump(tester, compass: compass);
      expect(compass.running, isFalse);
      expect(find.textContaining('Blick nach'), findsNothing);
    });

    testWithPictures('Englisch, 320 breit und Schrift 3.0', (tester) async {
      await pump(
        tester,
        shown: shown,
        compass: FakeCompass(),
        language: AppLanguage.en,
        size: const Size(320, 568),
        textScale: 3,
        position: ValueNotifier<DevicePosition?>(at(north: 0.02)),
      );
      expect(
        find.text('Taken facing northeast, 2.2 km from here'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await expectMeetsGuidelines(tester);
    });
  });
}

/// Ein Kompass, den der Test dreht.
class FakeCompass implements OrientationService {
  final StreamController<DeviceHeading> _values =
      StreamController<DeviceHeading>.broadcast();

  bool get running => _values.hasListener;

  void turnTo(double degrees) => _values.add(DeviceHeading.tryFrom(degrees)!);

  @override
  Stream<DeviceHeading> headingUpdates() => _values.stream;
}
