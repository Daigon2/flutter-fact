import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_group_expand.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_way_target_pin.dart';
import 'package:fact_app/features/discovery/presentation/location_status_layer.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/discovery/presentation/user_marker_cues.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/bearing_smoothing.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_gate.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/orientation/device_heading.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:fact_app/services/orientation/orientation_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/fake_location.dart';
import '../../../../support/recording_diagnostic_sink.dart';
import '../../../../support/test_clock.dart';

/// Der Kartenbildschirm mit seinem Top-Chrome über der Karte.
///
/// Gegenstand ist hier die Verdrahtung: welche Werte der Bildschirm einsetzt,
/// solange die besitzenden Domänen fehlen, dass die Kartenfläche unter dem
/// Chrome liegt, dass der Modus-Umschalter wirklich schaltet, und **welche
/// Kameraabsicht wann abgegeben wird**. Die Maße stehen im Test des
/// Chrome, die Zahlen jeder Absicht in `map_camera_intents_test.dart`.
///
/// **Hier steht kein `MapSurface`, sondern ein Stellvertreter.** Regel 18
/// verbietet `features/discovery` den Import von `map/presentation/`, und ein
/// Test, der ihn doch nimmt, holt genau die Abhängigkeit zurück, die die Regel
/// fernhält; das Prüfskript sieht es nicht, weil seine Feature-Regel an
/// `^lib/features/` hängt und `test/` nicht darunter fällt. Der Stellvertreter
/// misst außerdem **mehr** als ein Typtest: `isA<MapSurface>()` prüft
/// einen Typ, `identical` prüft die Durchreiche. Dass die echte Karte im
/// Baum landet, gehört zum Adapter und steht in
/// `test/app/routing/app_routes_test.dart`.
///
/// Nebenbei fällt eine Fehlerquelle weg, an der nichts geschrieben stand: die
/// echte Fläche lud in jedem dieser Tests den gebackenen Stil, und `rootBundle`
/// cacht das `Future`. Der erste Test, der `pumpAndSettle` vergisst, hätte die
/// folgenden mit „Bad state: No element" umgerissen.
///
/// **Auch der Karten-Host ist ein Doppelgänger.** Er muss es sein: der echte
/// bekommt seine Kamera erst aus `onMapCreated`, und das läuft ohne
/// Plattformkanal nie. Was der echte Host mit einer Absicht macht, prüft
/// `test/map/presentation/`.
void main() {
  /// Der Stellvertreter der Kartenfläche.
  ///
  /// **Nicht `const`:** Dart kanonisiert konstante Ausdrücke, und ein
  /// `identical` gegen einen const-Stellvertreter wäre auch dann grün, wenn
  /// `MapPage` sich selbst ein gleich geschriebenes Widget baute.
  final Widget mapSurfaceStandIn = Container(
    key: const ValueKey<String>('kartenflaeche'),
  );

  /// Die Überlagerung, die der überschriebene Provider liefert.
  const MapOverlay factOverlay = MapOverlay(
    id: factOverlayId,
    points: <MapOverlayPoint>[
      MapOverlayPoint(
        id: '17',
        position: MapPosition(latitude: 48.1371, longitude: 11.5754),
        styleId: 'fact.hist.uncollected',
        state: 'uncollected',
      ),
    ],
  );

  late FakeMapHost host;
  late StreamingFakeLocationService location;
  late FakeOrientationService orientation;

  setUp(() {
    host = FakeMapHost();
    location = StreamingFakeLocationService();
    orientation = FakeOrientationService();
  });

  tearDown(() async {
    await host.close();
    await location.close();
    await orientation.close();
  });

  /// Eine Überlagerung mit einem Fakt **auf** der Ortung und einem weit weg.
  ///
  /// Der nahe liegt genau auf `fixAt()`, die Entfernung ist also null und die
  /// Betonung eins. Der ferne steht rund 18 Kilometer nördlich und fällt damit
  /// nie in die Näherung.
  const MapOverlay overlayWithNearbyFact = MapOverlay(
    id: factOverlayId,
    points: <MapOverlayPoint>[
      MapOverlayPoint(
        id: 'nah',
        position: MapPosition(latitude: 48.1351, longitude: 11.582),
        styleId: 'fact.hist.uncollected',
        state: 'uncollected',
      ),
      MapOverlayPoint(
        id: 'fern',
        position: MapPosition(latitude: 48.3, longitude: 11.582),
        styleId: 'fact.hist.uncollected',
        state: 'uncollected',
      ),
    ],
  );

  /// Baut den Container für einen Test.
  ///
  /// [withFakeHost] `false` lässt die **echte** `MapHostRegistry` stehen. Das
  /// braucht genau eine Prüfung, und sie ist der Grund, warum es den Schalter
  /// gibt: der Doppelgänger meldet nichts, die Registry meldet
  /// `map.host.missing`, sobald jemand ohne Karte nach der Kamera fragt.
  ProviderContainer newContainer({
    bool withFakeHost = true,
    DiagnosticSink? diagnostics,
    MapOverlay overlay = factOverlay,
    CollectionRepository? collection,
    ProgressSnapshot? serverProgress,
    List<City> cities = const <City>[],
    AppLanguage language = AppLanguage.de,
    // Diese Tests setzen voraus, dass die Karte mitdreht; der Standard der
    // App ist Norden oben und hat eigene Tests.
    MapOrientation mapOrientation = MapOrientation.heading,
  }) {
    // **Mit `addTearDown`, und das ist seit Schritt 12 keine Kosmetik mehr:**
    // an diesem Container hängen jetzt eine `MapHostRegistry` und ein
    // Abonnement auf den Ortungsstrom, deren `ref.onDispose` sonst nie läuft.
    final container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        citiesProvider.overrideWith((ref) async => cities),
        // P65: die Stadtkugeln unter Zoom 11 zählen Geschichten je Stadt.
        // Ohne diese Zeile lüde jede Gruppen-Prüfung auf kleinem Zoom alle
        // Fakten über ein fehlendes Repository und hinterließe einen
        // Wiederholungs-Timer. Die Kugeln selbst prüft
        // `map_city_orbs_test.dart`.
        cityStoryCountsProvider.overrideWithValue(
          const AsyncValue<Map<String, int>>.data(<String, int>{}),
        ),
        if (withFakeHost) mapHostProvider.overrideWithValue(host),
        if (diagnostics != null)
          diagnosticSinkProvider.overrideWithValue(diagnostics),
        locationServiceProvider.overrideWithValue(location),
        orientationServiceProvider.overrideWithValue(orientation),
        mapOrientationStoreProvider.overrideWithValue(
          InMemoryMapOrientationStore(mapOrientation),
        ),
        // **Ohne diesen Override endet jeder Test hier in „A Timer is still
        // pending".** Der Standard `unavailableFactRepository` wirft, und
        // Riverpod 3 wiederholt einen gescheiterten Provider von sich aus bis
        // zu zehnmal mit wachsender Pause
        // (`provider_container.dart:982-996`); der erste dieser Timer
        // überlebt den Widget-Baum.
        //
        // Überschrieben wird die **Überlagerung** und nicht das Repository:
        // dieser Test misst die Verdrahtung des Bildschirms, und die Strecke
        // vom Fakt zur Überlagerung steht vollständig in
        // `fact_overlay_test.dart`.
        factOverlayProvider.overrideWith((ref) async => overlay),
        // P08c: mit einem Repository ist jemand angemeldet, ohne ist es ein
        // Gast. Die Uhr steht eine Sekunde nach `fixAt()`, sonst wäre jede
        // Testortung für die Vorprüfung uralt.
        if (collection != null) ...[
          collectionRepositoryProvider.overrideWithValue(collection),
          collectionSignedInProvider.overrideWithValue(true),
        ],
        // P09: mit einem Stand ist ein Konto angemeldet, ohne ein Gast.
        if (serverProgress != null) ...[
          progressRepositoryProvider.overrideWithValue(
            _FixedProgress(serverProgress),
          ),
          progressionAccountProvider.overrideWithValue('konto-1'),
        ],
        collectClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 15, 18, 0, 1),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required ProviderContainer container,
    bool branchIsActive = true,
    Duration Function()? now,
    Widget? huntOverlay,
    BalloonImageBuilder? buildBalloonImages,
    UserMarkerBuilder? userMarker,
    VoidCallback? onShowCities,
  }) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: AnchorScope(
            knownMissingAnchors: DiscoveryAnchors.knownMissing,
            child: Scaffold(
              // Dieselbe Verpackung, die `go_router 18.0.0` um jeden Zweig
              // seiner Shell legt (`route.dart:1630-1634`): `Offstage` plus
              // `TickerMode`. Der `TickerMode` ist der Teil, an dem dieser
              // Bildschirm erkennt, ob er sichtbar ist.
              body: TickerMode(
                enabled: branchIsActive,
                child: MapPage(
                  // Dieselbe Zusammensetzung wie in `MapRoute.build`, dem
                  // Kompositions-Adapter auf App-Ebene: `discovery` darf
                  // `map/presentation/` nicht selbst importieren (Regel 18).
                  mapSurface: mapSurfaceStandIn,
                  huntOverlay: huntOverlay,
                  userMarker: userMarker,
                  onShowCities: onShowCities,
                  now: now,
                  buildBalloonImages:
                      buildBalloonImages ?? buildFactBalloonImages,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder anchorOf(AnchorId id) => find.byWidgetPredicate(
    (widget) => widget is AnchorTarget && widget.anchorId == id,
  );

  DevicePosition fixAt({
    double latitude = 48.1351,
    double longitude = 11.582,
    double accuracy = 8,
  }) => DevicePosition(
    latitude: latitude,
    longitude: longitude,
    accuracyInMeters: accuracy,
    measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
  );

  /// Ein geprüfter Kopfwert des Kompasses.
  DeviceHeading headingAt(double degrees) => DeviceHeading.tryFrom(degrees)!;

  /// Die Karte meldet sich mit einer Startkamera, wie `bindSurface` es tut.
  Future<void> mapComesAlive(
    WidgetTester tester, {
    double zoom = 14,
    double bearing = 0,
  }) async {
    host.bind(
      MapCameraView(
        center: const MapPosition(latitude: 48.1351, longitude: 11.582),
        zoom: zoom,
        bearing: bearing,
        pitch: 35,
      ),
    );
    await tester.pump();
  }

  /// Schiebt eine Ortung in den Strom und lässt sie ankommen.
  ///
  /// **Zweimal gepumpt, und das ist kein Aberglaube.** Der erste Umlauf stellt
  /// die Stromausgabe zu, der Zuhörer setzt daraufhin den Zustand, und erst der
  /// zweite baut die Oberfläche neu. Wer nur einmal pumpt, sieht die Absicht
  /// beim Host, aber eine Stadt-Pille, die noch nicht antippbar ist.
  Future<void> emitFix(WidgetTester tester, DevicePosition position) async {
    location.emit(position);
    await tester.pump();
    await tester.pump();
  }

  group('Aufbau', () {
    testWidgets('Barrierefreiheit der Bedienelemente (P20)', (tester) async {
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();
      await mapComesAlive(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('zeigt das Top-Chrome über der Kartenfläche', (tester) async {
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      expect(find.byType(MapTopChrome), findsOneWidget);
      expect(find.byWidget(mapSurfaceStandIn), findsOneWidget);
      // Und die gebauten Anker sind da. Die zwei Modus-Knöpfe nur, wenn der
      // Umschalter an ist (J6, P32: in v1 aus).
      for (final anchor in <AnchorId>[
        DiscoveryAnchors.coins,
        if (MapMode.switcherVisible) ...<AnchorId>[
          DiscoveryAnchors.modeFactFinder,
          DiscoveryAnchors.modeTour,
        ],
        DiscoveryAnchors.compass,
      ]) {
        expect(anchorOf(anchor), findsOneWidget, reason: anchor.value);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('P83: der Kartennachweis steht unten links über der Leiste', (
      tester,
    ) async {
      // Die Höhe der Tab-Leiste kommt in der App als unteres Padding an
      // (`Scaffold.extendBody`); hier steht sie für die Leiste.
      const double barHeight = 90;
      tester.view.padding = const FakeViewPadding(bottom: barHeight * 3);
      addTearDown(tester.view.reset);
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      final Finder attribution = find.byType(MapAttribution);
      expect(attribution, findsOneWidget);
      final Rect rect = tester.getRect(attribution);
      final Size screen =
          tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rect.left, MapAttribution.sideInset);
      expect(rect.bottom, screen.height - barHeight - MapAttribution.bottomGap);
      expect(
        find.text('© OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles'),
        findsOneWidget,
      );
      // Ein Tipp trifft ihn und nicht eine Ebene darüber.
      final Finder chipFinder = find.descendant(
        of: attribution,
        matching: find.byType(DecoratedBox),
      );
      final RenderObject chip = tester.renderObject(chipFinder);
      expect(
        tester
            .hitTestOnBinding(tester.getCenter(chipFinder))
            .path
            .any((entry) => entry.target == chip),
        isTrue,
      );
    });

    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(390, 844), 1),
      (const Size(320, 568), 1),
      (const Size(320, 568), 2),
    ]) {
      testWidgets('E-248: neben dem Nachweis bleibt Platz für den Knopf der '
          'Karte, ${size.width.toInt()} breit, Schrift $scale', (tester) async {
        const double barHeight = 90;
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(bottom: barHeight);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpPage(tester, container: newContainer());
        await tester.pumpAndSettle();

        final Rect button = Rect.fromLTWH(
          size.width - mapCreditButtonInset - mapCreditButtonSize,
          size.height -
              barHeight -
              mapCreditButtonBottomGap -
              mapCreditButtonSize,
          mapCreditButtonSize,
          mapCreditButtonSize,
        );
        expect(
          tester.getRect(find.byType(MapAttribution)).overlaps(button),
          isFalse,
        );
      });
    }

    testWidgets('zeigt einem Gast ohne Stadt den leeren Stand', (tester) async {
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      final chrome = tester.widget<MapTopChrome>(find.byType(MapTopChrome));
      // Keine erfundenen Werte: alle vier sind der Zustand, den die PWA bei
      // leerem Speicher und ohne Stadt selbst anzeigt.
      expect(chrome.coins, 0);
      expect(chrome.level, 1);
      expect(chrome.levelPercent, 0);
      expect(chrome.cityName, 'Unterwegs');
      // Sichtbar und nicht nur gesetzt.
      expect(find.text('0'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Unterwegs'), findsOneWidget);
    });

    testWidgets('die Stadt-Pille folgt der Kartenmitte durch zwei Städte', (
      tester,
    ) async {
      final container = newContainer(
        cities: const <City>[_muenchen, _rom],
        language: AppLanguage.en,
      );
      await pumpPage(tester, container: container);
      await tester.pumpAndSettle();
      expect(find.text('Exploring'), findsOneWidget);

      Future<void> panTo(double latitude, double longitude) async {
        host.bind(
          MapCameraView(
            center: MapPosition(latitude: latitude, longitude: longitude),
            zoom: 14,
            bearing: 0,
            pitch: 35,
          ),
        );
        await tester.pumpAndSettle();
      }

      await panTo(48.14, 11.57);
      expect(find.text('Munich'), findsOneWidget);
      await panTo(41.9, 12.49);
      expect(find.text('Rom'), findsOneWidget);
      await panTo(64.15, -21.94);
      expect(find.text('Exploring'), findsOneWidget);
    });

    testWidgets('lässt die Karte unten und das Chrome oben liegen', (
      tester,
    ) async {
      // Die Reihenfolge im `Stack` ist die Zeichenreihenfolge. Stünde die Karte
      // oben, verdeckte sie Münzen, Stadt-Pille und Kompass vollständig, und
      // kein Tipp käme mehr an.
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      final Stack stack = tester.widget<Stack>(
        find
            .ancestor(
              of: find.byWidget(mapSurfaceStandIn),
              matching: find.byType(Stack),
            )
            .first,
      );
      // `identical` und nicht `isA`: geprüft wird die Durchreiche, nicht der
      // Typ. Ein `MapPage`, das sich seine Fläche selbst baute, käme hier
      // durch, solange sie nur denselben Typ hätte.
      expect(identical(stack.children.first, mapSurfaceStandIn), isTrue);
      // Nur die Standort-Erklärkarte darf darüber (J173).
      expect(stack.children.sublist(stack.children.length - 2), <Matcher>[
        isA<MapTopChrome>(),
        isA<LocationPrimeLayer>(),
      ]);
    });

    testWidgets('die Nadel folgt der Kartenblickrichtung', (tester) async {
      // **Vorher zeigte sie eine Richtung an, die die Karte nicht hatte.** Sie
      // stand fest auf 0, während der Nutzer seit Schritt 12 mit zwei Fingern
      // drehen darf (`screen-map.jsx:1683-1688`). Die Quelle dreht die Nadel
      // gegen die Kartenblickrichtung (`:1792`), und dafür braucht es keinen
      // Gerätekompass, nur den Kamerastrom, den dieser Bildschirm ohnehin
      // abonniert.
      await pumpPage(
        tester,
        container: newContainer(mapOrientation: MapOrientation.north),
      );
      await tester.pumpAndSettle();

      MapTopChrome chromeNow() =>
          tester.widget<MapTopChrome>(find.byType(MapTopChrome));

      expect(
        chromeNow().bearingDegrees,
        MapPage.placeholderCamera.bearing,
        reason: 'bis die Karte steht, gilt die Blickrichtung der Startkamera',
      );

      await mapComesAlive(tester, bearing: 90);
      // Zweimal gepumpt, wie bei einer Ortung: der erste Umlauf stellt die
      // Stromausgabe zu, der Zuhörer setzt den Zustand, erst der zweite baut
      // die Oberfläche neu.
      await tester.pump();

      expect(chromeNow().bearingDegrees, 90);

      // Und sie kommt bis zur Anzeige durch, nicht nur bis zum Parameter.
      // Die Nadel steht nur da, solange die Kamera dem Nutzer folgt (P123).
      await emitFix(tester, fixAt());
      final rotation = tester.widget<Transform>(
        find
            .descendant(
              of: anchorOf(DiscoveryAnchors.compass),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(rotation.transform.getRotation().storage[1], closeTo(-1, 0.001));
    });

    testWidgets('ohne Jagd-Overlay zeigt der Bildschirm dafür nichts an', (
      tester,
    ) async {
      // `huntOverlay` ist nullbar, siehe `MapPage.huntOverlay`: der weit
      // überwiegende Normalzustand ist, dass keine Jagd läuft.
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('jagd-pille')), findsNothing);
    });

    testWidgets(
      'das Jagd-Overlay liegt über der Karte und unter dem Top-Chrome',
      (tester) async {
        const Widget huntOverlayStandIn = SizedBox(
          key: ValueKey<String>('jagd-pille'),
        );
        await pumpPage(
          tester,
          container: newContainer(),
          huntOverlay: huntOverlayStandIn,
        );
        await tester.pumpAndSettle();

        expect(find.byWidget(huntOverlayStandIn), findsOneWidget);

        final Stack stack = tester.widget<Stack>(
          find
              .ancestor(
                of: find.byWidget(mapSurfaceStandIn),
                matching: find.byType(Stack),
              )
              .first,
        );
        final int mapIndex = stack.children.indexOf(mapSurfaceStandIn);
        final int chromeIndex = stack.children.lastIndexWhere(
          (widget) => widget is MapTopChrome,
        );
        final int overlayIndex = stack.children.indexWhere(
          (widget) =>
              widget is Positioned && widget.child == huntOverlayStandIn,
        );
        expect(overlayIndex, greaterThan(mapIndex));
        expect(overlayIndex, lessThan(chromeIndex));
      },
    );

    testWidgets('die dunkle Fassung bleibt unverdrahtet', (tester) async {
      // `mapDark` wird in der Quelle nie `true`, siehe `MapTopChrome.isDark`.
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      expect(
        tester.widget<MapTopChrome>(find.byType(MapTopChrome)).isDark,
        isFalse,
      );
    });

    test('die Startkamera ist die Rückfallkamera der Quelle', () {
      // **Sie war nirgends festgenagelt.** `zoom: 14, pitch: 35` auf `9` und
      // `3` zu ändern überlebte die ganze Suite, und der Flächen-Test schrieb
      // dieselben Zahlen noch einmal als eigenes Literal hin, statt diese
      // Konstante zu benutzen. Jetzt gibt es eine Quelle und eine Prüfung.
      //
      // `screen-map.jsx:1668` nimmt `cachedPos || { lat: 48.1351, lng: 11.5820 }`
      // und setzt damit den Mittelpunkt, `:1673-1675` setzen Zoom, Neigung und
      // Blickrichtung.
      expect(MapPage.placeholderCamera.center.latitude, 48.1351);
      expect(MapPage.placeholderCamera.center.longitude, 11.582);
      expect(MapPage.placeholderCamera.zoom, 14);
      expect(MapPage.placeholderCamera.pitch, 35);
      expect(MapPage.placeholderCamera.bearing, 0);
    });

    testWidgets('der Umschalter folgt dem Schalter für v1', (tester) async {
      // J6, P32: in v1 aus. Die Seite reicht den Schalter nicht selbst durch,
      // sie lässt `MapTopChrome` die Vorgabe nehmen.
      await pumpPage(tester, container: newContainer());
      await tester.pumpAndSettle();

      expect(
        tester.widget<MapTopChrome>(find.byType(MapTopChrome)).showModeToggle,
        MapMode.switcherVisible,
      );
      expect(
        anchorOf(DiscoveryAnchors.modeTour),
        MapMode.switcherVisible ? findsOneWidget : findsNothing,
      );
    });

    testWidgets('die Modus-Wahl erreicht den Zustand wirklich', (tester) async {
      // Ohne sichtbaren Umschalter über den Rückruf, den das Top-Chrome
      // bekommt: geprüft wird die Verdrahtung der Seite, das Antippen selbst
      // prüft `map_top_chrome_test.dart` mit eingeschaltetem Umschalter.
      final container = newContainer();
      await pumpPage(tester, container: container);
      await tester.pumpAndSettle();

      expect(container.read(mapModeProvider), MapMode.factFinder);

      tester
          .widget<MapTopChrome>(find.byType(MapTopChrome))
          .onModeSelected(MapMode.tour);
      await tester.pumpAndSettle();

      expect(container.read(mapModeProvider), MapMode.tour);
      expect(
        tester.widget<MapTopChrome>(find.byType(MapTopChrome)).mode,
        MapMode.tour,
        reason: 'die Oberfläche folgt dem Zustand',
      );
    });
  });

  group('Der erste Fix fällt vom Himmel, jeder weitere folgt', () {
    testWidgets('der erste Fix löst den Sky-Fall aus', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);

      await emitFix(tester, fixAt(latitude: 48.2, longitude: 11.7));

      expect(host.intents, hasLength(1));
      final intent = host.intents.single;
      expect(intent, isA<MapCameraOneShot>());
      expect(intent.change.zoom, skyFallZoom);
      expect(intent.change.pitch, skyFallPitch);
      expect(
        intent.change.center,
        const MapPosition(latitude: 48.2, longitude: 11.7),
        reason:
            'Breite und Länge dürfen dabei nicht tauschen; in jedem anderen '
            'Test dieser Datei sähe der Tausch gleich aus',
      );
    });

    testWidgets('jeder weitere Fix folgt statt zu fallen', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);

      await emitFix(tester, fixAt());
      await emitFix(tester, fixAt(latitude: 48.2));
      await emitFix(tester, fixAt(latitude: 48.3));

      expect(host.intents, hasLength(3));
      expect(host.intents[0], isA<MapCameraOneShot>());
      for (final intent in host.intents.skip(1)) {
        expect(intent, isA<MapCameraFollow>());
        expect(
          (intent as MapCameraFollow).kind,
          MapCameraFollowKind.userPosition,
        );
      }
    });

    testWidgets('eine zu ungenaue Ortung löst gar nichts aus', (tester) async {
      // Der Filter sitzt im Notifier, diese Prüfung hält fest, dass er auch
      // wirkt: ohne ihn fiele der Sky-Fall auf eine Funkzellen-Ortung, und
      // genau davor warnt der Kommentar der Quelle bei `:2740-2741`.
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);

      await emitFix(tester, fixAt(accuracy: 36));

      expect(host.intents, isEmpty);
    });

    testWidgets('ohne Karte wartet der Sky-Fall und wird nachgeholt', (
      tester,
    ) async {
      // **Der Grund, warum es diese Buchführung gibt.** Der Host verwirft jede
      // Absicht, die vor der Karte eintrifft (`map.host.intent_dropped`);
      // fiele der Sky-Fall dort hinein, gäbe es die Eröffnungsanimation nie.
      // Die Quelle hat dasselbe Problem und löst es für ihren
      // zwischengespeicherten Pfad mit `map.once('idle')` (`:1746-1747`).
      await pumpPage(tester, container: newContainer());

      await emitFix(tester, fixAt(latitude: 48.2));
      expect(host.intents, isEmpty, reason: 'noch gibt es keine Karte');

      await mapComesAlive(tester);

      expect(host.intents, hasLength(1));
      expect(host.intents.single, isA<MapCameraOneShot>());
      expect(host.intents.single.change.zoom, skyFallZoom);
    });

    testWidgets('nachgeholt wird auf die neueste Ortung', (tester) async {
      // Die Quelle kennt den Fall nicht, weil sie den Sky-Fall nie aufhebt.
      // Wer eine Minute später auf die Karte kommt, soll dorthin fallen, wo er
      // steht, und nicht dorthin, wo er stand.
      await pumpPage(tester, container: newContainer());

      await emitFix(tester, fixAt(latitude: 48.2));
      await emitFix(tester, fixAt(latitude: 48.4));
      await mapComesAlive(tester);

      expect(host.intents.single.change.center?.latitude, 48.4);
    });

    testWidgets('der Sky-Fall passiert genau einmal', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());

      // Zweite Kamerameldung und weitere Ortungen: nichts davon darf einen
      // zweiten Sky-Fall auslösen. Der Riegel `skyFallDone` der Quelle
      // (`:1726-1729`).
      await mapComesAlive(tester, zoom: 16.5);
      await emitFix(tester, fixAt(latitude: 48.9));

      final skyFalls = host.intents
          .where((intent) => intent.change.zoom == skyFallZoom)
          .toList();
      expect(skyFalls, hasLength(1));
    });
  });

  group('Die Karte steht nach dem Sky-Fall (P33)', () {
    // Das Tutorial wartet auf dieses Signal, `7ec853f`: vorher stehen Figur
    // und Ballons nicht an ihrem Platz.
    testWidgets('erst nach Flug und Ruhe, nicht beim Abgeben', (tester) async {
      final container = newContainer();
      await pumpPage(tester, container: container);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());

      expect(container.read(mapSettledProvider), isFalse);

      await tester.pump(
        skyFallDuration + mapSettleCalm - const Duration(milliseconds: 1),
      );
      expect(
        container.read(mapSettledProvider),
        isFalse,
        reason: 'der Flug samt Ruhe ist noch nicht vorbei',
      );

      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(mapSettledProvider), isTrue);
    });

    testWidgets('ohne Ortung spätestens nach acht Sekunden', (tester) async {
      final container = newContainer();
      await pumpPage(tester, container: container);
      await mapComesAlive(tester);

      await tester.pump(mapSettleFallback - const Duration(milliseconds: 1));
      expect(container.read(mapSettledProvider), isFalse);

      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(mapSettledProvider), isTrue);
    });

    testWidgets('ein später Fix verschiebt das Ende hinter seinen Flug', (
      tester,
    ) async {
      final container = newContainer();
      await pumpPage(tester, container: container);
      await mapComesAlive(tester);

      await tester.pump(const Duration(seconds: 7));
      await emitFix(tester, fixAt());
      await tester.pump(const Duration(seconds: 1));

      expect(container.read(mapSettledProvider), isFalse);

      await tester.pump(skyFallDuration + mapSettleCalm);
      expect(container.read(mapSettledProvider), isTrue);
    });

    testWidgets('ohne Karte nie', (tester) async {
      final container = newContainer();
      await pumpPage(tester, container: container);
      await emitFix(tester, fixAt());

      await tester.pump(const Duration(seconds: 20));

      expect(container.read(mapSettledProvider), isFalse);
    });

    testWidgets('im verdeckten Zweig wartet die Meldung auf die Rückkehr', (
      tester,
    ) async {
      final container = newContainer();
      await pumpPage(tester, container: container, branchIsActive: false);
      await mapComesAlive(tester);

      await tester.pump(mapSettleFallback);
      expect(container.read(mapSettledProvider), isFalse);

      await pumpPage(tester, container: container);
      await tester.pump();
      expect(container.read(mapSettledProvider), isTrue);
    });
  });

  group('Im unsichtbaren Zweig bewegt sich die Karte nicht', () {
    testWidgets('inaktiv gibt der Bildschirm keine Absicht ab', (tester) async {
      // `go_router` entsorgt den Zweig beim Tabwechsel nicht, es legt ihn nur
      // offstage und schaltet den `TickerMode` ab. Ohne diese Sperre zöge die
      // Karte im Hintergrund weiter.
      final container = newContainer();
      await pumpPage(tester, container: container, branchIsActive: false);
      await mapComesAlive(tester);

      await emitFix(tester, fixAt());
      await emitFix(tester, fixAt(latitude: 48.2));

      expect(host.intents, isEmpty);
      expect(
        container.read(userLocationProvider).acceptedFixes,
        2,
        reason:
            'der Ortungsstrom läuft weiter, er trägt später Audio-Beacon und '
            'Geofencing',
      );
    });

    testWidgets('beim Sichtbarwerden wird der Sky-Fall nachgeholt', (
      tester,
    ) async {
      final container = newContainer();
      await pumpPage(tester, container: container, branchIsActive: false);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt(latitude: 48.2));
      expect(host.intents, isEmpty);

      await pumpPage(tester, container: container);
      await tester.pump();

      expect(host.intents, hasLength(1));
      expect(host.intents.single.change.zoom, skyFallZoom);
    });

    testWidgets('danach folgt die Karte wieder', (tester) async {
      final container = newContainer();
      await pumpPage(tester, container: container, branchIsActive: false);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());
      await pumpPage(tester, container: container);
      await tester.pump();
      host.intents.clear();

      await emitFix(tester, fixAt(latitude: 48.2));

      expect(host.intents.single, isA<MapCameraFollow>());
    });
  });

  group('Kein zweiter Sky-Fall beim Tabwechsel (P30)', () {
    testWidgets('weg und zurück: der Sky-Fall bleibt einer', (tester) async {
      // `5e06a2f`: in der Quelle fiel die Figur bei jeder Rückkehr auf die
      // Karte erneut vom Himmel, weil der Browser eine CSS-Animation beim
      // Sichtbarwerden neu startet. Hier gibt es den Einflug der Figur nicht,
      // aber den Kamera-Sky-Fall, und der hängt am Riegel im `State`.
      // `go_router` legt den Zweig beim Tabwechsel nur offstage und schaltet
      // den `TickerMode` ab; dieser Test geht den Weg zweimal hin und zurück.
      final container = newContainer();
      await pumpPage(tester, container: container);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());
      expect(
        host.intents.where((intent) => intent.change.zoom == skyFallZoom),
        hasLength(1),
        reason: 'Vorbedingung: der erste Fix hat den Sky-Fall ausgelöst.',
      );

      for (int round = 0; round < 2; round++) {
        await pumpPage(tester, container: container, branchIsActive: false);
        await tester.pump();
        await pumpPage(tester, container: container);
        await tester.pump();
      }
      await emitFix(tester, fixAt(latitude: 48.2));

      expect(
        host.intents.where(
          (intent) =>
              intent.change.zoom == skyFallZoom &&
              intent.change.pitch == skyFallPitch,
        ),
        hasLength(1),
      );
      expect(host.intents.last, isA<MapCameraFollow>());
    });
  });

  group('Die Figur (P30)', () {
    /// Die Hinweise, die der Bildschirm der Figur zuletzt mitgab.
    UserMarkerCues? cues;

    /// Ein Bauplan, der die Hinweise festhält und eine Attrappe zeichnet.
    Widget recordCues(UserMarkerCues given) {
      cues = given;
      return const SizedBox(key: ValueKey<String>('figur'));
    }

    setUp(() => cues = null);

    testWidgets('ohne Kompass gibt es keinen Kegel', (tester) async {
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);
      await mapComesAlive(tester);

      expect(cues!.headingDegrees.value, isNull);
    });

    testWidgets('mit dem ersten Kopfwert zeigt der Kegel die geglättete '
        'Richtung', (tester) async {
      // Dieselbe Richtung, mit der die Karte mitdreht, und nicht der Rohwert.
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);
      await mapComesAlive(tester);

      orientation.emit(headingAt(100));
      await tester.pump();
      await tester.pump();

      expect(
        cues!.headingDegrees.value,
        SmoothedBearing(0).towards(100).degrees,
      );
    });

    testWidgets('ein toter Kompass nimmt den Kegel weg, ein neuer Kopfwert '
        'bringt ihn zurück', (tester) async {
      final TestClock clock = TestClock();
      await pumpPage(
        tester,
        container: newContainer(),
        now: clock.call,
        userMarker: recordCues,
      );
      orientation.emit(headingAt(100));
      await tester.pump();
      await tester.pump();
      expect(cues!.headingDegrees.value, isNotNull);

      clock.advance(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 6));
      expect(
        cues!.headingDegrees.value,
        isNull,
        reason:
            'sechs Sekunden ohne Kopfwert: der Kegel behauptete eine '
            'Richtung, die keiner mehr misst',
      );

      orientation.emit(headingAt(120));
      await tester.pump();
      await tester.pump();
      expect(cues!.headingDegrees.value, isNotNull);
    });

    testWidgets('ein Tipp auf die Figur jubelt, wenn die Kamera folgt', (
      tester,
    ) async {
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());
      host.intents.clear();

      cues!.onTap();
      await tester.pump();

      expect(cues!.cheers.value, 1);
      expect(host.intents, isEmpty, reason: 'Jubel bewegt keine Kamera.');
    });

    testWidgets('folgt sie nicht, holt der Tipp zurück und jubelt nicht', (
      tester,
    ) async {
      // `if (camModeRef.current !== 'follow') { recenterRef.current?.();
      // return; }` (`screen-map.jsx:3045`).
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);
      await mapComesAlive(tester);
      await emitFix(tester, fixAt());
      host.intents.clear();
      host.following = false;

      cues!.onTap();
      await tester.pump();

      expect(cues!.cheers.value, 0);
      final MapCameraIntent intent = host.intents.single;
      expect(intent, isA<MapCameraOneShot>());
      expect(intent.change.zoom, mapHomeZoom);
      expect(intent.change.center?.latitude, 48.1351);
    });

    testWidgets('der Text für Bildschirmleser ist der der Quelle', (
      tester,
    ) async {
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);

      expect(cues!.tapLabel, 'Deine Figur jubeln lassen');
    });

    testWidgets('Sammeln lässt die Figur jubeln', (tester) async {
      // Im Erfolgszweig von `triggerCollect`, zugleich mit dem Münzflug
      // (`screen-map.jsx:4906`).
      const MapOverlay numericOverlay = MapOverlay(
        id: factOverlayId,
        points: <MapOverlayPoint>[
          MapOverlayPoint(
            id: '7',
            position: MapPosition(latitude: 48.1351, longitude: 11.582),
            styleId: 'fact.hist.uncollected',
            state: 'uncollected',
          ),
        ],
      );
      await pumpPage(
        tester,
        container: newContainer(overlay: numericOverlay),
        userMarker: recordCues,
      );
      await mapComesAlive(tester, zoom: 16);
      expect(cues!.cheers.value, 0);

      // Erst südlich, dann am Fakt: nur das Ankommen sammelt (P29).
      await emitFix(tester, fixAt(latitude: 48.1351 - 0.003));
      await emitFix(tester, fixAt());

      expect(cues!.cheers.value, 1);
    });

    testWidgets('die Figur liegt über den Ballons und unter dem Münzflug', (
      tester,
    ) async {
      // `MAP_AVATAR_Z = 500` (`screen-map.jsx:767-768`): vor jedem Pin.
      // Malreihenfolge in Flutter ist die Reihenfolge im `Stack`.
      await pumpPage(tester, container: newContainer(), userMarker: recordCues);

      final Stack stack = tester.widget<Stack>(
        find
            .descendant(
              of: find.byType(FactCollectOverlay),
              matching: find.byType(Stack),
            )
            .first,
      );
      final List<Widget> children = stack.children;
      // In einer Hülle, die den Ballons ihre Tipps lässt (P121).
      final int figure = children.indexWhere(
        (Widget w) =>
            w is SingleChildRenderObjectWidget &&
            switch (w.child) {
              Visibility(child: Stack(:final List<Widget> children)) =>
                children.single.key == const ValueKey<String>('figur'),
              _ => false,
            },
      );
      final int balloons = children.indexWhere(
        (Widget w) => w is FactBalloonOverlay,
      );
      final int wayPin = children.indexWhere(
        (Widget w) => w is FactWayTargetPin,
      );
      expect(figure, greaterThan(balloons));
      expect(figure, greaterThan(wayPin));
      expect(figure, balloons + 2, reason: 'direkt über dem Ziel-Pin');
    });
  });

  group('Die drei Bedienelemente bewegen die Kamera', () {
    testWidgets('die Stadt-Pille öffnet das Städte-Blatt, auch ohne Ortung', (
      tester,
    ) async {
      // P42, `screen-map.jsx:5020-5032`. Bis dahin zentrierte der Tipp neu
      // und war ohne Ortung tot.
      var opened = 0;
      await pumpPage(
        tester,
        container: newContainer(),
        onShowCities: () => opened++,
      );
      await mapComesAlive(tester);
      host.intents.clear();

      await tester.tap(find.text('Unterwegs'));
      await tester.pump();

      expect(opened, 1);
      expect(host.intents, isEmpty, reason: 'der Tipp bewegt die Karte nicht');
    });

    testWidgets('ohne Ziel ist die Stadt-Pille kein Knopf', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);

      expect(
        tester.widget<MapTopChrome>(find.byType(MapTopChrome)).onCityTap,
        isNull,
      );
    });

    testWidgets('der kurze Druck auf den Kompass zentriert neu und löst das '
        'Einrasten', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester, zoom: 17);
      await emitFix(tester, fixAt());
      host.intents.clear();
      // Von Hand gedreht oder verschoben: die Kamera folgt nicht (P26c).
      host.following = false;

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();

      final intent = host.intents.single;
      expect(intent, isA<MapCameraCommand>());
      expect(intent.change.zoom, mapHomeZoom);
      expect(releasesBearingLock(intent), isTrue);
      expect(clearsFollowAnchor(intent), isFalse);
    });

    testWidgets('der kurze Druck ohne Ortung löst nur das Einrasten', (
      tester,
    ) async {
      // **Die bewusste Abweichung von der Quelle, auf Seitenebene.** Dort
      // entsteht ohne Position gar kein Kameraaufruf (`recenter` kehrt bei
      // `:2978-2979` sofort zurück), hier entsteht ein Befehl mit leerer
      // Änderung, weil das Einrasten nur über einen Befehl lösbar ist
      // (`:3182`, unbedingt). Ohne diese Probe auf Seitenebene überlebte die
      // Mutation `if (camera == null)` zu `if (camera == null || _target ==
      // null)` die ganze Suite, weil der einzige andere Test ohne Ortung den
      // **langen** Druck benutzt.
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();

      final intent = host.intents.single;
      expect(intent, isA<MapCameraCommand>());
      expect(intent.change.center, isNull);
      expect(intent.change.zoom, isNull);
      expect(intent.change.bearing, isNull);
      expect(intent.change.pitch, isNull);
      expect(intent.motion, const MapCameraImmediate());
      expect(releasesBearingLock(intent), isTrue);
    });

    testWidgets('ohne Karte fragt der Bildschirm den Host nicht nach der '
        'Kamera', (tester) async {
      // **Hier steht ausnahmsweise die echte Registry und kein
      // Doppelgänger**, denn nur sie meldet. `MapHost.camera` ohne
      // eingeklinkten Host gibt `map.host.missing`, und das ist als
      // Verdrahtungsfehler gedacht und nicht als Normalfall jedes
      // Startvorgangs; deshalb merkt sich `MapPage`, ob die Karte lebt, statt
      // zu fragen. Nachgemessen: den Wächter zu entfernen, überlebte alle 1177
      // Tests, weil jeder andere Test hier einen Fake benutzt, der gar nichts
      // meldet.
      final sink = RecordingDiagnosticSink();
      await pumpPage(
        tester,
        container: newContainer(withFakeHost: false, diagnostics: sink),
      );

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();

      expect(
        sink.events
            .where(
              (event) =>
                  event.name == MapHostRegistry.missingHostEvent &&
                  event.attributes['access'] == 'camera',
            )
            .toList(),
        isEmpty,
      );
    });

    testWidgets('ohne Karte bewegt kein Knopf etwas', (tester) async {
      // Ohne `bindSurface` hat der Host keine Kamera, und ohne Kamera gibt es
      // keinen aktuellen Zoom, gegen den `max(zoom, 15)` rechnen könnte.
      await pumpPage(tester, container: newContainer());

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();
      await tester.pump();

      expect(host.intents, isEmpty);
    });
  });

  group('Ausrichtung Norden oder Blickrichtung (P26c)', () {
    testWidgets('bei Norden oben dreht ein Kopfwert die Karte nicht', (
      tester,
    ) async {
      await pumpPage(
        tester,
        container: newContainer(mapOrientation: MapOrientation.north),
      );
      await mapComesAlive(tester, zoom: 17);
      await emitFix(tester, fixAt());
      host.intents.clear();

      orientation.emit(headingAt(90));
      await tester.pump();

      expect(host.intents.where((i) => i.change.changesBearing), isEmpty);
    });

    testWidgets('folgt die Kamera, schaltet der Kompass auf Mitdrehen um', (
      tester,
    ) async {
      final container = newContainer(mapOrientation: MapOrientation.north);
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 17);
      await emitFix(tester, fixAt());
      host.intents.clear();

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();

      expect(container.read(mapOrientationProvider), MapOrientation.heading);
      final intent = host.intents.single;
      expect(intent.change.zoom, isNull, reason: 'kein Zurückholen');
      expect(intent.change.bearing, isNotNull);
    });

    testWidgets(
      'Symbol und Beschriftung sagen, was der Tipp gerade tut (P26e)',
      (tester) async {
        final container = newContainer(mapOrientation: MapOrientation.north);
        await pumpPage(tester, container: container);
        await mapComesAlive(tester, zoom: 17);
        expect(
          tester.widget<MapTopChrome>(find.byType(MapTopChrome)).compassSymbol,
          MapCompassSymbol.recenter,
          reason: 'ohne Ortung holt der Tipp zurück',
        );

        await emitFix(tester, fixAt());
        expect(
          tester.widget<MapTopChrome>(find.byType(MapTopChrome)).compassSymbol,
          MapCompassSymbol.needle,
        );

        await tester.tap(anchorOf(DiscoveryAnchors.compass));
        await tester.pump();
        expect(
          tester.widget<MapTopChrome>(find.byType(MapTopChrome)).compassSymbol,
          MapCompassSymbol.heading,
        );

        // Verschoben: der Tipp holt zurück, die Beschriftung sagt das.
        host.following = false;
        // Ein neuer Kamerastand, sonst kommt kein Ereignis an.
        await mapComesAlive(tester, zoom: 17.5);
        await tester.pump();
        expect(
          tester.widget<MapTopChrome>(find.byType(MapTopChrome)).compassSymbol,
          MapCompassSymbol.recenter,
        );
      },
    );

    testWidgets('zurück auf Norden dreht in 500 ms auf 0', (tester) async {
      final container = newContainer();
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 17);
      await emitFix(tester, fixAt());
      host.intents.clear();

      await tester.tap(anchorOf(DiscoveryAnchors.compass));
      await tester.pump();

      expect(container.read(mapOrientationProvider), MapOrientation.north);
      final intent = host.intents.single;
      expect(intent.change.bearing, 0);
      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 500)),
      );
    });
  });

  group('Die Karte folgt dem Kompass, screen-map.jsx:2805-2895', () {
    MapTopChrome chromeOf(WidgetTester tester) =>
        tester.widget<MapTopChrome>(find.byType(MapTopChrome));

    testWidgets('ein Kopfwert löst genau eine Absicht mit der geglätteten, '
        'nicht der rohen Richtung aus', (tester) async {
      // 0 (Startwert der Glättung) und ein Kopfwert von 100 ergeben 25, nicht
      // 100: `0 + (100 - 0) * 0.25 = 25`.
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);
      host.intents.clear();

      orientation.emit(headingAt(100));
      await tester.pump();

      final MapCameraIntent intent = host.intents.single;
      expect(intent, isA<MapCameraFollow>());
      expect(
        (intent as MapCameraFollow).kind,
        MapCameraFollowKind.compassBearing,
      );
      expect(
        intent.change.bearing,
        25,
        reason: 'die geglättete Richtung, nicht der Rohwert 100',
      );
    });

    testWidgets('mehrere Kopfwerte laufen durch dieselbe Glättung, nicht '
        'jeder für sich', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);
      host.intents.clear();

      orientation.emit(headingAt(100));
      await tester.pump();
      orientation.emit(headingAt(100));
      await tester.pump();

      expect(host.intents, hasLength(2));
      expect(
        host.intents[0].change.bearing,
        25,
        reason: 'erster Schritt: 0 nach 100 ergibt 25',
      );
      expect(
        host.intents[1].change.bearing,
        43.75,
        reason:
            'zweiter Schritt von 25 aus, nicht noch einmal von 0: '
            '25 + (100 - 25) * 0.25 = 43.75. Würde jeder Kopfwert für sich '
            'geglättet, stünde hier wieder 25',
      );
    });

    testWidgets('ohne Kopfwerte entsteht keine Absicht', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);
      host.intents.clear();

      await tester.pump(const Duration(seconds: 1));

      expect(
        host.intents.where(
          (intent) =>
              intent is MapCameraFollow &&
              intent.kind == MapCameraFollowKind.compassBearing,
        ),
        isEmpty,
      );
    });

    testWidgets('ohne lebende Karte bleibt der Kopfwert ohne Absicht', (
      tester,
    ) async {
      // Derselbe Wächter wie beim GPS-Folgen, `_canSteer`.
      await pumpPage(tester, container: newContainer());

      orientation.emit(headingAt(100));
      await tester.pump();
      await tester.pump();

      expect(host.intents, isEmpty);
    });

    testWidgets('im unsichtbaren Zweig bleibt der Kopfwert ohne Absicht', (
      tester,
    ) async {
      // Ein einzelner, wiederverwendeter Container über den ganzen Test, wie
      // bei „beim Sichtbarwerden wird der Sky-Fall nachgeholt": zwei frische
      // Container in einem Test ließen den `factOverlayProvider` des ersten
      // ungenutzt und unversorgt stehen liegen.
      final ProviderContainer container = newContainer();
      await pumpPage(tester, container: container, branchIsActive: false);
      await mapComesAlive(tester);
      host.intents.clear();

      orientation.emit(headingAt(100));
      await tester.pump();
      await tester.pump();

      expect(host.intents, isEmpty);
    });

    testWidgets(
      'der Wachhund meldet einen toten Kompass nach mehr als 5 Sekunden, '
      'davor nicht, und ein neuer Kopfwert setzt ihn zurück',
      (tester) async {
        final TestClock clock = TestClock();
        await pumpPage(tester, container: newContainer(), now: clock.call);
        await tester.pump();

        expect(
          chromeOf(tester).isCompassDead,
          isFalse,
          reason: 'unmittelbar nach dem Start ist der Kompass nicht tot',
        );

        // Vier Sekunden, zwei Wachhund-Takte (bei 2 und 4 Sekunden), beide
        // noch unter der 5-Sekunden-Schwelle.
        clock.advance(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 4));
        expect(
          chromeOf(tester).isCompassDead,
          isFalse,
          reason: 'vier Sekunden liegen unter der Schwelle von fünf',
        );

        // Zwei weitere Sekunden, macht sechs seit dem Start: über der
        // Schwelle, und der nächste Takt (bei 6 Sekunden) muss das melden.
        clock.advance(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 2));
        expect(
          chromeOf(tester).isCompassDead,
          isTrue,
          reason: 'sechs Sekunden liegen über der Schwelle von fünf',
        );

        // Ein neuer Kopfwert setzt den Wachhund zurück, ohne auf den
        // nächsten Takt zu warten. Zweimal gepumpt, wie bei einer Ortung: der
        // erste Umlauf stellt die Stromausgabe zu, der Zuhörer setzt den
        // Zustand, erst der zweite baut die Oberfläche neu.
        orientation.emit(headingAt(10));
        await tester.pump();
        await tester.pump();
        expect(chromeOf(tester).isCompassDead, isFalse);
      },
    );

    testWidgets('die Nadel dreht weiter nach der Kartenblickrichtung, ein '
        'Kopfwert allein bewegt sie nicht', (tester) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester, bearing: 40);
      await tester.pump();
      expect(chromeOf(tester).bearingDegrees, 40);

      // Ein Kopfwert allein löst zwar eine Absicht an den Host aus (siehe
      // oben), aber der Doppelgänger führt sie nicht aus und meldet keine
      // neue Kamera zurück; die Nadel darf sich deshalb nicht bewegen.
      orientation.emit(headingAt(200));
      await tester.pump();
      expect(chromeOf(tester).bearingDegrees, 40);

      // Eine echte Kameraänderung dagegen schon.
      await mapComesAlive(tester, bearing: 55);
      await tester.pump();
      expect(chromeOf(tester).bearingDegrees, 55);
    });

    testWidgets('die Kündigung des Kompass-Abonnements im Entsorgen wirkt', (
      tester,
    ) async {
      await pumpPage(tester, container: newContainer());
      await mapComesAlive(tester);
      host.intents.clear();

      await tester.pumpWidget(const SizedBox.shrink());

      // Ohne die Kündigung riefe der Strom `_onHeading` auf einem längst
      // entsorgten `State` auf, entweder mit einer Ausnahme beim `setState`
      // (falls der Kompass zwischenzeitlich als tot markiert war) oder,
      // unauffälliger, mit einer weiteren Absicht an einen `ref`, der nicht
      // mehr gültig ist.
      orientation.emit(headingAt(100));
      await tester.pump();

      expect(host.intents, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('Die Fakten landen auf der Karte', () {
    // **Diese Gruppe läuft in `tester.runAsync`, und das ist gemessen und
    // nicht Geschmack.** `Picture.toImage` antwortet aus der Engine, nicht aus
    // der fingierten Zeit eines `testWidgets`. Entscheidend ist dabei die
    // **Zone und nicht die Wartezeit**: ein Future, das im `didChangeDependencies`
    // innerhalb der fingierten Zeit entsteht, kommt auch nach 200 Millisekunden
    // in `runAsync` nicht zurück; wird dagegen `pumpWidget` selbst innerhalb
    // von `runAsync` gerufen, sind die zwölf Bilder in Millisekunden da.
    // Nachgemessen mit vier Wegwerf-Proben, und mit einer fünften für den
    // vollständigen Rahmen dieser Datei: Riverpod-Container, Ortungsstrom,
    // Kamerastrom und `TickerMode` überstehen es unverändert.
    //
    // Deshalb braucht `MapPage` **keinen Test-Haken** für die Ballonbilder:
    // eine öffentliche Fläche weniger an einem Widget, das der
    // Routen-Adapter baut.

    /// Wartet, bis die zwölf echten Ballonbilder gezeichnet sind.
    ///
    /// `pump` und `pumpAndSettle` helfen dafür nicht: sie treiben die fingierte
    /// Zeit voran, die Bilder entstehen in der echten. Deshalb echte
    /// Wartezeit, gedeckelt, damit ein Ausfall als Zeitüberschreitung mit
    /// Ansage endet und nicht als Hänger.
    Future<void> awaitBalloons(WidgetTester tester) async {
      final Stopwatch watch = Stopwatch()..start();
      while (host.registeredImages.isEmpty &&
          watch.elapsed < const Duration(seconds: 10)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await tester.pump();
    }

    testWidgets('die Bilder gehen vor der Überlagerung an den Host', (
      tester,
    ) async {
      // **Die Reihenfolge ist die Zusicherung.**
      // `MapHost.registerOverlayImages` verlangt, vor `setOverlay` gerufen zu
      // werden; der Host meldet sonst jede Stil-Kennung als
      // `map.overlay.unknown_style`. Die Fakten kommen aus dem Netz, die Bilder
      // aus der Zeichenschleife. Ohne Reihenfolge gewönne, wer schneller ist:
      // kämen die Fakten zuerst, feuerte die Meldung mit allen zwölf
      // Kategorien, und ein „doch alles da" gibt es hinterher nicht. Der
      // einzige Schutz gegen eine wirklich vertippte Kennung wäre damit ein
      // Fehlalarm bei jedem Start.
      await tester.runAsync(() async {
        await pumpPage(tester, container: newContainer());
        await tester.pump();
        await awaitBalloons(tester);
      });

      expect(host.arrivals, <String>['images', 'overlay:discovery.facts']);
    });

    testWidgets('die geladene Überlagerung geht an den Host', (tester) async {
      await tester.runAsync(() async {
        await pumpPage(tester, container: newContainer());
        await tester.pump();
        await awaitBalloons(tester);
      });

      expect(host.overlays, <MapOverlay>[factOverlay]);
    });

    testWidgets('die Ballonbilder werden beim Karten-Host angemeldet', (
      tester,
    ) async {
      // Geprüft wird die **Verdrahtung**: dass der Bildschirm zeichnen lässt,
      // je Kategorie **und Sammelzustand** ein Bild, und mit dem
      // Bildverhältnis des Bildschirms.
      // Was dabei gezeichnet wird, steht in `fact_balloon_images_test.dart`.
      await tester.runAsync(() async {
        await pumpPage(tester, container: newContainer());
        await tester.pump();
        await awaitBalloons(tester);
      });

      expect(
        host.registeredImages,
        hasLength(factCategoryStyles.length * factBalloonStates.length * 2),
      );
      expect(host.registeredImages.first.styleId, 'fact.hist.uncollected');
      // 3 ist das Bildverhältnis, mit dem `flutter test` rechnet. Wer hier
      // stumpf 1 liefert, bekommt auf jedem heutigen Telefon matschige
      // Ballons.
      expect(
        host.registeredImages
            .map((MapOverlayImage image) => image.pixelRatio)
            .toSet(),
        <double>{3},
      );
    });

    testWidgets('scheitert das Zeichnen, wird beim gleichen Bildverhältnis '
        'erneut gezeichnet', (tester) async {
      // Der Bildschirm merkt sich das Bildverhältnis erst **nach** dem
      // Zeichnen. Merkte er es sich vorher, gälte ein gescheiterter Versuch
      // als erledigt, und auf demselben Gerät gäbe es keinen zweiten: die
      // Fakt-Ballons fehlten für den Rest der Sitzung.
      int calls = 0;
      Future<List<MapOverlayImage>> flaky({required double pixelRatio}) {
        calls++;
        if (calls == 1) {
          return Future<List<MapOverlayImage>>.error(
            StateError('Zeichnen gescheitert'),
          );
        }
        return Future<List<MapOverlayImage>>.value(<MapOverlayImage>[
          MapOverlayImage(
            styleId: 'fact.hist.uncollected',
            bytes: Uint8List.fromList(const <int>[137, 80, 78, 71]),
            pixelRatio: pixelRatio,
          ),
        ]);
      }

      final ProviderContainer container = newContainer();
      await pumpPage(tester, container: container, buildBalloonImages: flaky);
      await tester.pump();
      expect(tester.takeException(), isA<StateError>());
      expect(host.registeredImages, isEmpty);

      // Ein Tabwechsel hin und zurück: dasselbe Bildverhältnis, aber ein neuer
      // Lauf von `didChangeDependencies`.
      await pumpPage(
        tester,
        container: container,
        branchIsActive: false,
        buildBalloonImages: flaky,
      );
      await pumpPage(tester, container: container, buildBalloonImages: flaky);
      await tester.pump();

      expect(calls, 2);
      expect(host.registeredImages, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('solange nichts geladen ist, geht nichts an den Host', (
      tester,
    ) async {
      // `AsyncLoading` ist kein Wert. Eine leere Überlagerung in diesem
      // Moment aufzulegen wäre schlimmer als gar keine: sie sähe aus wie eine
      // Stadt ohne Fakten. Der Ladevorgang endet hier nie, das ist der Punkt.
      //
      // **Und die Bilder kommen trotzdem an**, sonst prüfte dieser Test die
      // falsche Sache: ohne sie hielte der Riegel aus der Reihenfolge oben die
      // Überlagerung zurück, und der Test wäre aus dem falschen Grund grün.
      final Completer<MapOverlay> pending = Completer<MapOverlay>();
      addTearDown(() => pending.complete(factOverlay));
      final ProviderContainer container = ProviderContainer(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          mapHostProvider.overrideWithValue(host),
          locationServiceProvider.overrideWithValue(location),
          factOverlayProvider.overrideWith((ref) => pending.future),
        ],
      );
      addTearDown(container.dispose);

      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });

      expect(
        host.registeredImages,
        hasLength(factCategoryStyles.length * factBalloonStates.length * 2),
      );
      expect(host.overlays, isEmpty);
    });

    testWidgets('bei gleichem Bildverhältnis wird nicht neu gezeichnet', (
      tester,
    ) async {
      // `didChangeDependencies` läuft bei jeder Änderung der Umgebung erneut,
      // auch bei einem Tabwechsel. Ohne die Marke entstünden zwölf Bilder je
      // Wechsel.
      final ProviderContainer container = newContainer();
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
        await pumpPage(tester, container: container, branchIsActive: false);
        await tester.pump();
        // Feste Wartezeit, weil hier **nichts** passieren soll und es dafür
        // kein Ereignis zum Abwarten gibt. Ein zweiter Durchgang wäre nach der
        // Messung oben lange fertig.
        await Future<void>.delayed(const Duration(milliseconds: 400));
        await tester.pump();
      });

      expect(
        host.registeredImages,
        hasLength(factCategoryStyles.length * factBalloonStates.length * 2),
      );
    });
  });

  group('Die lebenden Ballons verlassen die native Liste', () {
    // **Warum das sein muss.** Ein Fakt innerhalb von 150 Metern wird von
    // `FactBalloonOverlay` als Widget über der Karte gezeichnet. Bliebe er
    // zusätzlich im Symbol-Layer, stünde er doppelt da: einmal lebend, einmal
    // als stehendes Bild darunter, und auffallen würde es genau dann, wenn er
    // wächst.
    //
    // Die Gruppe läuft aus demselben Grund in `tester.runAsync` wie die
    // vorige: die zwölf Ballonbilder entstehen in der echten Zeit, und ohne
    // sie hält der Riegel der Reihenfolge die Überlagerung zurück.

    Future<void> awaitBalloons(WidgetTester tester) async {
      final Stopwatch watch = Stopwatch()..start();
      while (host.registeredImages.isEmpty &&
          watch.elapsed < const Duration(seconds: 10)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await tester.pump();
    }

    List<String> idsOfLastOverlay() => host.overlays.last.points
        .map((MapOverlayPoint point) => point.id)
        .toList();

    testWidgets('ohne Ortung geht die vollständige Liste hinaus', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);

      expect(idsOfLastOverlay(), <String>['nah', 'fern']);
    });

    testWidgets('ein naher Fakt fehlt in der nativen Liste', (tester) async {
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);
      await emitFix(tester, fixAt());

      expect(idsOfLastOverlay(), <String>['fern']);
    });

    testWidgets('das Ziel eines Wegs fehlt, solange der Weg steht (P27d)', (
      tester,
    ) async {
      // Am Ziel steht der eigene Zielpin; der normale Ballon wird so lange
      // ausgeblendet, sonst stünde er doppelt da (`sm:2672-2674`).
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);
      expect(idsOfLastOverlay(), <String>['nah', 'fern']);

      container
          .read(factWayProvider.notifier)
          .show(
            FactWay(
              factId: 'fern',
              target: overlayWithNearbyFact.points.last.position,
              style: factCategoryStylesByKey['hist']!,
            ),
          );
      await tester.pump();
      expect(idsOfLastOverlay(), <String>['nah']);

      container.read(factWayProvider.notifier).clear();
      await tester.pump();
      expect(idsOfLastOverlay(), <String>['nah', 'fern']);
    });

    testWidgets('das Ziel der Karte unten liegt nativ mit Ring (P65)', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);

      container.read(factCardTargetProvider.notifier).show('fern');
      await tester.pump();

      final MapOverlayPoint far = host.overlays.last.points.last;
      expect(far.id, 'fern');
      expect(far.styleId, endsWith('-target'));
      expect(
        far.state,
        overlayWithNearbyFact.points.last.state,
        reason: 'der Zustand bleibt der Sammelzustand',
      );
      expect(
        host.overlays.last.points.first.styleId,
        isNot(endsWith('-target')),
      );

      container.read(factCardTargetProvider.notifier).show(null);
      await tester.pump();
      expect(
        host.overlays.last.points.last.styleId,
        isNot(endsWith('-target')),
      );
    });

    testWidgets('bei zu kleinem Zoom ist er wieder drin', (tester) async {
      // **Parität und keine Sparmaßnahme.** Die Quelle animiert nur, was als
      // DOM-Marker existiert, und das sind allein die ungruppierten Features
      // (`screen-map.jsx:2043-2045`). Wo nichts lebt, darf auch nichts fehlen,
      // sonst verschwände der Fakt aus seiner Gruppe, ohne dass etwas an
      // seine Stelle träte.
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);
      await emitFix(tester, fixAt());
      expect(idsOfLastOverlay(), <String>['fern']);

      await mapComesAlive(tester, zoom: 15);

      expect(idsOfLastOverlay(), <String>['nah', 'fern']);
    });

    testWidgets('ohne Änderung geht die Liste nicht noch einmal hinaus', (
      tester,
    ) async {
      // **Jeder `setOverlay` schiebt das vollständige GeoJSON über den
      // Plattformkanal.** Bei fünf Ortungen je Sekunde wäre das fünfmal je
      // Sekunde die ganze Sammlung, ohne dass sich etwas geändert hätte.
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await tester.runAsync(() async {
        await pumpPage(tester, container: container);
        await tester.pump();
        await awaitBalloons(tester);
      });
      await mapComesAlive(tester, zoom: 16);
      await emitFix(tester, fixAt());
      final int afterFirstFix = host.overlays.length;

      // Zweite Ortung an derselben Stelle: dieselbe Nachbarschaft, dieselbe
      // Liste.
      await emitFix(tester, fixAt());

      expect(host.overlays, hasLength(afterFirstFix));
    });
  });

  group('Ein Tipp auf eine Gruppe fährt aufs Rechteck', () {
    // **Genau die Sorte Verdrahtung, die in Schritt 15/16 schon einmal ohne
    // jeden Test durchging** (`REBUILD_STATUS.md`, Muster 10): sechs Zeilen
    // Durchreichung, die in der App wirklich laufen. Geprüft wird deshalb
    // nicht „es entsteht irgendeine Absicht", sondern die wirklich abgegebene
    // Absicht mit Mittelpunkt, Zoom und Dauer.

    const MapOverlayPoint near = MapOverlayPoint(
      id: 'nah',
      position: MapPosition(latitude: 48.1351, longitude: 11.582),
      styleId: 'fact.hist.uncollected',
      state: 'uncollected',
    );
    const MapOverlayPoint far = MapOverlayPoint(
      id: 'fern',
      position: MapPosition(latitude: 48.3, longitude: 11.582),
      styleId: 'fact.hist.uncollected',
      state: 'uncollected',
    );
    const MapOverlay overlayWithTwoFacts = MapOverlay(
      id: factOverlayId,
      points: <MapOverlayPoint>[near, far],
    );
    const MapOverlayGroupTap tapOnFacts = MapOverlayGroupTap(
      overlayId: factOverlayId,
      position: MapPosition(latitude: 48.14, longitude: 11.59),
    );

    /// Lässt eine ausstehende Projektion antworten und die Folgen ankommen.
    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
      'nur der eine Kandidat im Radius geht ins Rechteck, mit 700 ms Dauer',
      (tester) async {
        await pumpPage(
          tester,
          container: newContainer(overlay: overlayWithTwoFacts),
        );
        // Zoom unter `factOverlayMinZoom` (11): `DiscoveryBalloonAnchor` im
        // selben Baum projiziert sonst selbst über denselben Host und
        // verunreinigt `host.projected`, das dieser Test auswertet.
        await mapComesAlive(tester, zoom: 5);
        // Zweimal gepumpt: die erste Ausgabe von `factOverlayProvider` ist
        // `AsyncLoading`, erst danach löst sich das Future auf und
        // `_onFactOverlay` setzt `_latestOverlay`.
        await tester.pump();
        await tester.pump();
        host.intents.clear();

        // Zwei Kandidaten und die Tippstelle gehen in **einem** Aufruf hinaus,
        // in dieser Reihenfolge: `near`, `far`, Tippstelle. `far` liegt weit
        // draußen (1000 Gerätepixel vom Tipp), `near` genau auf ihm.
        host.projectionAnswer = const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 1200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ];
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );

        host.emitGroupTap(tapOnFacts);
        await settle(tester);

        expect(host.projected, hasLength(1), reason: 'ein gemeinsamer Aufruf');
        expect(
          host.projected.single,
          <MapPosition>[near.position, far.position, tapOnFacts.position],
          reason: 'Kandidaten zuerst, die Tippstelle mitprojiziert am Ende',
        );

        expect(host.intents, hasLength(1));
        final MapCameraIntent intent = host.intents.single;
        expect(intent, isA<MapCameraOneShot>());
        expect(
          intent.motion,
          const MapCameraAnimated(Duration(milliseconds: 700)),
        );
        expect(
          intent.change.center,
          near.position,
          reason:
              'nur "nah" liegt im Radius, das Rechteck ist also ein einzelner '
              'Punkt und sein Mittelpunkt ist genau dieser Punkt',
        );
        expect(
          intent.change.zoom,
          18,
          reason:
              'ein Rechteck der Fläche null (ein einzelner Punkt) stellt an '
              'keine Richtung eine Bedingung, `rectFitZoom` liefert dafür '
              'unverändert die Obergrenze 18 zurück (`map_camera_fit_test.dart`, '
              '„Fläche null"); die Untergrenze 16 hebt sie nicht wieder, weil '
              'max(18, 16) = 18',
        );
        expect(intent.change.bearing, isNull);
        expect(intent.change.pitch, isNull);
      },
    );

    testWidgets('beide Kandidaten im Radius: das Rechteck spannt beide auf', (
      tester,
    ) async {
      await pumpPage(
        tester,
        container: newContainer(overlay: overlayWithTwoFacts),
      );
      // Zoom unter `factOverlayMinZoom` (11): `DiscoveryBalloonAnchor` im
      // selben Baum projiziert sonst selbst über denselben Host und
      // verunreinigt `host.projected`, das dieser Test auswertet.
      await mapComesAlive(tester, zoom: 5);
      // Zweimal gepumpt: die erste Ausgabe von `factOverlayProvider` ist
      // `AsyncLoading`, erst danach löst sich das Future auf und
      // `_onFactOverlay` setzt `_latestOverlay`.
      await tester.pump();
      await tester.pump();
      host.intents.clear();

      // Beide Kandidaten liegen jetzt nah am Tipp (50 und 30 Gerätepixel),
      // deutlich innerhalb von 70 Stilpixeln mal 3 (Bildverhältnis der
      // Testumgebung) = 210 Gerätepixeln.
      host.projectionAnswer = const <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 150,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
        MapScreenPoint(
          xInScreenPixels: 230,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
        MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
      ];
      host.viewport = const MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );

      host.emitGroupTap(tapOnFacts);
      await settle(tester);

      final MapCameraIntent intent = host.intents.single;
      expect(
        intent.change.center,
        MapPositionRect.enclosingOrNull(<MapPosition>[
          near.position,
          far.position,
        ])!.center,
      );
    });

    // Zwei weitere Tipps, nur mit anderer Tippstelle als [tapOnFacts]: das
    // reicht, um in `host.projected` zu unterscheiden, welcher Tipp welche
    // Anfrage ausgelöst hat.
    const MapOverlayGroupTap tapOnFactsAgain = MapOverlayGroupTap(
      overlayId: factOverlayId,
      position: MapPosition(latitude: 48.145, longitude: 11.595),
    );
    const MapOverlayGroupTap tapOnFactsLatest = MapOverlayGroupTap(
      overlayId: factOverlayId,
      position: MapPosition(latitude: 48.15, longitude: 11.6),
    );

    testWidgets(
      'drei Tipps kurz hintereinander: kommt die Antwort auf den ersten '
      'erst nach den beiden anderen zurück, entsteht trotzdem nur eine '
      'Absicht, und zwar die zum dritten (letzten) Tipp',
      (tester) async {
        // **Die Probe für Fund 1.** Ohne Sequenzsicherung startet
        // `_onGroupTap` für jeden Tipp eine eigene, unabhängige Anfrage;
        // kommt die Antwort auf den älteren Tipp dann später zurück als die
        // auf den neueren, überschreibt ihre Absicht die frische, und die
        // Kamera fährt auf die falsche Gruppe zurück. Mit der
        // Sequenzsicherung (`_groupTapInFlight`, `_pendingGroupTap`) läuft
        // nie mehr als eine Anfrage gleichzeitig: Die Anfrage zum gemerkten
        // Tipp startet erst, nachdem die laufende beantwortet ist, und deren
        // eigene, jetzt veraltete Antwort löst keine Absicht mehr aus.
        //
        // **Der dritte Tipp prüft zusätzlich, dass es keine Warteschlange
        // gibt.** Trifft er ein, während schon der zweite gemerkt ist, muss
        // er den zweiten verwerfen und an dessen Stelle treten; eine Probe,
        // die den zweiten stattdessen festhielte (der ältere gewinnt statt
        // des neueren), bliebe sonst unentdeckt, weil nur zwei Tipps dafür
        // nicht reichen.
        await pumpPage(
          tester,
          container: newContainer(overlay: overlayWithTwoFacts),
        );
        // Zoom unter `factOverlayMinZoom` (11), aus demselben Grund wie in
        // den anderen Tests dieser Gruppe.
        await mapComesAlive(tester, zoom: 5);
        await tester.pump();
        await tester.pump();
        host.intents.clear();
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );
        host.projectionGates = <Completer<List<MapScreenPoint?>>>[];

        host.emitGroupTap(tapOnFacts);
        await tester.pump();
        host.emitGroupTap(tapOnFactsAgain);
        await tester.pump();
        host.emitGroupTap(tapOnFactsLatest);
        await tester.pump();

        expect(
          host.projectionGates,
          hasLength(1),
          reason:
              'weder der zweite noch der dritte Tipp lösen schon eine '
              'eigene Anfrage aus, solange die erste noch läuft',
        );
        expect(
          host.peakInFlight,
          1,
          reason: 'nie zwei Anfragen gleichzeitig unterwegs',
        );

        // Die Antwort auf den ersten (ältesten) Tipp: „near" liegt auf der
        // Tippstelle, „far" weit weg, die Auswahl wäre also „near".
        host.answerProjectionAt(0, const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 1200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ]);
        await tester.pump();
        await tester.pump();

        expect(
          host.projectionGates,
          hasLength(2),
          reason: 'erst jetzt startet die Anfrage zum gemerkten Tipp',
        );
        expect(
          host.projected[1].last,
          tapOnFactsLatest.position,
          reason:
              'gemerkt bleibt der dritte, jüngste Tipp, nicht der zweite: '
              'es gibt keine Warteschlange, der letzte verwirft jeden '
              'davor',
        );
        expect(
          host.intents,
          isEmpty,
          reason:
              'die Antwort auf den ersten Tipp ist schon veraltet, '
              'sobald ein weiterer gemerkt ist, und gibt keine Absicht ab',
        );

        // Die Antwort auf den gemerkten (dritten) Tipp: umgekehrt, jetzt
        // liegt „far" auf der Tippstelle.
        host.answerProjectionAt(1, const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 1200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ]);
        await tester.pump();
        await tester.pump();

        expect(
          host.intents,
          hasLength(1),
          reason: 'genau eine Absicht insgesamt, nicht eine je Tipp',
        );
        expect(
          host.intents.single.change.center,
          far.position,
          reason:
              'die Absicht gehört zum dritten, gemerkten Tipp, dessen '
              'Antwort "far" auswählt, nicht "near" aus der veralteten '
              'ersten',
        );
      },
    );

    testWidgets('ein Tipp mit fremder overlayId bleibt folgenlos', (
      tester,
    ) async {
      await pumpPage(
        tester,
        container: newContainer(overlay: overlayWithTwoFacts),
      );
      // Zoom unter `factOverlayMinZoom` (11): `DiscoveryBalloonAnchor` im
      // selben Baum projiziert sonst selbst über denselben Host und
      // verunreinigt `host.projected`, das dieser Test auswertet.
      await mapComesAlive(tester, zoom: 5);
      // Zweimal gepumpt: die erste Ausgabe von `factOverlayProvider` ist
      // `AsyncLoading`, erst danach löst sich das Future auf und
      // `_onFactOverlay` setzt `_latestOverlay`.
      await tester.pump();
      await tester.pump();
      host.intents.clear();
      host.viewport = const MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );

      host.emitGroupTap(
        const MapOverlayGroupTap(
          overlayId: 'tours.stations',
          position: MapPosition(latitude: 48.14, longitude: 11.59),
        ),
      );
      await settle(tester);

      expect(host.intents, isEmpty);
      expect(
        host.projected,
        isEmpty,
        reason: 'nicht einmal die Projektion wird angestoßen',
      );
    });

    testWidgets('ohne viewport (vor dem ersten Layout) entsteht keine '
        'Absicht', (tester) async {
      await pumpPage(
        tester,
        container: newContainer(overlay: overlayWithTwoFacts),
      );
      // Zoom unter `factOverlayMinZoom` (11): `DiscoveryBalloonAnchor` im
      // selben Baum projiziert sonst selbst über denselben Host und
      // verunreinigt `host.projected`, das dieser Test auswertet.
      await mapComesAlive(tester, zoom: 5);
      // Zweimal gepumpt: die erste Ausgabe von `factOverlayProvider` ist
      // `AsyncLoading`, erst danach löst sich das Future auf und
      // `_onFactOverlay` setzt `_latestOverlay`.
      await tester.pump();
      await tester.pump();
      host.intents.clear();
      // `host.viewport` bleibt ausdrücklich `null`.

      host.emitGroupTap(tapOnFacts);
      await settle(tester);

      expect(host.intents, isEmpty);
      expect(host.projected, isEmpty);
    });

    testWidgets(
      'ohne Bildschirmlage der Tippstelle selbst entsteht keine Absicht',
      (tester) async {
        await pumpPage(
          tester,
          container: newContainer(overlay: overlayWithTwoFacts),
        );
        // Zoom unter `factOverlayMinZoom` (11), aus demselben Grund wie im
        // ersten Test dieser Gruppe: `DiscoveryBalloonAnchor` soll nicht
        // mitprojizieren.
        await mapComesAlive(tester, zoom: 5);
        await tester.pump();
        await tester.pump();
        host.intents.clear();
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );
        // Die Tippstelle selbst hat keine Bildschirmlage (letztes Element
        // `null`), obwohl beide Kandidaten eine haben.
        host.projectionAnswer = const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 210,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          null,
        ];

        host.emitGroupTap(tapOnFacts);
        await settle(tester);

        expect(host.intents, isEmpty);
      },
    );

    testWidgets(
      'kein Punkt im Radius: keine Absicht, aber eine Diagnose-Meldung',
      (tester) async {
        final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
        await pumpPage(
          tester,
          container: newContainer(
            overlay: overlayWithTwoFacts,
            diagnostics: sink,
          ),
        );
        await mapComesAlive(tester, zoom: 5);
        await tester.pump();
        await tester.pump();
        host.intents.clear();
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );
        // Beide Kandidaten weit weg von der Tippstelle.
        host.projectionAnswer = const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 2000,
            yInScreenPixels: 2000,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 3000,
            yInScreenPixels: 3000,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ];

        host.emitGroupTap(tapOnFacts);
        await settle(tester);

        expect(host.intents, isEmpty);
        expect(
          sink.events.map((event) => event.name),
          contains(groupTapFoundNoMembersEvent),
        );
      },
    );

    testWidgets(
      'nur die Punkte der wirklich gelegten Überlagerung sind Kandidaten, '
      'nicht die vollständige Liste',
      (tester) async {
        // **Die Probe, die die Mutation „volle Liste statt der Überlagerung, '
        // die wirklich auf der Karte liegt" fängt.** `near` lebt gerade als
        // Ballon-Widget und ist deshalb aus der nativen Liste heraus; nur
        // `far` darf noch Kandidat sein.
        final ProviderContainer container = newContainer(
          overlay: overlayWithTwoFacts,
        );
        await pumpPage(tester, container: container);
        await mapComesAlive(tester, zoom: 16);
        await tester.pump();
        await tester.pump();
        await emitFix(tester, fixAt());
        host.intents.clear();
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );
        host.projectionAnswer = const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ];

        host.emitGroupTap(tapOnFacts);
        await settle(tester);

        // **Keine Zusicherung gegen `host.projected` hier**: bei diesem Zoom
        // (16, nötig für `factAnimationRunsAt`) projiziert
        // `DiscoveryBalloonAnchor` im selben Baum über denselben Host mit,
        // und beide Aufrufe landen ununterscheidbar in derselben Liste. Die
        // eigentliche Zusicherung dieses Tests ist ohnehin die Absicht, nicht
        // der Kanalaufruf.
        expect(
          host.intents.single.change.center,
          far.position,
          reason: '"near" lebt gerade und ist kein nativer Kandidat mehr',
        );
      },
    );

    testWidgets('ein Tipp nach dem Entsorgen des Bildschirms bleibt '
        'folgenlos', (tester) async {
      await pumpPage(
        tester,
        container: newContainer(overlay: overlayWithTwoFacts),
      );
      // Zoom unter `factOverlayMinZoom` (11): `DiscoveryBalloonAnchor` im
      // selben Baum projiziert sonst selbst über denselben Host und
      // verunreinigt `host.projected`, das dieser Test auswertet.
      await mapComesAlive(tester, zoom: 5);
      // Zweimal gepumpt: die erste Ausgabe von `factOverlayProvider` ist
      // `AsyncLoading`, erst danach löst sich das Future auf und
      // `_onFactOverlay` setzt `_latestOverlay`.
      await tester.pump();
      await tester.pump();
      host.intents.clear();
      host.viewport = const MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );
      host.pendingProjection = Completer<List<MapScreenPoint?>>();

      host.emitGroupTap(tapOnFacts);
      await tester.pump();

      // Der Bildschirm verschwindet, während die Projektion noch unterwegs
      // ist.
      await tester.pumpWidget(const SizedBox.shrink());

      host.answerProjection(const <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
        MapScreenPoint(
          xInScreenPixels: 1200,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
        MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
      ]);
      await tester.pump();
      await tester.pump();

      expect(host.intents, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ein Tipp, der erst nach dem Entsorgen des Bildschirms eintrifft, '
      'bleibt folgenlos',
      (tester) async {
        // **Anders als der Test oben.** Dort trifft der Tipp noch vor dem
        // Entsorgen ein, nur seine Antwort kommt danach zurück; das prüft
        // `mounted` in der `.then()`-Fortsetzung. Hier trifft der Tipp selbst
        // erst nach dem Entsorgen ein, und das prüft das Abmelden in
        // `dispose`: bliebe `_groupTapSubscription` dort abonniert, riefe der
        // Strom `_onGroupTap` auf einem längst entsorgten `State` auf.
        await pumpPage(
          tester,
          container: newContainer(overlay: overlayWithTwoFacts),
        );
        await mapComesAlive(tester, zoom: 5);
        await tester.pump();
        await tester.pump();
        host.intents.clear();
        host.viewport = const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 800,
        );
        host.projectionAnswer = const <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 1200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
          MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ];

        await tester.pumpWidget(const SizedBox.shrink());

        host.emitGroupTap(tapOnFacts);
        await settle(tester);

        expect(host.intents, isEmpty);
        expect(
          host.projected,
          isEmpty,
          reason:
              'ohne Abonnement erreicht der Tipp `_onGroupTap` gar nicht '
              'erst',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Ein gesammelter Fakt bleibt gesammelt', () {
    // Diese Verdrahtung ist genau die Sorte, die `REBUILD_STATUS.md` als
    // Muster 10 führt: wenige Zeilen Durchreichung, die in der App wirklich
    // laufen und sonst kein Test sieht.

    const MapOverlay numericOverlay = MapOverlay(
      id: factOverlayId,
      points: <MapOverlayPoint>[
        MapOverlayPoint(
          // Eine Zahl, weil `Fact.id` eine ist und weil der automatische
          // Sammelweg alles andere bewusst überspringt.
          id: '7',
          position: MapPosition(latitude: 48.1351, longitude: 11.582),
          styleId: 'fact.hist.uncollected',
          state: 'uncollected',
        ),
      ],
    );

    /// Erst ein Fix gut 300 m südlich, dann einer neben dem Fakt: ein Fakt
    /// springt nur beim Ankommen auf, nicht beim ersten Fix
    /// (`docs/rebuild/p29-ankunft.md`).
    Future<void> arriveAtFact(WidgetTester tester) async {
      await emitFix(tester, fixAt(latitude: 48.1351 - 0.003));
      await emitFix(tester, fixAt());
    }

    testWidgets('ein Fakt direkt neben dem Nutzer landet in der Sammlung', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(overlay: numericOverlay);
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);

      expect(container.read(collectedFactsProvider), const <FactId>[FactId(7)]);
    });

    // **Dass derselbe Fakt nicht zweimal in der Sammlung landet, steht nicht
    // hier**, und das ist eine Grenze dieses Aufbaus und keine Auslassung.
    // Der zweite Sammelvorgang braucht das Ende des ersten, und nach
    // `factCollectRevealDelay` ruft `_onOpenFact` die Route auf. Bis P18
    // endete das hier in „No GoRouter found in context"; seitdem kommt die
    // Route als `MapPage.onOpenFact` aus `lib/app/`, und `pumpPage` reicht
    // keinen herein. Die Zusicherung liegt weiter dort, wo sie ohne
    // Navigation prüfbar ist: `collected_facts_providers_test.dart` („ein zweiter
    // Sammelvorgang auf denselben Fakt") und
    // `fact_collect_overlay_test.dart` („eine zweite Ortung sammelt denselben
    // Fakt nicht erneut").

    testWidgets('eine Kennung, die keine Zahl ist, landet nirgends', (
      tester,
    ) async {
      // Die Kennungen setzt `factOverlayOf` aus `Fact.id`, eine unlesbare
      // wäre also ein Verdrahtungsfehler. Sie darf nicht mit einem `!` in
      // einen Absturz laufen, und sie darf auch nicht als Fakt Nummer
      // irgendetwas in der Sammlung landen.
      final ProviderContainer container = newContainer(
        overlay: overlayWithNearbyFact,
      );
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);

      expect(container.read(collectedFactsProvider), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('angemeldet geht das Sammeln mit der Ortung an den Server', (
      tester,
    ) async {
      // P08c. Gesammelt wird lokal **und** auf dem Server; die lokale Liste
      // ist der Zwischenspeicher, `collect_fact` die Wahrheit.
      final _RecordingCollection collection = _RecordingCollection();
      final ProviderContainer container = newContainer(
        overlay: numericOverlay,
        collection: collection,
      );
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);
      await tester.pump();

      final CollectAttempt sent = collection.attempts.single;
      expect(sent.factId, 7);
      expect(sent.latitude, 48.1351);
      expect(sent.longitude, 11.582);
      expect(sent.accuracyMeters, 8);
      expect(sent.measuredAtUtc, DateTime.utc(2026, 12, 15, 18));
    });

    testWidgets('die Münzpille zeigt den Stand des Servers', (tester) async {
      final ProviderContainer container = newContainer(
        serverProgress: const ProgressSnapshot(
          coinBalance: 150,
          xp: 85,
          score: 30,
        ),
      );
      await pumpPage(tester, container: container);
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(MapCoinPill),
          matching: find.text('150'),
        ),
        findsOneWidget,
      );
      // 85 XP ist Level 2 bei 50 Prozent, siehe `level_test.dart`.
      final MapLevelBadge badge = tester.widget(find.byType(MapLevelBadge));
      expect(badge.level, 2);
    });

    testWidgets('nach dem Sammeln steht der neue Stand in der Pille', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        overlay: numericOverlay,
        collection: _RecordingCollection(),
        serverProgress: ProgressSnapshot.zero,
      );
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);
      await tester.pump();

      // `_RecordingCollection` meldet nach der Buchung 50 Münzen.
      expect(
        find.descendant(
          of: find.byType(MapCoinPill),
          matching: find.text('50'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('als Gast geht nichts an den Server', (tester) async {
      final ProviderContainer container = newContainer(overlay: numericOverlay);
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);
      await tester.pump();

      // Lokal gesammelt ist trotzdem, Runde 2: Gäste sammeln auf dem Gerät.
      expect(container.read(collectedFactsProvider), isNotEmpty);
    });

    testWidgets('lehnt der Server ab, wird das ohne Fakt-Kennung gemeldet', (
      tester,
    ) async {
      final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
      final _RecordingCollection collection = _RecordingCollection()
        ..failure = const CollectOutOfRange(code: '22023');
      final ProviderContainer container = newContainer(
        overlay: numericOverlay,
        diagnostics: sink,
        collection: collection,
      );
      await pumpPage(tester, container: container);
      await mapComesAlive(tester, zoom: 16);

      await arriveAtFact(tester);
      await tester.pump();

      final DiagnosticEvent rejected = sink.events.singleWhere(
        (DiagnosticEvent e) => e.name == MapPage.collectRejectedEvent,
      );
      expect(
        rejected.attributes,
        <String, String>{'failure': 'CollectOutOfRange'},
        reason:
            'die Fakt-Kennung darf nicht mitgehen, sie wäre zusammen mit der '
            'öffentlichen Koordinate eine Standortspur (security.md §6)',
      );
    });
  });
}

