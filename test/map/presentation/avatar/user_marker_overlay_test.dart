import 'dart:async';

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_registry.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/map/presentation/avatar/avatar_beam.dart';
import 'package:fact_app/map/presentation/avatar/avatar_look.dart';
import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/map/presentation/avatar/user_marker_overlay.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Nutzermarker, `02_Frontend/app/screen-map.jsx:655-682` und `:1768-1775`.
///
/// **Die Figur wird hier nicht gebaut.** `avatarFigureBuilderProvider` ist
/// überschrieben, und das ist der Sinn dieser Naht: ein `WebViewController`
/// entsteht in keinem Widget-Test. Geprüft wird, was der Marker entscheidet —
/// wo er sitzt, wann er verschwindet, und welche Animation er weitergibt.
void main() {
  const MapPosition marienplatz = MapPosition(
    latitude: 48.1374,
    longitude: 11.5755,
  );

  MapPosition northOf(MapPosition from, double meters) => MapPosition(
    latitude: from.latitude + meters / 111195,
    longitude: from.longitude,
  );

  const MapScreenPoint at200x400 = MapScreenPoint(
    xInScreenPixels: 200,
    yInScreenPixels: 400,
    isInFrontOfCamera: true,
  );

  late FakeMarkerMapHost host;
  late List<AvatarAnimation> animations;
  late List<int> cheerCounts;
  late List<AvatarFigure> figures;

  setUp(() {
    host = FakeMarkerMapHost();
    animations = <AvatarAnimation>[];
    cheerCounts = <int>[];
    figures = <AvatarFigure>[];
  });

  tearDown(() => host.dispose());

  /// Baut den Marker in einem `Stack`, weil er ein `Positioned` liefert.
  Future<void> pumpMarker(
    WidgetTester tester, {
    MapPosition? position,
    double devicePixelRatio = 1,
    ValueListenable<double?>? headingDegrees,
    ValueListenable<int>? cheers,
    VoidCallback? onTap,
    Widget? below,
    List<int> patchColors = const <int>[],
    AnchorId? anchorId,
    AvatarGender gender = AvatarGender.male,
    AvatarOutfit outfit = AvatarOutfit.none,
  }) async {
    tester.view
      ..physicalSize = Size(400, 800) * devicePixelRatio
      ..devicePixelRatio = devicePixelRatio;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mapHostProvider.overrideWithValue(host),
          avatarGenderProvider.overrideWithValue(gender),
          avatarOutfitProvider.overrideWithValue(outfit),
          avatarFigureBuilderProvider.overrideWithValue((AvatarFigure figure) {
            figures.add(figure);
            animations.add(figure.animation);
            cheerCounts.add(figure.cheers);
            return const SizedBox(key: Key('figur'));
          }),
        ],
        child: MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AnchorScope(child: child!),
          home: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ?below,
              UserMarkerOverlay(
                position: position,
                headingDegrees: headingDegrees,
                cheers: cheers,
                onTap: onTap,
                tapLabel: 'Deine Figur jubeln lassen',
                patchColors: patchColors,
                anchorId: anchorId,
              ),
            ],
          ),
        ),
      ),
    );
    // `pump` und nicht `pumpAndSettle`: sobald der Marker sichtbar ist, läuft
    // der Pulsring endlos, und `pumpAndSettle` wartete darauf, dass er
    // aufhört.
    await tester.pump();
  }

  group('Ohne Ortung', () {
    testWidgets('zeichnet der Marker nichts', (tester) async {
      await pumpMarker(tester);

      expect(find.byKey(UserMarkerOverlay.markerKey), findsNothing);
      expect(find.byKey(const Key('figur')), findsNothing);
    });

    testWidgets('wird nichts projiziert', (tester) async {
      // Kein Punkt heißt keine Anfrage. Eine Projektion von `null` wäre eine
      // Koordinate, die niemand gemeldet hat.
      await pumpMarker(tester);
      host.emitCamera();
      await tester.pump();

      expect(host.projected, isEmpty);
    });

    testWidgets('läuft der Pulsring nicht, also kommt die App zur Ruhe', (
      tester,
    ) async {
      // Der teuerste Fehler dieses Widgets, gemessen: ein
      // dauerhaft laufender `AnimationController` lässt **jeden**
      // `pumpAndSettle` der ganzen Suite auflaufen, 88 Fehlschläge, und keiner
      // nennt den Avatar.
      await pumpMarker(tester);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Tutorial-Anker (P33)', () {
    const AnchorId figur = AnchorId('user-marker');

    AnchorRegistry registryOf(WidgetTester tester) =>
        AnchorScope.maybeOf(tester.element(find.byType(UserMarkerOverlay)))!;

    testWidgets('mit Ortung meldet die Figurenbox sich an', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, anchorId: figur);
      await tester.pump();

      expect(registryOf(tester).isRegistered(figur), isTrue);
      expect(
        registryOf(tester).rectOf(figur),
        tester.getRect(find.byKey(UserMarkerOverlay.figureKey)),
        reason: 'die Figur, nicht Ring und Kegel',
      );
    });

    testWidgets('ohne Ortung meldet sich nichts an', (tester) async {
      await pumpMarker(tester, anchorId: figur);

      expect(registryOf(tester).isRegistered(figur), isFalse);
    });
  });

  group('Mit Ortung', () {
    testWidgets('wird die eigene Koordinate projiziert', (tester) async {
      await pumpMarker(tester, position: marienplatz);

      expect(host.projected, <List<MapPosition>>[
        <MapPosition>[marienplatz],
      ]);
    });

    testWidgets('steht die Figur mit den Füßen auf dem Punkt', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      final Rect rect = tester.getRect(find.byKey(UserMarkerOverlay.markerKey));

      // Ausgeschriebene Zahlen und keine Konstanten der Produktion: 118 breit,
      // 132 hoch (die Box seit `29882d3`), waagerecht mittig auf 200, Fuß auf
      // 400.
      expect(rect.width, 118);
      expect(rect.height, 132);
      expect(rect.center.dx, 200);
      expect(rect.bottom, 400);
    });

    testWidgets('bei dreifacher Pixeldichte wird geteilt', (tester) async {
      // Die Lagen des Karten-SDK sind **Geräte-Pixel**, die von Flutter
      // logische. Ohne die Teilung sitzt die Figur dreimal zu weit rechts.
      host.projectionAnswer = const <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 600,
          yInScreenPixels: 900,
          isInFrontOfCamera: true,
        ),
      ];
      await pumpMarker(tester, position: marienplatz, devicePixelRatio: 3);
      await tester.pump();

      final Rect rect = tester.getRect(find.byKey(UserMarkerOverlay.markerKey));

      expect(rect.center.dx, 200, reason: '600 Geräte-Pixel bei Dichte 3.');
      expect(rect.bottom, 300, reason: '900 Geräte-Pixel bei Dichte 3.');
    });

    testWidgets('ein gespiegelter Punkt bekommt keine Figur', (tester) async {
      // Seine Lage sieht gültig aus und liegt geometrisch nirgends. Dieselbe
      // Prüfung wie bei den Ballons.
      host.projectionAnswer = const <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: false,
        ),
      ];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      expect(find.byKey(UserMarkerOverlay.markerKey), findsNothing);
    });

    testWidgets('eine leere Antwort bekommt keine Figur', (tester) async {
      // Der Kanal kann eine kürzere Liste liefern als die Anfrage, ohne Fehler
      // und ohne Warnung.
      host.projectionAnswer = const <MapScreenPoint?>[];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      expect(find.byKey(UserMarkerOverlay.markerKey), findsNothing);
    });

    testWidgets('verschwindet der Marker, kommt der Pulsring zur Ruhe', (
      tester,
    ) async {
      // **Der Test, der die Mutation `shouldRun = true` tötet**, und der
      // Grund, aus dem der Test „ohne Ortung läuft nichts" sie nicht tötet:
      // ohne Ortung wird `_syncPulse` gar nicht gerufen, die Zeile läuft also
      // nie. Erst der Weg sichtbar → unsichtbar prüft beide Richtungen.
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();
      expect(
        find.byKey(UserMarkerOverlay.markerKey),
        findsOneWidget,
        reason: 'Vorbedingung: der Ring läuft jetzt.',
      );

      // Derselbe Punkt, aber hinter der Kamera: der Marker fällt weg.
      host.projectionAnswer = const <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: false,
        ),
      ];
      host.emitCamera();
      await tester.pump();
      expect(find.byKey(UserMarkerOverlay.markerKey), findsNothing);

      // Und jetzt muss die App zur Ruhe kommen. Ein Ring, der weiterläuft,
      // lässt `pumpAndSettle` auflaufen.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('eine Kamerabewegung fragt die Lage neu ab', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();
      expect(host.projected, hasLength(1));

      host.emitCamera();
      await tester.pump();

      expect(host.projected, hasLength(2));
    });

    testWidgets('zwei Bewegungen überlappen die Anfragen nicht', (
      tester,
    ) async {
      // Ohne die Sperre baut sich bei 60 Kamerameldungen je Sekunde eine
      // Warteschlange auf, die nie leer wird.
      host.pendingProjection = Completer<List<MapScreenPoint?>>();
      await pumpMarker(tester, position: marienplatz);

      host.emitCamera();
      host.emitCamera();
      await tester.pump();

      expect(host.peakInFlight, 1);
      expect(host.projected, hasLength(1));

      host.answerProjection(const <MapScreenPoint?>[at200x400]);
      await tester.pump();

      // Die gemerkte Meldung geht nach der Antwort hinaus, und zwar genau
      // einmal, nicht zweimal.
      expect(host.projected, hasLength(2));
    });
  });

  group('Fassung (P60)', () {
    testWidgets('ohne Wahl die Vorgabe male', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      expect(figures.last.gender, AvatarGender.male);
    });

    testWidgets('die gewählte Fassung kommt bei der Figur an', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        gender: AvatarGender.female,
      );
      expect(figures.last.gender, AvatarGender.female);
    });
  });

  group('Kleidung (P44c)', () {
    testWidgets('ohne Auswahl trägt die Figur nichts', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      expect(figures.last.outfit, AvatarOutfit.none);
    });

    testWidgets('die Kleidung des Kontos kommt bei der Figur an', (
      tester,
    ) async {
      const AvatarOutfit outfit = AvatarOutfit(
        shirt: 0x23395d,
        pieces: <AvatarOutfitSlot, AvatarOutfitPiece>{
          AvatarOutfitSlot.head: AvatarOutfitPiece(
            AvatarOutfitModel.cap,
            0x2b5fa8,
          ),
        },
      );
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, outfit: outfit);
      expect(figures.last.outfit, outfit);
    });
  });

  group('Laufen', () {
    testWidgets('die erste Ortung gibt idle weiter', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      expect(animations, isNotEmpty);
      expect(animations.last, AvatarAnimation.idle);
    });

    testWidgets('ein Schritt über 1,5 Meter gibt walk weiter', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mapHostProvider.overrideWithValue(host),
            avatarGenderProvider.overrideWithValue(AvatarGender.male),
            avatarOutfitProvider.overrideWithValue(AvatarOutfit.none),
            avatarFigureBuilderProvider.overrideWithValue((
              AvatarFigure figure,
            ) {
              animations.add(figure.animation);
              return const SizedBox(key: Key('figur'));
            }),
          ],
          child: MaterialApp(
            home: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                UserMarkerOverlay(position: northOf(marienplatz, 5)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(animations.last, AvatarAnimation.walk);
    });

    testWidgets('ein halber Meter lässt sie stehen', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mapHostProvider.overrideWithValue(host),
            avatarGenderProvider.overrideWithValue(AvatarGender.male),
            avatarOutfitProvider.overrideWithValue(AvatarOutfit.none),
            avatarFigureBuilderProvider.overrideWithValue((
              AvatarFigure figure,
            ) {
              animations.add(figure.animation);
              return const SizedBox(key: Key('figur'));
            }),
          ],
          child: MaterialApp(
            home: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                UserMarkerOverlay(position: northOf(marienplatz, 0.5)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(animations.last, AvatarAnimation.idle);
    });
  });

  group('Bewegung reduziert', () {
    testWidgets('ohne Bewegung gibt es keinen Ring, aber die Figur', (
      tester,
    ) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mapHostProvider.overrideWithValue(host),
            avatarFigureBuilderProvider.overrideWithValue(
              (AvatarFigure figure) => const SizedBox(key: Key('figur')),
            ),
          ],
          child: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Stack(
                fit: StackFit.expand,
                children: <Widget>[UserMarkerOverlay(position: marienplatz)],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('figur')), findsOneWidget);
      expect(
        find.byKey(UserMarkerOverlay.pulseKey),
        findsNothing,
        reason:
            'Der Ring ist Zierrat. Genau das kann die CSS-Fassung der Vorlage '
            'nicht lesen.',
      );
    });
  });

  group('Maße', () {
    test('der Kasten fasst Ring und Figur', () {
      // Ein `Stack` clippt lautlos (Muster 2). Die Rechnung ausgeschrieben:
      // Ring 118, sitzt 6 über dem Fuß, endet also bei 124, unter dem Kopf
      // der 132 hohen Figurenbox.
      expect(
        avatarPulseBottomOffset + avatarPulseDiameter,
        lessThanOrEqualTo(132),
      );
      expect(avatarMarkerHeight, 132);
      expect(avatarMarkerWidth, 118);
      expect(avatarFigureWidth, 96);
    });
  });

  group('Größe mit dem Zoom (P30)', () {
    /// Die Höhe der Figur auf dem Bildschirm, gestreckt.
    double figureHeight(WidgetTester tester) =>
        tester.getRect(find.byKey(UserMarkerOverlay.figureKey)).height;

    testWidgets('vor der ersten Kamera gilt der Heimatzoom: 132 · 0,75', (
      tester,
    ) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      expect(figureHeight(tester), closeTo(99, 0.001));
    });

    testWidgets('näher heran wächst sie, gedämpft', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      host.emitCamera(zoom: 18.4);
      await tester.pump();

      // 132 · 0,975 = 128,7: eine Stufe näher ist 1,3-mal so groß, nicht
      // doppelt.
      expect(figureHeight(tester), closeTo(128.7, 0.001));
    });

    testWidgets('weit draußen bleibt sie auf der Untergrenze', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      host.emitCamera(zoom: 12);
      await tester.pump();

      expect(figureHeight(tester), closeTo(132 * 0.55, 0.001));
    });

    testWidgets('sie wächst um den Fuß: der Fuß bleibt auf dem Punkt', (
      tester,
    ) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();
      host.emitCamera(zoom: 20);
      await tester.pump();

      final Rect figure = tester.getRect(
        find.byKey(UserMarkerOverlay.figureKey),
      );
      expect(figure.bottom, closeTo(400, 0.001));
      expect(figure.center.dx, closeTo(200, 0.001));
    });
  });

  group('Lichtkegel (P30)', () {
    testWidgets('ohne Richtung gibt es keinen Kegel', (tester) async {
      // „Ohne Kompass kein Kegel: er würde eine Richtung behaupten.“
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        headingDegrees: ValueNotifier<double?>(null),
      );
      await tester.pump();

      expect(find.byKey(UserMarkerOverlay.beamKey), findsNothing);
    });

    testWidgets('mit Richtung dreht er um die Kartenrichtung und kippt mit', (
      tester,
    ) async {
      final ValueNotifier<double?> heading = ValueNotifier<double?>(null);
      addTearDown(heading.dispose);
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, headingDegrees: heading);
      await tester.pump();
      host.emitCamera(zoom: 17.4, bearing: 30, pitch: 58);
      await tester.pump();

      heading.value = 90;
      await tester.pump();

      final Transform beam = tester.widget<Transform>(
        find.byKey(UserMarkerOverlay.beamKey),
      );
      expect(
        beam.transform,
        avatarBeamTransform(
          headingDegrees: 90,
          mapBearingDegrees: 30,
          pitchDegrees: 58,
        ),
      );
    });

    testWidgets('fällt die Richtung weg, verschwindet er', (tester) async {
      final ValueNotifier<double?> heading = ValueNotifier<double?>(45);
      addTearDown(heading.dispose);
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, headingDegrees: heading);
      await tester.pump();
      expect(find.byKey(UserMarkerOverlay.beamKey), findsOneWidget);

      heading.value = null;
      await tester.pump();

      expect(find.byKey(UserMarkerOverlay.beamKey), findsNothing);
    });

    testWidgets('kein Entfernungsschild über der Figur', (tester) async {
      // Die Quelle hat es mit `1d38606` gestrichen. Über dem Kopf steht kein
      // Text, weder Entfernung noch Platzhalter `···`.
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz);
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(UserMarkerOverlay.markerKey),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
    });
  });

  group('Drehung in die Blickrichtung (P31b)', () {
    testWidgets('ohne Richtung und bei Norden oben dreht sich nichts', (
      tester,
    ) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        headingDegrees: ValueNotifier<double?>(null),
      );
      await tester.pump();

      expect(figures.last.yawDegrees, 0);
    });

    testWidgets('ohne Richtung schaut sie nach Norden, auch auf gedrehter '
        'Karte', (tester) async {
      // „Ohne Kompass gilt Norden, damit sie sich beim Drehen der Karte
      // trotzdem mitdreht“ (`screen-map.jsx:2691-2692`).
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        headingDegrees: ValueNotifier<double?>(null),
      );
      await tester.pump();
      host.emitCamera(zoom: 17.4, bearing: 30, pitch: 0);
      await tester.pump();

      expect(figures.last.yawDegrees, 30);
    });

    testWidgets('mit Richtung dreht sie gegen den Kegel um dieselbe Zahl', (
      tester,
    ) async {
      final ValueNotifier<double?> heading = ValueNotifier<double?>(null);
      addTearDown(heading.dispose);
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, headingDegrees: heading);
      await tester.pump();
      host.emitCamera(zoom: 17.4, bearing: 30, pitch: 58);
      await tester.pump();

      heading.value = 90;
      await tester.pump();

      // Kegel: rel = 90 − 30 = 60 im Uhrzeigersinn. Figur: −60 um die
      // Hochachse, in der Szene ebenfalls nach rechts.
      expect(
        avatarBeamTurnDegrees(headingDegrees: 90, mapBearingDegrees: 30),
        60,
      );
      expect(figures.last.yawDegrees, -60);
    });

    testWidgets('fällt die Richtung weg, gilt wieder Norden', (tester) async {
      final ValueNotifier<double?> heading = ValueNotifier<double?>(120);
      addTearDown(heading.dispose);
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, headingDegrees: heading);
      await tester.pump();
      expect(figures.last.yawDegrees, -120);

      heading.value = null;
      await tester.pump();

      expect(figures.last.yawDegrees, 0);
    });
  });

  group('Stadt-Aufnäher (P31)', () {
    testWidgets('die Farben gehen unverändert an die Figur', (tester) async {
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        patchColors: const <int>[0x1E5FAD, 0xB03018],
      );
      await tester.pump();

      expect(figures.last.patchColors, const <int>[0x1E5FAD, 0xB03018]);
    });
  });

  group('Jubel und Antippen (P30)', () {
    testWidgets('der Zähler geht an die Figur', (tester) async {
      final ValueNotifier<int> cheers = ValueNotifier<int>(0);
      addTearDown(cheers.dispose);
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, cheers: cheers);
      await tester.pump();
      expect(cheerCounts.last, 0);

      cheers.value = 1;
      await tester.pump();

      expect(cheerCounts.last, 1);
    });

    testWidgets('ein Tipp auf die Figur geht an den Rückruf', (tester) async {
      int taps = 0;
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, onTap: () => taps++);
      await tester.pump();

      await tester.tap(find.byKey(UserMarkerOverlay.figureKey));

      expect(taps, 1);
    });

    testWidgets('der Ring neben der Figur lässt den Tipp durch', (
      tester,
    ) async {
      // Nur die Figurenbox ist antippbar, wie `pointer-events: auto` nur am
      // `.tourist-3d-container` der Quelle. Ein Ballon unter dem Ring muss
      // seinen Tipp bekommen.
      int markerTaps = 0;
      int belowTaps = 0;
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        onTap: () => markerTaps++,
        below: Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => belowTaps++,
          ),
        ),
      );
      await tester.pump();

      // Bei Faktor 0,75 ist der Kasten 88,5 breit (156 bis 244) und die Figur
      // darin 72 (164 bis 236). Angenommen wird ein Tipp nur im Kasten,
      // also bleibt der Streifen 156 bis 164. Der Ring pulst von 0,55 auf
      // 1,55; nach zwei Sekunden ist er fast am größten und deckt auf seiner
      // Mitte (y ≈ 351) diesen Streifen. Bei x = 160 liegt also nur der Ring.
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.tapAt(const Offset(160, 351));

      expect(markerTaps, 0);
      expect(belowTaps, 1);
    });

    testWidgets('ohne Rückruf ist die Figur durchlässig wie vor P30', (
      tester,
    ) async {
      int belowTaps = 0;
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        below: Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => belowTaps++,
          ),
        ),
      );
      await tester.pump();

      await tester.tapAt(const Offset(200, 360));

      expect(belowTaps, 1);
    });

    testWidgets('Bildschirmleser hören, was der Tipp tut', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(tester, position: marienplatz, onTap: () {});
      await tester.pump();

      expect(
        find.bySemanticsLabel('Deine Figur jubeln lassen'),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('Wischen auf der Figur (E-954)', () {
    /// Eine echte Android-Ansicht unter der Figur, wie die Karte eine ist.
    /// Liefert, was bei ihr ankommt: 0 Finger auf, 2 bewegt, 1 Finger weg.
    Future<List<int>> pumpOverAndroidView(
      WidgetTester tester, {
      required VoidCallback onTap,
    }) async {
      final List<int> touches = <int>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (MethodCall call) async {
          switch (call.method) {
            case 'create':
              return 1;
            case 'resize':
              final Map<Object?, Object?> size =
                  call.arguments as Map<Object?, Object?>;
              return <String, Object?>{
                'width': size['width'],
                'height': size['height'],
              };
            case 'touch':
              touches.add((call.arguments as List<Object?>)[3]! as int);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform_views,
          null,
        ),
      );
      host.projectionAnswer = const <MapScreenPoint?>[at200x400];
      await pumpMarker(
        tester,
        position: marienplatz,
        onTap: onTap,
        below: const Positioned.fill(child: AndroidView(viewType: 'karte')),
      );
      await tester.pump();
      await tester.pump();
      return touches;
    }

    testWidgets(
      'es bewegt die Karte darunter',
      (tester) async {
        int taps = 0;
        final List<int> touches = await pumpOverAndroidView(
          tester,
          onTap: () => taps++,
        );

        await tester.drag(
          find.byKey(UserMarkerOverlay.figureKey),
          const Offset(120, 0),
        );

        expect(touches.first, 0);
        expect(touches, contains(2));
        expect(touches.last, 1);
        expect(taps, 0);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'ein Tipp bleibt bei der Figur',
      (tester) async {
        int taps = 0;
        final List<int> touches = await pumpOverAndroidView(
          tester,
          onTap: () => taps++,
        );

        await tester.tap(find.byKey(UserMarkerOverlay.figureKey));

        expect(taps, 1);
        expect(touches, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'auf dem iPhone bleibt es vorerst, wie es war',
      (tester) async {
        // Dort gehört die Berührung der Ansicht der Figur, ganz gleich, wie
        // Flutter entscheidet. Die Karte bekäme nichts, und der Beobachter der
        // Finger hielte das Folgen trotzdem an.
        int below = 0;
        host.projectionAnswer = const <MapScreenPoint?>[at200x400];
        await pumpMarker(
          tester,
          position: marienplatz,
          onTap: () {},
          below: Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => below++,
            ),
          ),
        );
        await tester.pump();

        await tester.drag(
          find.byKey(UserMarkerOverlay.figureKey),
          const Offset(120, 0),
        );

        expect(below, 0);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

/// Ein Karten-Host, der nur die Projektion und die Kamera kann.
class FakeMarkerMapHost implements MapHost {
  @override
  Stream<MapPosition> get longPresses => const Stream<MapPosition>.empty();

  @override
  bool get followsUser => true;

  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  /// Die Anfragen an die Projektion, in der Reihenfolge des Eingangs.
  final List<List<MapPosition>> projected = <List<MapPosition>>[];

  /// Was die Projektion liefert, wenn sie sofort antwortet.
  List<MapScreenPoint?>? projectionAnswer;

  /// Wie viele Anfragen gerade gleichzeitig unterwegs sind.
  int inFlight = 0;

  /// Der höchste je gleichzeitig erreichte Stand von [inFlight].
  ///
  /// Eine bloße Anzahl der Aufrufe sagt nichts darüber, ob sie sich überlappt
  /// haben.
  int peakInFlight = 0;

  /// Wenn gesetzt, antwortet die Projektion erst auf Zuruf.
  Completer<List<MapScreenPoint?>>? pendingProjection;

  /// Meldet eine Kamerabewegung.
  void emitCamera({double zoom = 15, double bearing = 0, double pitch = 0}) =>
      _cameras.add(
        MapCameraView(
          center: const MapPosition(latitude: 48.1374, longitude: 11.5755),
          zoom: zoom,
          bearing: bearing,
          pitch: pitch,
        ),
      );

  /// Lässt eine angehaltene Projektion antworten.
  void answerProjection(List<MapScreenPoint?> answer) {
    final Completer<List<MapScreenPoint?>>? gate = pendingProjection;
    pendingProjection = null;
    gate?.complete(answer);
  }

  /// Schließt den Strom.
  void dispose() => _cameras.close();

  @override
  MapCameraView? get camera => null;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  /// Niemand schiebt in diesem Test (P27e).
  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  @override
  MapViewport? get viewport => null;

  @override
  Stream<MapOverlayGroupTap> get groupTaps => const Stream.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => const Stream.empty();

  @override
  void submitIntent(MapCameraIntent intent) {}

  @override
  void registerOverlayImages(List<MapOverlayImage> images) {}

  @override
  void setOverlay(MapOverlay overlay) {}

  @override
  void removeOverlay(String overlayId) {}

  /// Die gesetzten Linien, in der Reihenfolge des Eingangs (P27d).
  final List<MapRouteLine> routeLines = <MapRouteLine>[];

  /// Die entfernten Linien, in der Reihenfolge des Eingangs (P27d).
  final List<String> removedRouteLines = <String>[];

  @override
  void setRouteLine(MapRouteLine line) => routeLines.add(line);

  @override
  void removeRouteLine(String lineId) => removedRouteLines.add(lineId);

  @override
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions) {
    projected.add(positions);
    inFlight++;
    peakInFlight = inFlight > peakInFlight ? inFlight : peakInFlight;
    final Completer<List<MapScreenPoint?>>? gate = pendingProjection;
    final Future<List<MapScreenPoint?>> answer = gate != null
        ? gate.future
        : Future<List<MapScreenPoint?>>.value(
            projectionAnswer ??
                List<MapScreenPoint?>.filled(positions.length, null),
          );
    return answer.whenComplete(() => inFlight--);
  }
}