const City _muenchen = City(
  id: CityId('m'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'en': 'Munich'},
  center: CityPoint(latitude: 48.1351, longitude: 11.582),
);

const City _rom = City(
  id: CityId('r'),
  slug: 'rom',
  name: 'Rom',
  center: CityPoint(latitude: 41.896, longitude: 12.4822),
);

/// Ein Karten-Host, der jede Absicht mitschreibt statt sie auszuführen.
///
/// Er muss ein Doppelgänger sein: der echte Host bekommt seine Kamera aus
/// `onMapCreated`, und das läuft ohne Plattformkanal nie
/// (`maplibre_map.dart:390-418`).
class FakeMapHost implements MapHost {
  @override
  Stream<MapPosition> get longPresses => const Stream<MapPosition>.empty();

  /// Ob die Kamera folgt (P26c); Tests stellen es um.
  bool following = true;

  @override
  bool get followsUser => following;

  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  /// Alles, was abgegeben wurde, in der Reihenfolge des Eingangs.
  final List<MapCameraIntent> intents = <MapCameraIntent>[];

  MapCameraView? _camera;

  @override
  MapCameraView? get camera => _camera;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  /// Niemand schiebt in diesem Test (P27e).
  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  /// `null`, bis ein Test [viewport] setzt: genau der Zustand vor dem ersten
  /// Layout der Kartenfläche.
  @override
  MapViewport? viewport;

  final StreamController<MapOverlayPointTap> _pointTaps =
      StreamController<MapOverlayPointTap>.broadcast();

  final StreamController<MapOverlayGroupTap> _groupTaps =
      StreamController<MapOverlayGroupTap>.broadcast();

  @override
  Stream<MapOverlayGroupTap> get groupTaps => _groupTaps.stream;

  @override
  Stream<MapOverlayPointTap> get pointTaps => _pointTaps.stream;

  /// Schiebt einen Gruppen-Tipp in den Strom, wie `MapOverlayHost` es täte.
  void emitGroupTap(MapOverlayGroupTap tap) => _groupTaps.add(tap);

  void emitPointTap(MapOverlayPointTap tap) => _pointTaps.add(tap);

  @override
  void submitIntent(MapCameraIntent intent) => intents.add(intent);

  /// Die Bilder, die angemeldet wurden, in der Reihenfolge des Eingangs.
  final List<MapOverlayImage> registeredImages = <MapOverlayImage>[];

  /// Die Überlagerungen, die gesetzt wurden, in der Reihenfolge des Eingangs.
  final List<MapOverlay> overlays = <MapOverlay>[];

  /// Die Kennungen, die entfernt wurden.
  final List<String> removedOverlays = <String>[];

  /// Bilder und Überlagerungen in **einer** Liste, in der Reihenfolge des
  /// Eingangs.
  ///
  /// Zwei getrennte Listen sagen nichts über die Reihenfolge, und genau die
  /// ist die Zusage von `MapHost.registerOverlayImages`.
  final List<String> arrivals = <String>[];

  @override
  void registerOverlayImages(List<MapOverlayImage> images) {
    registeredImages.addAll(images);
    arrivals.add('images');
  }

  @override
  void setOverlay(MapOverlay overlay) {
    overlays.add(overlay);
    arrivals.add('overlay:${overlay.id}');
  }

  @override
  void removeOverlay(String overlayId) => removedOverlays.add(overlayId);

  /// Die gesetzten Linien, in der Reihenfolge des Eingangs (P27d).
  final List<MapRouteLine> routeLines = <MapRouteLine>[];

  /// Die entfernten Linien, in der Reihenfolge des Eingangs (P27d).
  final List<String> removedRouteLines = <String>[];

  @override
  void setRouteLine(MapRouteLine line) => routeLines.add(line);

  @override
  void removeRouteLine(String lineId) => removedRouteLines.add(lineId);

  /// Die Anfragen an die Projektion, in der Reihenfolge des Eingangs.
  final List<List<MapPosition>> projected = <List<MapPosition>>[];

  /// Wie viele Anfragen gerade gleichzeitig unterwegs sind.
  ///
  /// Es gibt diesen Zähler, weil „nie zwei gleichzeitig" sonst nicht prüfbar
  /// wäre: eine bloße Anzahl der Aufrufe sagt nichts darüber, ob sie sich
  /// überlappt haben.
  int inFlight = 0;

  /// Der höchste je gleichzeitig erreichte Stand von [inFlight].
  int peakInFlight = 0;

  /// Wenn gesetzt, antwortet die Projektion erst, wenn der Test es sagt.
  Completer<List<MapScreenPoint?>>? pendingProjection;

  /// Was die Projektion liefert, wenn sie sofort antwortet.
  List<MapScreenPoint?>? projectionAnswer;

  /// Ist diese Liste gesetzt (nicht `null`), reiht jeder Aufruf von
  /// [projectToScreen] einen eigenen Riegel hier ein, statt sofort oder über
  /// [pendingProjection] zu antworten.
  ///
  /// **Der Unterschied zu [pendingProjection]:** der eine Riegel dort passt
  /// nur für eine einzelne unterwegs befindliche Anfrage; zwei Anfragen, die
  /// sich zeitlich überlappen, teilten sich denselben Riegel und ließen sich
  /// nicht mehr unabhängig beantworten. Diese Liste gibt jedem Aufruf, in der
  /// Reihenfolge seines Eingangs, seinen eigenen Riegel, damit ein Test die
  /// Reihenfolge der **Antworten** unabhängig von der Reihenfolge der
  /// **Aufrufe** bestimmen kann, siehe [answerProjectionAt]. Das ist der Kern
  /// von Fund 1: die Antwort auf den ersten Tipp soll nach der Antwort auf
  /// den zweiten zurückkommen.
  List<Completer<List<MapScreenPoint?>>>? projectionGates;

  @override
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions) {
    projected.add(positions);
    inFlight++;
    peakInFlight = inFlight > peakInFlight ? inFlight : peakInFlight;
    final List<Completer<List<MapScreenPoint?>>>? gates = projectionGates;
    final Future<List<MapScreenPoint?>> answer;
    if (gates != null) {
      final Completer<List<MapScreenPoint?>> gate =
          Completer<List<MapScreenPoint?>>();
      gates.add(gate);
      answer = gate.future;
    } else {
      final Completer<List<MapScreenPoint?>>? gate = pendingProjection;
      answer = gate != null
          ? gate.future
          : Future<List<MapScreenPoint?>>.value(
              projectionAnswer ??
                  List<MapScreenPoint?>.filled(positions.length, null),
            );
    }
    return answer.whenComplete(() => inFlight--);
  }

  /// Lässt eine angehaltene Projektion antworten.
  void answerProjection(List<MapScreenPoint?> answer) {
    final Completer<List<MapScreenPoint?>>? gate = pendingProjection;
    pendingProjection = null;
    gate?.complete(answer);
  }

  /// Lässt den Aufruf mit dem Index [index] aus [projectionGates] antworten,
  /// in der Reihenfolge des Eingangs bei [projectToScreen] gezählt, nicht in
  /// der Reihenfolge der Antworten. Index 0 ist also immer der **erste**
  /// Aufruf, ganz gleich, ob er zuerst oder zuletzt antwortet.
  void answerProjectionAt(int index, List<MapScreenPoint?> answer) {
    projectionGates![index].complete(answer);
  }

  /// Die Karte steht: dasselbe Signal, das `MapCameraHost.bindSurface` sendet.
  void bind(MapCameraView view) {
    _camera = view;
    _cameras.add(view);
  }

  /// Schließt den Kamerastrom und den Gruppen-Tipp-Strom.
  Future<void> close() => Future.wait<void>([
    _cameras.close(),
    _groupTaps.close(),
    _pointTaps.close(),
  ]);
}

/// Ein Orientierungsdienst, dessen Kopfwerte der Test selbst setzt.
///
/// Dasselbe Muster wie [StreamingFakeLocationService], nur für [DeviceHeading].
class FakeOrientationService implements OrientationService {
  /// `broadcast`, aus demselben Grund wie bei [StreamingFakeLocationService].
  final StreamController<DeviceHeading> _controller =
      StreamController<DeviceHeading>.broadcast();

  @override
  Stream<DeviceHeading> headingUpdates() => _controller.stream;

  /// Schiebt einen Kopfwert in den Strom.
  void emit(DeviceHeading heading) => _controller.add(heading);

  /// Schließt den Strom.
  Future<void> close() => _controller.close();
}

/// Nimmt Sammelversuche auf und antwortet wie `collect_fact`.
class _RecordingCollection implements CollectionRepository {
  final List<CollectAttempt> attempts = <CollectAttempt>[];
  CollectFailure? failure;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    attempts.add(attempt);
    final CollectFailure? problem = failure;
    if (problem != null) {
      throw problem;
    }
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: DateTime.utc(2026, 12, 15, 18),
      rewarded: true,
      alreadyClaimed: false,
      creditedCoins: 50,
      creditedXp: 10,
      creditedScore: 10,
      coinBalance: 50,
      xp: 10,
      score: 10,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

/// Antwortet immer mit demselben Stand.
class _FixedProgress implements ProgressRepository {
  const _FixedProgress(this.snapshot);

  final ProgressSnapshot snapshot;

  @override
  Future<ProgressSnapshot> read(String userId) async => snapshot;
}
