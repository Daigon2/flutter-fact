import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/app/creator/creator_on_main_map.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_on_map.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/fact_auto_collect.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_burst.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_spin.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/fact_way_target_pin.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_card.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/map_sparkle_burst.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_picture.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/active_hunt_fixtures.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_location.dart';
import '../../../support/fake_walking_routes.dart';
import '../../../support/symbols.dart';

/// Das Sammel-Erlebnis: der Ablauf von einem Tipp bis zum Fakt-Blatt.
///
/// **Keine echte Zeit und kein Karten-SDK.** Der Karten-Host ist ein
/// Doppelgänger, weil im Widget-Test nie ein `MapLibreMapController` entsteht;
/// die 1400 Millisekunden werden mit `tester.pump(Duration(...))` vorgespult,
/// wie `.claude/rules/tests.md` es verlangt.
void main() {
  const MapPosition user = MapPosition(latitude: 48.1351, longitude: 11.582);

  /// Ein Punkt in [meters] Metern nördlich des Nutzers. Dieselbe Umrechnung
  /// wie in `fact_proximity_test.dart`.
  MapPosition northOf(double meters) => MapPosition(
    latitude: user.latitude + meters * 180 / (math.pi * 6371000),
    longitude: user.longitude,
  );

  late _FakeCollectMapHost host;
  late StreamingFakeLocationService location;
  late List<String> collected;
  late List<String> opened;

  /// Ob der Karten-Zweig der sichtbare Reiter ist, über `TickerMode` wie in
  /// der `StatefulShellRoute` (P29).
  late ValueNotifier<bool> mapVisible;

  setUp(() {
    host = _FakeCollectMapHost();
    location = StreamingFakeLocationService();
    collected = <String>[];
    opened = <String>[];
    mapVisible = ValueNotifier<bool>(true);
  });

  tearDown(() async {
    await host.close();
    await location.close();
  });

  MapOverlayPoint pointAt(String id, double meters) => MapOverlayPoint(
    id: id,
    position: northOf(meters),
    styleId: factBalloonStyleId('hist', factNotCollectedState),
    state: factNotCollectedState,
  );

  Fact factWith(int id, String title) => Fact(
    id: FactId(id),
    categoryId: 'hist',
    content: FactText(title: title, category: 'Geschichte'),
    coordinates: FactCoordinates(
      latitude: user.latitude,
      longitude: user.longitude,
    ),
  );

  ProviderContainer newContainer({
    required List<MapOverlayPoint> points,
    FactProximity proximity = FactProximity.empty,
    List<Fact> facts = const <Fact>[],
    AppLanguage language = AppLanguage.de,
    List<FactId> collectedFacts = const <FactId>[],
    ActiveHunt? activeHunt,
    ActiveHunt? storedHunt,
    Completer<MapOverlay>? overlayGate,
    MapDailyInvite? dailyInvite,
    LocationPhase? locationPhase,
    bool tourUnderway = false,
    bool sparkle = false,
    FakeWalkingRoutes? walkingRoutes,
    DateTime Function() wayClock = DateTime.now,
    String? account = 'konto',
    bool Function()? online,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        progressionAccountProvider.overrideWithValue(account),
        progressRepositoryProvider.overrideWithValue(const _NoProgress()),
        serverProbeProvider.overrideWithValue(
          () async => online?.call() ?? true,
        ),
        wayRouteClockProvider.overrideWithValue(wayClock),
        walkingRoutesProvider.overrideWithValue(walkingRoutes),
        if (activeHunt != null) ...[
          activeHuntProvider.overrideWithValue(activeHunt),
          huntRunningProvider.overrideWithValue(true),
        ],
        activeHuntStoreProvider.overrideWithValue(
          InMemoryActiveHuntStore(hunt: storedHunt),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collectedFacts),
        ),
        mapHostProvider.overrideWithValue(host),
        locationServiceProvider.overrideWithValue(location),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        appLanguageProvider.overrideWith(
          () => _FixedLanguageNotifier(language),
        ),
        // **Die Überlagerung und nicht das Repository.** Der Standard
        // `unavailableFactRepository` wirft, und Riverpod wiederholt das
        // zehnmal; der erste Timer überlebt den Widget-Baum. Dieselbe
        // Begründung wie in `map_page_test.dart`.
        factOverlayProvider.overrideWith(
          (ref) =>
              overlayGate?.future ??
              Future<MapOverlay>.value(
                MapOverlay(id: factOverlayId, points: points),
              ),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
        // Die Näherungsrechnung hat ihren eigenen Test, siehe
        // `fact_proximity_test.dart`. Hier wird nur gebraucht, wer als
        // lebender Ballon gezeichnet wird.
        factProximityProvider.overrideWithValue(proximity),
        mapDailyInviteProvider.overrideWithValue(dailyInvite),
        if (locationPhase != null)
          locationAccessProvider.overrideWithBuild((_, _) => locationPhase),
        if (tourUnderway) tourUnderwayProvider.overrideWithValue(true),
        mapCollectSparkleProvider.overrideWithValue(sparkle),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> pumpOverlay(
    WidgetTester tester, {
    required ProviderContainer container,
    int coinAmount = 10,
    double Function()? nextDouble,
    VoidCallback? onOpenDaily,
    VoidCallback? onHideDailyToday,
    Widget? ownStories,
    Widget? storyPrompt,
    Widget? nudge,
    Widget? userMarker,
    double textScale = 1,
  }) async {
    // In der App ist der untere Rand die Tab-Leiste.
    tester.view.padding = FakeViewPadding(
      bottom: 82 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ValueListenableBuilder<bool>(
                valueListenable: mapVisible,
                builder: (BuildContext context, bool visible, Widget? child) =>
                    TickerMode(enabled: visible, child: child!),
                child: FactCollectOverlay(
                  coinAmount: coinAmount,
                  onCollected: (String id, _) {
                    collected.add(id);
                    // Wie `MapPage._onFactCollected`: der Fakt geht sofort in
                    // die Sammlung. Daran hängt, welcher Fakt unten als
                    // nächster steht; ohne diese Zeile zeigte die Karte
                    // nach dem Sammeln weiter „Einsammeln“ für denselben.
                    final int? numeric = int.tryParse(id);
                    if (numeric != null) {
                      unawaited(
                        container
                            .read(collectedFactsProvider.notifier)
                            .collect(FactId(numeric)),
                      );
                    }
                  },
                  onOpenFact: opened.add,
                  nextDouble: nextDouble ?? () => 0.5,
                  onOpenDaily: onOpenDaily,
                  onHideDailyToday: onHideDailyToday,
                  ownStories: ownStories,
                  storyPrompt: storyPrompt,
                  nudge: nudge,
                  userMarker: userMarker,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // Zweimal: die erste Ausgabe von `factOverlayProvider` ist `AsyncLoading`.
    await tester.pump();
    await tester.pump();
  }

  /// Eine angenommene Ortung am Standort des Nutzers, oder [metersNorth]
  /// Meter nördlich davon.
  Future<void> locateUser(
    WidgetTester tester, {
    double accuracy = 10,
    double metersNorth = 0,
    double? speed,
  }) async {
    final MapPosition at = northOf(metersNorth);
    location.emit(
      DevicePosition(
        latitude: at.latitude,
        longitude: at.longitude,
        // Unter der 35-Meter-Schranke von `UserLocationNotifier`, sonst wird
        // die Ortung verworfen und der Test messe etwas anderes.
        accuracyInMeters: accuracy,
        measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        speedInMetersPerSecond: speed,
      ),
    );
    await tester.pump();
  }

  /// Der erste Fix, weit weg von jedem Fakt der Tests: er schaltet den Scan
  /// scharf, ohne etwas vorzumerken (P29, „nicht beim App-Start“). Wer
  /// danach an einen Fakt herangeht, kommt an.
  Future<void> startFarAway(WidgetTester tester) =>
      locateUser(tester, metersNorth: -300);

  /// Die Karte meldet sich, wie `bindSurface` es tut.
  Future<void> mapComesAlive(WidgetTester tester, {double zoom = 16}) async {
    host.bind(MapCameraView(center: user, zoom: zoom, bearing: 0, pitch: 58));
    await tester.pump();
    await tester.pump();
  }

  /// Tippt einen nativen Punkt an und lässt den Strom durchlaufen.
  ///
  /// **Zweimal gepumpt, und das ist gemessen.** Ein Broadcast-Strom liefert
  /// sein Ereignis in einem Mikrotask; `tester.pump()` leert die Mikrotasks
  /// **vor** dem Bild, das Ereignis kommt aber erst danach an. Das `setState`
  /// des Empfängers braucht deshalb ein zweites Bild. Mit nur einem `pump`
  /// war jeder Test dieser Datei grün-durchgefallen: nichts kam an, und der
  /// erste Verdacht fiel auf die Verdrahtung statt auf den Takt.
  Future<void> tap(
    WidgetTester tester,
    MapOverlayPointTap tap_, {
    Duration? then,
  }) async {
    host.tapPoint(tap_);
    await tester.pump();
    await tester.pump();
    if (then != null) {
      await tester.pump(then);
    }
  }

  MapOverlayPointTap tapOn(String id, double meters) => MapOverlayPointTap(
    overlayId: factOverlayId,
    pointId: id,
    // Absichtlich **nicht** die Position des Punktes: das SDK liefert die
    // Fingerstelle. Der Empfänger muss die Koordinate über die Kennung
    // nachschlagen, siehe `_onPointTap`.
    position: northOf(meters + 500),
  );

  group('Die Regel am Punkt-Tipp', () {
    testWidgets('innerhalb von 50 m wird gesammelt', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 40));

      expect(collected, <String>['7']);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('bei 100 m leuchtet der Ballon, der Tipp zeigt die Vorschau', (
      tester,
    ) async {
      // E2: dieser Tipp sammelt nicht. Gesammelt wird erst in der Sammelzone
      // des Servers, 50 m.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 100)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 100));

      expect(collected, isEmpty);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    testWidgets('„Hier weiß ich was“ steht über den Ballons und unter der '
        'Karte unten (P107)', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 100)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      const Key prompt = Key('prompt');
      await pumpOverlay(
        tester,
        container: container,
        storyPrompt: const SizedBox(key: prompt),
      );
      await locateUser(tester);
      await tap(tester, tapOn('7', 100));
      final List<Widget> drawn = tester.allWidgets.toList();
      int at(Finder finder) => drawn.indexOf(tester.widget(finder));
      final List<int> order = <int>[
        at(find.byType(FactBalloonOverlay)),
        at(find.byKey(prompt)),
        at(find.byType(FactTeaserCard)),
      ];
      expect(order, <int>[...order]..sort());
    });

    group('ein Hinweis unten (P131e)', () {
      const Widget nudge = SizedBox(key: Key('nudge'), height: 80);
      final Finder nudgeFinder = find.byKey(const Key('nudge'));

      Future<void> pumpAt(
        WidgetTester tester,
        double meters, {
        ActiveHunt? activeHunt,
      }) async {
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', meters)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
          activeHunt: activeHunt,
        );
        await pumpOverlay(tester, container: container, nudge: nudge);
        await locateUser(tester);
        await tester.pump();
      }

      testWidgets('steht statt des nächsten Fakts, nicht darüber', (
        tester,
      ) async {
        await pumpAt(tester, 100);
        expect(nudgeFinder, findsOneWidget);
        expect(find.byType(FactTeaserCard), findsNothing);
      });

      testWidgets('weicht einem angetippten Fakt', (tester) async {
        await pumpAt(tester, 100);
        await tap(tester, tapOn('7', 100));
        expect(nudgeFinder, findsNothing);
        expect(find.byType(FactTeaserCard), findsOneWidget);
      });

      testWidgets('weicht einem Fakt, den man sammeln kann', (tester) async {
        await pumpAt(tester, 40);
        expect(nudgeFinder, findsNothing);
        expect(find.byType(FactTeaserCard), findsOneWidget);
      });
    });

    group('„Hier weiß ich was“ geht zu (P107),', () {
      MapScreenPoint screenAt(double x, double y) => MapScreenPoint(
        xInScreenPixels: x,
        yInScreenPixels: y,
        isInFrontOfCamera: true,
      );

      Widget prompt() => Theme(
        data: FactTheme.light(),
        child: StoryPromptOnMainMap(onOpen: (_) {}),
      );

      /// Weit weg von allem anderen, oben links im Bild.
      Future<void> askAt(WidgetTester tester, MapPosition at) async {
        host
          ..projectionAnswer = <MapScreenPoint?>[screenAt(300, 1200)]
          ..pressLong(at);
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(find.byKey(CreatorMapPrompt.openKey), findsOneWidget);
      }

      testWidgets('wenn man einen lebenden Ballon antippt', (tester) async {
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[],
          facts: <Fact>[factWith(7, 'Alter Peter')],
          proximity: FactProximity(
            points: <FactProximityPoint>[
              FactProximityPoint(
                id: '7',
                position: northOf(100),
                style: factCategoryStylesByKey['hist']!,
                distanceInMeters: 100,
              ),
            ],
          ),
        );
        await pumpOverlay(tester, container: container, storyPrompt: prompt());
        await locateUser(tester);
        host.projectionAnswer = <MapScreenPoint?>[screenAt(1500, 900)];
        await mapComesAlive(tester);
        await askAt(tester, northOf(300));
        await tester.tap(find.byKey(const ValueKey<String>('7')));
        await tester.pump();
        expect(collected, isEmpty);
        expect(find.byType(FactTeaserCard), findsOneWidget);
        expect(find.byKey(CreatorMapPrompt.openKey), findsNothing);
      });

      testWidgets('wenn man an einem Fakt ankommt', (tester) async {
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 100)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
        );
        await pumpOverlay(tester, container: container, storyPrompt: prompt());
        await startFarAway(tester);
        await mapComesAlive(tester);
        await askAt(tester, northOf(300));
        // Laufen allein nimmt ihn nicht weg.
        await locateUser(tester, metersNorth: -200);
        expect(find.byKey(CreatorMapPrompt.openKey), findsOneWidget);
        await locateUser(tester, metersNorth: 90);
        expect(collected, <String>['7']);
        expect(find.byKey(CreatorMapPrompt.openKey), findsNothing);
        await tester.pump(factCollectRevealDelay);
      });
    });

    testWidgets('eine Ortung, die schon vorlag, wird beim Entstehen gelesen', (
      tester,
    ) async {
      // Der Fall nach einem Tabwechsel: `userLocationProvider` trägt längst
      // eine Ortung, und dieses Widget entsteht neu. Ohne `fireImmediately`
      // am `listenManual` bliebe `_fix` leer, die Regel entschiede „ohne
      // Ortung", und es gäbe **nie** ein Sammeln.
      //
      // **Die Reihenfolge ist der ganze Test.** Alle anderen Tests dieser
      // Datei ordnen erst das Widget und dann die Ortung an, und in dieser
      // Richtung feuert der Hörer ohnehin. Deshalb überlebte eine Mutation,
      // die `fireImmediately` entfernt, ohne diesen Test die **ganze Datei**,
      // obwohl der Kommentar am Hörer den Fall benennt. Muster
      // 25 aus dem Blindheitskatalog, nur andersherum: nicht die Zusicherung
      // war zu schwach, sondern der Aufbau prüfte den Fall nie.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );

      // Jemand muss lesen, sonst klinkt sich `UserLocationNotifier` gar
      // nicht am Ortungsdienst ein und die Meldung fällt ins Leere.
      container.read<UserLocationState>(userLocationProvider);
      location.emit(
        DevicePosition(
          latitude: user.latitude,
          longitude: user.longitude,
          accuracyInMeters: 10,
          measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        ),
      );
      // Ein leeres Bild, damit der Halter die Meldung verarbeitet, **bevor**
      // das Widget entsteht.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await pumpOverlay(tester, container: container);
      await tap(tester, tapOn('7', 40));

      expect(collected, <String>['7']);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('außerhalb des Radius wird nicht gesammelt, sondern die '
        'Vorschau gezeigt', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 900)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 900));

      expect(collected, isEmpty);
      // **Beides geprüft: die Anwesenheit der Vorschau und die Abwesenheit
      // des Blattes.** Ein Test, der nur die Abwesenheit prüft, unterscheidet
      // „nichts" nicht von „etwas anderes"; daran ist in diesem Projekt schon
      // ein Test blind gewesen (Muster 25).
      expect(find.byType(FactTeaserCard), findsOneWidget);
      // P27a: der Titel bleibt bis vor Ort geheim.
      expect(find.text('Alter Peter'), findsNothing);
      expect(opened, isEmpty);
      expect(find.byType(FactCollectBurst), findsNothing);
    });

    testWidgets('ohne Ortung wird nicht gesammelt, sondern die Vorschau '
        'gezeigt', (tester) async {
      // **Die Anti-Sofa-Regel, und sie braucht ihren eigenen Test.** Der Fakt
      // liegt hier genau **auf** dem Nutzer; nur die fehlende Ortung
      // verhindert das Sammeln. Ein Aufbau mit einem fernen Fakt wäre aus dem
      // falschen Grund grün.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 0)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      // **Kein `locateUser`**: das ist der Punkt dieses Tests.

      await tap(tester, tapOn('7', 0));

      expect(collected, isEmpty);
      expect(opened, isEmpty);
      expect(find.byType(FactCollectBurst), findsNothing);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    testWidgets('ein Tipp auf eine fremde Überlagerung geht diesen '
        'Bildschirm nichts an', (tester) async {
      // **50 Meter und nicht 10.** Der Punkt muss innerhalb des Sammelradius
      // liegen, damit ein Tipp überhaupt sammeln könnte, und **außerhalb** von
      // `factAutoCollectRadiusInMeters`, sonst sammelt ihn die Ortung von
      // selbst ein und dieser Test prüfte den Tipp-Weg nicht mehr.
      //
      // **Schon gesammelt.** Sonst stünde der Fakt als nächster im
      // Sammelradius ohnehin unten, und die Abwesenheit der Karte hieße
      // nichts. Ein angenommener Tipp öffnete seit P101 die Akte oder zeigte
      // die Karte; `opened` und die Abwesenheit der Karte sind die Aussage.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 50)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        collectedFacts: const <FactId>[FactId(7)],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(
        tester,
        MapOverlayPointTap(
          overlayId: 'events.today',
          pointId: '7',
          position: user,
        ),
      );
      await tester.pump();

      expect(collected, isEmpty);
      expect(opened, isEmpty);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('eine Kennung, die die Überlagerung nicht kennt, tut nichts', (
      tester,
    ) async {
      // 50 statt 10 Meter und schon gesammelt, aus den Gründen im Test
      // darüber.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 50)],
        collectedFacts: const <FactId>[FactId(7)],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('999', 50));

      expect(collected, isEmpty);
      expect(opened, isEmpty);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('die Entfernung kommt aus der Koordinate des Punktes und '
        'nicht aus der Fingerstelle', (tester) async {
      // **Der Tipp liegt 900 Meter weiter nördlich als der Punkt.** Rechnete
      // der Empfänger mit `tap.position`, wäre dieser Fakt außer Reichweite
      // und es gäbe nur die Vorschau. Der Punkt selbst liegt bei 50 Metern.
      //
      // **Und 50 und nicht 10.** Bei 10 Metern hätte die Ortung den Fakt
      // ohnehin von selbst eingesammelt, und dann wäre die Zusicherung unten
      // auch bei einem Empfänger erfüllt, der mit der Fingerstelle rechnet.
      // Ein grüner Test, der seine eigene Aussage nicht mehr prüft, ist die
      // teuerste Sorte; er steht als Muster 26 im Blindheitskatalog.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 50)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(
        tester,
        MapOverlayPointTap(
          overlayId: factOverlayId,
          pointId: '7',
          position: northOf(950),
        ),
      );
      await tester.pump();

      expect(collected, <String>['7']);
    });
  });

  group('Sammeln ohne Netz (P117, E-336)', () {
    const String hint =
        'Ohne Netz kommt der Fund ins Reisebuch, Coins gibt es dafür nicht.';

    Future<bool Function(bool)> stand(
      WidgetTester tester, {
      required bool online,
      String? account = 'a',
      AppLanguage language = AppLanguage.de,
      double meters = 20,
    }) async {
      bool now = online;
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 0,
          yInScreenPixels: 0,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', meters)],
        proximity: FactProximity(
          points: <FactProximityPoint>[
            FactProximityPoint(
              id: '7',
              position: northOf(meters),
              style: factCategoryStylesByKey['hist']!,
              distanceInMeters: meters,
            ),
          ],
        ),
        account: account,
        language: language,
        online: () => now,
      );
      await pumpOverlay(tester, container: container, coinAmount: 50);
      await locateUser(tester);
      await tester.pump();
      await tester.pump();
      return (bool next) => now = next;
    }

    testWidgets('die Karte sagt es und verspricht keine Coins', (tester) async {
      await stand(tester, online: false);
      expect(find.text(hint), findsOneWidget);
      expect(find.text('50'), findsNothing);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 400));
      expect(collected, <String>['7']);
      expect(find.byType(FactCollectBurst), findsNothing);
      await tester.pump(factCollectRevealDelay);
    });

    testWidgets('kommt das Netz zurück, stehen die Coins wieder da', (
      tester,
    ) async {
      final bool Function(bool) set = await stand(tester, online: false);
      set(true);
      await tester.pump(serverProbeInterval);
      await tester.pump();
      expect(find.text(hint), findsNothing);
      expect(find.text('50'), findsOneWidget);
    });

    testWidgets('ein Gast bekommt auch mit Netz keine versprochen (E-721)', (
      tester,
    ) async {
      await stand(tester, online: true, account: null);
      expect(find.text(hint), findsNothing);
      expect(find.byType(AppCoin), findsNothing);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 400));
      expect(collected, <String>['7']);
      expect(find.byType(FactCollectBurst), findsNothing);
      await tester.pump(factCollectRevealDelay);
    });

    testWidgets('mit Netz bleibt alles beim Alten', (tester) async {
      await stand(tester, online: true);
      expect(find.text(hint), findsNothing);
      expect(find.text('50'), findsOneWidget);
    });

    testWidgets('ein Gast bekommt den Satz nicht: Coins gibt es für ihn auch '
        'mit Netz nicht', (tester) async {
      await stand(tester, online: false, account: null);
      expect(find.text(hint), findsNothing);
    });

    testWidgets('auf Englisch', (tester) async {
      await stand(tester, online: false, language: AppLanguage.en);
      expect(
        find.text(
          'Without a connection, this goes into your travel book but doesn’t '
          'earn any coins.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Die Karte zum Ballon (P27b, NextFactBadge)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);

    testWidgets('fern: Kategorie, Münzen, Anreißer und die Entfernung in der '
        'Handlung', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 320)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container, coinAmount: 50);
      await locateUser(tester);

      await tap(tester, tapOn('7', 320));

      expect(find.text(de.text('cat.hist').toUpperCase()), findsOneWidget);
      expect(find.byType(AppCoin), findsOneWidget);
      // Die Zahl kommt vom Aufrufer, `MapPage.collectCoinAmount`.
      expect(find.text('50'), findsOneWidget);
      // P27a: der Titel bleibt geheim, bis man vor Ort ist. Die PWA zeigt
      // den Hook des Fakts, und weil keiner einen hat, den festen Satz
      // `map.teaser.fallback` (`screen-map.jsx:5947-5952`, J8).
      expect(find.text('Alter Peter'), findsNothing);
      expect(find.text(de.text('map.teaser.fallback')), findsOneWidget);
      expect(
        find.text('320 m · ${de.text('tour.cta.showWay').toUpperCase()}'),
        findsOneWidget,
      );
      // Die alte Entfernungszeile und der alte Hinweis sind weg.
      expect(find.textContaining(de.text('map.away')), findsNothing);
      expect(find.text(de.text('map.walkToCollect')), findsNothing);
    });

    testWidgets('eine unbekannte Kategorie heißt wie auf dem Server und ist '
        'grau', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[
          MapOverlayPoint(
            id: '7',
            position: northOf(320),
            styleId: factBalloonStyleId('unknown', factNotCollectedState),
            state: factNotCollectedState,
          ),
        ],
        facts: <Fact>[
          factWith(7, 'Alter Peter').copyWith(
            categoryId: 'raumfahrt',
            content: const FactText(title: 'x', category: 'Raumfahrt'),
          ),
        ],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 320));

      expect(find.text('RAUMFAHRT'), findsOneWidget);
      // Der Wegweiser, einmal im Kopf und einmal neben dem Namen.
      expect(findSymbol(AppSymbols.signpost), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('ohne Ortung: „Weg zeigen“ ohne Zahl', (tester) async {
      // `d != null ? formatDist(d) + ' · ' + verb : verb` (`:4982`). Die
      // eigene Zeile „Standort unbekannt“ der alten Vorschau gibt es nicht
      // mehr.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 0)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);

      await tap(tester, tapOn('7', 0));

      expect(
        find.text(de.text('tour.cta.showWay').toUpperCase()),
        findsOneWidget,
      );
      expect(find.text(de.text('map.teaser.fallback')), findsOneWidget);
      expect(find.textContaining('0 m'), findsNothing);
    });

    testWidgets('auf Englisch steht alles auf Englisch', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 320)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        language: AppLanguage.en,
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 320));

      final AppStrings en = AppStrings.of(AppLanguage.en);
      expect(
        find.textContaining(en.text('cat.hist').toUpperCase()),
        findsOneWidget,
      );
      expect(find.text(en.text('map.teaser.fallback')), findsOneWidget);
      expect(
        find.text('320 m · ${en.text('tour.cta.showWay').toUpperCase()}'),
        findsOneWidget,
      );
      expect(find.text(de.text('map.teaser.fallback')), findsNothing);
    });

    group('mit Hook (P28)', () {
      const String deHook = 'Hier stand einst das höchste Bierzelt.';
      const String enHook = 'The tallest beer tent once stood here.';

      Fact hooked({String? hook = deHook, String? englishHook = enHook}) =>
          factWith(7, 'Alter Peter').copyWith(
            content: FactText(
              title: 'Alter Peter',
              category: 'Historisch',
              hook: hook,
            ),
            translations: <String, FactText>{
              'en': FactText(title: 'Old Peter', hook: englishHook),
            },
          );

      Future<void> tapFar(
        WidgetTester tester, {
        required Fact fact,
        AppLanguage language = AppLanguage.de,
      }) async {
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 320)],
          facts: <Fact>[fact],
          language: language,
        );
        await pumpOverlay(tester, container: container);
        await locateUser(tester);
        await tap(tester, tapOn('7', 320));
      }

      testWidgets('fern steht der Hook statt des festen Satzes', (
        tester,
      ) async {
        // `(hook && hook.trim()) || … map.teaser.fallback`
        // (`screen-map.jsx:5947-5952`).
        await tapFar(tester, fact: hooked());

        expect(find.text(deHook), findsOneWidget);
        expect(find.text(de.text('map.teaser.fallback')), findsNothing);
        // Der Titel bleibt weiter geheim.
        expect(find.text('Alter Peter'), findsNothing);
      });

      testWidgets('auf Englisch der englische Hook', (tester) async {
        await tapFar(tester, fact: hooked(), language: AppLanguage.en);

        expect(find.text(enHook), findsOneWidget);
        expect(find.text(deHook), findsNothing);
      });

      testWidgets('ohne englischen Hook der feste englische Satz, kein '
          'deutscher Hook', (tester) async {
        // Bewusst anders als `factField` (`storage.jsx:326-329`), das auf
        // den deutschen Hook zurückfiele: wer Englisch eingestellt hat, sieht
        // Englisch (`CLAUDE.md`), und `map.teaser.fallback` gibt es in
        // beiden Sprachen.
        await tapFar(
          tester,
          fact: hooked(englishHook: null),
          language: AppLanguage.en,
        );

        final AppStrings en = AppStrings.of(AppLanguage.en);
        expect(find.text(en.text('map.teaser.fallback')), findsOneWidget);
        expect(find.text(deHook), findsNothing);
      });

      testWidgets('ein Hook nur aus Leerraum gilt als keiner', (tester) async {
        await tapFar(tester, fact: hooked(hook: '   ', englishHook: null));

        expect(find.text(de.text('map.teaser.fallback')), findsOneWidget);
      });

      testWidgets('ohne Fakt in der Liste bleibt der feste Satz', (
        tester,
      ) async {
        // Überlagerung und Faktenliste sind zwei Provider; fehlt der Fakt,
        // ist der feste Satz die ehrliche Zeile.
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 320)],
        );
        await pumpOverlay(tester, container: container);
        await locateUser(tester);
        await tap(tester, tapOn('7', 320));

        expect(find.text(de.text('map.teaser.fallback')), findsOneWidget);
      });

      testWidgets('nah zeigt die Zeile der Lage, nicht den Hook', (
        tester,
      ) async {
        // `near ? t('map.teaser.here') : hook || fallback`: im Sammelradius
        // sagt die Karte, was zu tun ist, nicht worum es geht.
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 20)],
          facts: <Fact>[hooked()],
        );
        await pumpOverlay(tester, container: container);
        await locateUser(tester, accuracy: 32);
        await tap(tester, tapOn('7', 20));

        expect(
          find.text(de.text('map.teaser.gpsTooInaccurate')),
          findsOneWidget,
        );
        expect(find.text(deHook), findsNothing);
      });
    });

    testWidgets('nah dran, aber GPS zu ungenau: der Grund und „Einsammeln“', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      // 32 m: noch unter der 35-m-Schranke der Ortung, aber über den 30 m,
      // die `collect_fact` annimmt.
      await locateUser(tester, accuracy: 32);

      await tap(tester, tapOn('7', 20));

      expect(collected, isEmpty);
      expect(find.text(de.text('map.teaser.gpsTooInaccurate')), findsOneWidget);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);
    });

    testWidgets('nah dran, aber zu schnell: `map.tooFast`, Tipp sammelt nicht '
        '(P36)', (tester) async {
      // `triggerCollect`, `sm:4882-4886`: über 2 m/s kein Sammeln per Tipp.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester, speed: 6);

      await tap(tester, tapOn('7', 20));

      expect(collected, isEmpty);
      expect(find.text(de.text('map.tooFast')), findsOneWidget);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);

      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump(const Duration(seconds: 2));
      expect(collected, isEmpty);
      expect(host.submitted, isEmpty);

      // Wieder im Schritttempo: derselbe Knopf sammelt.
      await locateUser(tester, speed: 1);
      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump(const Duration(seconds: 2));
      expect(collected, isNotEmpty);
    });

    testWidgets('„Einsammeln“ bei weiter ungenauem GPS sammelt nicht und '
        'lässt die Karte stehen', (tester) async {
      // `collect_fact` lehnte diese Messung ab. Ein Münzflug ohne Gutschrift
      // wäre ein Versprechen, das der Server bricht (E2).
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester, accuracy: 32);
      await tap(tester, tapOn('7', 20));

      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump(const Duration(seconds: 2));

      expect(collected, isEmpty);
      expect(opened, isEmpty);
      expect(host.submitted, isEmpty);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    testWidgets('„Einsammeln“ sammelt, sobald die Ortung genau genug ist', (
      tester,
    ) async {
      // Die Regel wird beim Tipp mit der jetzigen Ortung neu gefragt. 20 m
      // liegen außerhalb der 18 m des automatischen Sammelns, sonst sammelte
      // schon die genauere Ortung selbst und dieser Test prüfte die Handlung
      // nicht.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester, accuracy: 32);
      await tap(tester, tapOn('7', 20));
      await locateUser(tester, accuracy: 10);
      expect(collected, isEmpty, reason: 'Vorbedingung: kein Auto-Sammeln');

      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump();

      expect(collected, <String>['7']);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('der Pfeil klappt sie weg', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 320)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      await tap(tester, tapOn('7', 320));

      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();

      expect(find.byType(FactTeaserCard), findsNothing);
      expect(host.submitted, isEmpty);
    });

    testWidgets('ein Tipp auf den Anreißer öffnet nie die Akte', (
      tester,
    ) async {
      // **Das ist die Produktregel und keine Kosmetik.** Die ganze Karte ist
      // die Tippfläche, aber ihre Handlung zeigt den Weg. Der Detail-Screen
      // darf nur vor Ort geöffnet werden, sonst kann man die Stadt vom Sofa
      // aus durchlesen.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 320)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      await tap(tester, tapOn('7', 320));

      await tester.tap(find.text(de.text('map.teaser.fallback')));
      await tester.pump(const Duration(seconds: 2));

      expect(opened, isEmpty);
      expect(collected, isEmpty);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });
  });

  group('Weg zeigen (P27b, screen-map.jsx:4752-4785)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final String showWay = de.text('tour.cta.showWay').toUpperCase();
    final String backToMe = de.text('map.cta.backToMe').toUpperCase();
    final String hideWay = de.text('map.cta.hideWay').toUpperCase();
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    /// Karte lebt, Nutzer geortet, Karte zum Ballon in [meters] offen.
    Future<void> cardAt(WidgetTester tester, double meters) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', meters)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester, zoom: 16.2);
      await locateUser(tester);
      await tap(tester, tapOn('7', meters));
    }

    testWidgets('über 250 m: Übersicht aus Nutzer und Ziel, dann „Zurück zu '
        'mir“', (tester) async {
      await cardAt(tester, 1200);

      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      final MapCameraIntent intent = host.submitted.single;
      final MapCameraOneShot expected = wayOverviewIntent(
        user: user,
        target: northOf(1200),
        viewport: phone,
        currentPitch: 58,
        // Die Testfläche ist 600 hoch.
        coveredBelow: 600 - tester.getRect(find.byType(FactTeaserCard)).top,
      );
      expect(intent, isA<MapCameraOneShot>());
      expect(intent.change, expected.change);
      expect(intent.motion, expected.motion);
      // Die Kamera bleibt in der Übersicht, das GPS zieht sie nicht zurück.
      expect(intent.freesCamera, isTrue);
      expect(find.text(backToMe), findsOneWidget);
      expect(find.text('1,2 km · $showWay'), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('„Zurück zu mir“ holt das Folgen und den Zoom von vorher '
        'zurück', (tester) async {
      await cardAt(tester, 1200);
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text(backToMe));
      await tester.pump();

      expect(host.submitted, hasLength(2));
      final MapCameraIntent back = host.submitted.last;
      expect(back.resumesFollow, isTrue);
      expect(back.change.center, user);
      // `zoomBeforeOverviewRef` (`:4778`): der Zoom, auf dem die Karte vor
      // der Übersicht stand, nicht der Heimatzoom.
      expect(back.change.zoom, 16.2);
      // P27d: „Kamera zurück, Weg bleibt“ (`:4985`). Die Handlung blendet
      // den Weg jetzt aus, statt ihn noch einmal zu zeigen.
      expect(find.text('1,2 km · $hideWay'), findsOneWidget);
      expect(host.removedRouteLines, isEmpty);
    });

    testWidgets('wer vorher selbst verschoben hat, kehrt auf den Heimatzoom '
        'zurück', (tester) async {
      // Gemerkt wird nur aus dem Folgen (`if (camModeRef.current ===
      // 'follow')`, `:4778`).
      host.followsUser = false;
      await cardAt(tester, 1200);
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text(backToMe));
      await tester.pump();

      expect(host.submitted.last.change.zoom, mapHomeZoom);
    });

    testWidgets('bis 250 m bewegt sich die Kamera nicht, aber die Linie '
        'kommt', (tester) async {
      // „Nahe Ziele (bis 250 m) nie anfliegen: die Punkte führen hin, der
      // Blick bleibt“ (`:4774-4776`).
      await cardAt(tester, 200);

      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      expect(host.submitted, isEmpty);
      expect(host.routeLines.single.id, factWayLineId);
      expect(host.routeLines.single.path, <MapPosition>[user, northOf(200)]);
      expect(find.text('200 m · $hideWay'), findsOneWidget);
      expect(find.text(backToMe), findsNothing);
    });

    testWidgets('ohne Ortung bewegt sich nichts', (tester) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 1200)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await tap(tester, tapOn('7', 1200));

      await tester.tap(find.text(showWay));
      await tester.pump();

      expect(host.submitted, isEmpty);
    });
  });

  group('Die Karte unten verdeckt das Ziel nie (E-547)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    const String hook =
        'Warum hängt am Rathaus ein Drache, der alle krank machte?';

    setUpAll(loadAppFonts);

    /// Karte zum Fakt in [meters] nach Norden offen, das Ziel laut Kamera bei
    /// [targetY] Stilpixeln von oben.
    Future<void> cardOpen(
      WidgetTester tester, {
      required Size size,
      required double scale,
      required double targetY,
      double meters = 1200,
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      host
        ..viewport = MapViewport(
          widthInScreenPixels: size.width,
          heightInScreenPixels: size.height,
        )
        ..projectionAnswer = <MapScreenPoint?>[
          MapScreenPoint(
            xInScreenPixels: size.width / 2,
            yInScreenPixels: targetY,
            isInFrontOfCamera: true,
          ),
        ];
      final Fact fact = Fact(
        id: FactId(7),
        categoryId: 'hist',
        content: const FactText(title: 'T', category: 'Geschichte', hook: hook),
        coordinates: FactCoordinates(
          latitude: user.latitude,
          longitude: user.longitude,
        ),
      );
      await pumpOverlay(
        tester,
        container: newContainer(
          points: <MapOverlayPoint>[pointAt('7', meters)],
          facts: <Fact>[fact],
        ),
        textScale: scale,
      );
      await mapComesAlive(tester, zoom: 16.2);
      await locateUser(tester);
      await tap(tester, tapOn('7', meters));
      await tester.pump(FactTeaserCard.fadeIn);
    }

    final Finder card = find.byType(FactTeaserCard);

    Future<void> showWay(WidgetTester tester) async {
      await tester.tap(
        find.textContaining(de.text('tour.cta.showWay').toUpperCase()),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(FactTeaserCard.fadeIn);
    }

    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(390, 844), 1),
      (const Size(390, 844), 2),
      (const Size(390, 844), 3),
      (const Size(320, 568), 1),
      (const Size(320, 568), 2),
      (const Size(320, 568), 3),
      // Nur das iPad lässt sich quer halten.
      (const Size(1133, 744), 1),
      (const Size(1133, 744), 3),
    ]) {
      testWidgets('${size.width.toInt()} × ${size.height.toInt()}, Schrift '
          '$scale: Nutzer und Ziel stehen zwischen Kopfzeile und Karte', (
        tester,
      ) async {
        await cardOpen(
          tester,
          size: size,
          scale: scale,
          targetY: size.height - 60,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getRect(card).top, greaterThan(150));

        await showWay(tester);

        final double cardTop = tester.getRect(card).top;
        final MapCameraChange change = host.submitted.single.change;
        for (final MapPosition place in <MapPosition>[user, northOf(1200)]) {
          final ({double x, double y}) at = picturePointOf(
            position: place,
            view: MapCameraView(
              center: change.center!,
              zoom: change.zoom!,
              bearing: 0,
              pitch: change.pitch!,
            ),
            viewport: host.viewport!,
          )!;
          expect(at.y, inInclusiveRange(149.5, cardTop - 39.5));
          expect(at.x, closeTo(size.width / 2, 0.1));
        }
        expect(
          find.text(de.text('map.cta.backToMe').toUpperCase()).hitTestable(),
          findsOneWidget,
        );
      });
    }

    testWidgets('knapp über der hohen Karte: das Ziel gilt nicht als frei, '
        'mit Luft darüber schon', (tester) async {
      const Size size = Size(390, 844);
      // 390 breit, Schrift 2: die Karte ist höher als die früheren 320.
      await cardOpen(tester, size: size, scale: 2, targetY: 500, meters: 100);
      final double top = tester.getRect(card).top;
      expect(size.height - top, greaterThan(360));
      expect(top - 20, lessThan(size.height - 320));

      host.projectionAnswer = <MapScreenPoint?>[
        MapScreenPoint(
          xInScreenPixels: 195,
          yInScreenPixels: top - 20,
          isInFrontOfCamera: true,
        ),
      ];
      await showWay(tester);
      expect(host.submitted, hasLength(1));
    });

    testWidgets('die kleine Karte lässt mehr Platz als die festen 320', (
      tester,
    ) async {
      // 844 − 144 − 82 − 12 = 606: bei 540 ist das Ziel gut zu sehen.
      await cardOpen(
        tester,
        size: const Size(390, 844),
        scale: 1,
        targetY: 540,
      );
      await showWay(tester);
      expect(host.submitted, isEmpty);
    });

    testWidgets('passt der Text nicht, lässt er sich schieben, und das '
        'klappt die Karte nicht ein', (tester) async {
      await cardOpen(
        tester,
        size: const Size(320, 568),
        scale: 3,
        targetY: 508,
      );
      final Finder text = find.text(hook);
      final double before = tester.getTopLeft(text).dy;
      final Offset grip = tester.getTopLeft(card) + const Offset(60, 20);
      await tester.dragFrom(grip, const Offset(0, -120));
      await tester.pump();
      final double scrolled = tester.getTopLeft(text).dy;
      expect(scrolled, lessThan(before));

      await tester.dragFrom(grip, const Offset(0, 90));
      await tester.pump();
      expect(tester.getTopLeft(text).dy, greaterThan(scrolled));
      expect(card, findsOneWidget);

      // Oben angekommen, wischt derselbe Zug die Karte weg.
      await tester.dragFrom(grip, const Offset(0, 300));
      await tester.pump();
      await tester.dragFrom(grip, const Offset(0, 90));
      await tester.pump();
      expect(card, findsNothing);
      expect(find.byType(FactNextPill), findsOneWidget);
    });
  });

  group('Der Fußweg (P41)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final String showWay = de.text('tour.cta.showWay').toUpperCase();
    final String hideWay = de.text('map.cta.hideWay').toUpperCase();
    late FakeWalkingRoutes routes;
    late DateTime now;

    setUp(() {
      routes = FakeWalkingRoutes();
      now = DateTime.utc(2026, 12, 23, 12);
    });

    /// Ein Umweg: erst 200 m nach Osten, dann nach Norden zum Ziel.
    final MapPosition corner = MapPosition(
      latitude: user.latitude,
      longitude:
          user.longitude +
          200 *
              180 /
              (math.pi * 6371000 * math.cos(user.latitude * math.pi / 180)),
    );

    /// Nutzer geortet, „Weg zeigen“ zum Ballon in [meters] angetippt.
    Future<ProviderContainer> showTheWay(
      WidgetTester tester, {
      double meters = 200,
      AppLanguage language = AppLanguage.de,
    }) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', meters)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        walkingRoutes: routes,
        wayClock: () => now,
        language: language,
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await locateUser(tester);
      await tap(tester, tapOn('7', meters));
      final String verb = AppStrings.of(
        language,
      ).text('tour.cta.showWay').toUpperCase();
      await tester.tap(find.textContaining(verb));
      await tester.pump();
      return container;
    }

    Future<void> arrive(WidgetTester tester, {double meters = 200}) async {
      routes.calls.last.answer(<WalkingPoint>[
        (latitude: user.latitude, longitude: user.longitude),
        (latitude: corner.latitude, longitude: corner.longitude),
        (latitude: northOf(meters).latitude, longitude: user.longitude),
      ]);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('vor dem Tipp geht nichts hinaus', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 200)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        walkingRoutes: routes,
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await locateUser(tester);
      await tap(tester, tapOn('7', 200));

      expect(find.text('200 m · $showWay'), findsOneWidget);
      expect(routes.calls, isEmpty);
    });

    testWidgets('erst die Luftlinie, dann der Fußweg, und die Zahl sagt, was '
        'sie bedeutet', (tester) async {
      await showTheWay(tester);

      expect(host.routeLines.single.path, <MapPosition>[user, northOf(200)]);
      expect(find.text('200 m Luftlinie'), findsOneWidget);
      expect(find.text(hideWay), findsOneWidget);
      final double top = tester.getTopLeft(find.text(hideWay)).dy;

      await arrive(tester);

      expect(host.routeLines, hasLength(2));
      expect(host.routeLines.last.id, factWayLineId);
      expect(host.routeLines.last.path, contains(corner));
      expect(host.routeLines.last.path.first, user);
      expect(host.routeLines.last.path.last, northOf(200));
      expect(host.removedRouteLines, isEmpty, reason: 'nichts flackert');
      expect(find.textContaining('zu Fuß'), findsOneWidget);
      expect(find.textContaining('Luftlinie'), findsNothing);
      expect(tester.getTopLeft(find.text(hideWay)).dy, top);
    });

    testWidgets('auf Englisch', (tester) async {
      await showTheWay(tester, language: AppLanguage.en);
      expect(find.text('200 m as the crow flies'), findsOneWidget);
      await arrive(tester);
      expect(find.textContaining('on foot'), findsOneWidget);
    });

    testWidgets('ohne Antwort bleibt die Luftlinie stehen', (tester) async {
      await showTheWay(tester);
      routes.calls.single.fail();
      await tester.pump();
      await tester.pump();

      expect(host.routeLines.single.path, <MapPosition>[user, northOf(200)]);
      expect(find.text('200 m Luftlinie'), findsOneWidget);
    });

    testWidgets('Ausblenden bricht ab, eine späte Antwort zeichnet nichts', (
      tester,
    ) async {
      await showTheWay(tester);
      await tester.tap(find.text(hideWay));
      await tester.pump();

      expect(routes.calls.single.isCancelled, isTrue);
      final int lines = host.routeLines.length;
      await arrive(tester);
      expect(host.routeLines, hasLength(lines));
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('hinter einem anderen Reiter fragt sie nicht', (tester) async {
      await showTheWay(tester, meters: 900);
      routes.calls.single.fail();
      await tester.pump();
      mapVisible.value = false;
      await tester.pump();

      // Weit genug gegangen und lange genug her: nur der Reiter hält sie ab.
      now = now.add(const Duration(minutes: 5));
      await locateUser(tester, metersNorth: 200);
      expect(routes.calls, hasLength(1));

      mapVisible.value = true;
      await tester.pump();
      await locateUser(tester, metersNorth: 201);
      expect(routes.calls, hasLength(2));
    });

    testWidgets('große Schrift auf schmalem Gerät: nichts läuft über', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 568) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await showTheWay(tester, language: AppLanguage.en);

      expect(tester.takeException(), isNull);
      expect(find.text('200 m as the crow flies'), findsOneWidget);
    });
  });

  group('Linie, Zielpin und Ankunft (P27d)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final String showWay = de.text('tour.cta.showWay').toUpperCase();
    final String hideWay = de.text('map.cta.hideWay').toUpperCase();
    final String backToMe = de.text('map.cta.backToMe').toUpperCase();
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );
    const MapScreenPoint onScreen = MapScreenPoint(
      xInScreenPixels: 300,
      yInScreenPixels: 600,
      isInFrontOfCamera: true,
    );

    /// Eine angenommene Ortung bei [at].
    Future<void> locateAt(
      WidgetTester tester,
      MapPosition at, {
      double accuracy = 10,
    }) async {
      location.emit(
        DevicePosition(
          latitude: at.latitude,
          longitude: at.longitude,
          accuracyInMeters: accuracy,
          measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        ),
      );
      await tester.pump();
    }

    /// Karte lebt, Nutzer geortet, Karte zum Ballon [id] in [meters] offen.
    Future<ProviderContainer> cardAt(
      WidgetTester tester,
      double meters, {
      List<MapOverlayPoint>? points,
      FactProximity proximity = FactProximity.empty,
    }) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: points ?? <MapOverlayPoint>[pointAt('7', meters)],
        facts: <Fact>[factWith(7, 'Alter Peter'), factWith(8, 'Neues Rathaus')],
        proximity: proximity,
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester, zoom: 16.2);
      await locateUser(tester);
      await tap(tester, tapOn('7', meters));
      return container;
    }

    testWidgets('„Weg zeigen“ legt den Weg an und zeichnet die Luftlinie', (
      tester,
    ) async {
      final ProviderContainer container = await cardAt(tester, 200);

      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      expect(
        container.read(factWayProvider),
        FactWay(
          factId: '7',
          target: northOf(200),
          style: factCategoryStylesByKey['hist']!,
        ),
      );
      expect(host.routeLines.single.path, <MapPosition>[user, northOf(200)]);
    });

    testWidgets('die Linie folgt jeder neuen Ortung, die Entfernung auch', (
      tester,
    ) async {
      await cardAt(tester, 200);
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      await locateAt(tester, northOf(100));
      await tester.pump();

      expect(host.routeLines, hasLength(2));
      expect(host.routeLines.last.path, <MapPosition>[
        northOf(100),
        northOf(200),
      ]);
      expect(find.text('100 m · $hideWay'), findsOneWidget);
      expect(host.removedRouteLines, isEmpty);
    });

    testWidgets('„Weg ausblenden“ nimmt die Linie und schließt die Karte', (
      tester,
    ) async {
      final ProviderContainer container = await cardAt(tester, 200);
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      await tester.tap(find.text('200 m · $hideWay'));
      await tester.pump();

      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(container.read(factWayProvider), isNull);
      expect(find.byType(FactTeaserCard), findsNothing);
      expect(host.submitted, isEmpty);
    });

    testWidgets('Ankunft im Sammelradius löscht den Weg, die Karte bietet '
        '„Einsammeln“', (tester) async {
      final ProviderContainer container = await cardAt(tester, 200);
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      // 30 m vor dem Ziel: drinnen bei 50 m, aber außerhalb der 18 m, ab
      // denen von selbst gesammelt würde.
      await locateAt(tester, northOf(170));
      await tester.pump();

      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(container.read(factWayProvider), isNull);
      expect(host.routeLines, hasLength(1), reason: 'kein Neuzeichnen mehr');
      expect(find.text(de.text('map.teaser.here')), findsOneWidget);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);
      expect(collected, isEmpty);

      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump();

      expect(collected, <String>['7']);
    });

    testWidgets('kurz vor dem Radius bleibt der Weg und wird neu gezeichnet', (
      tester,
    ) async {
      final ProviderContainer container = await cardAt(tester, 200);
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      await locateAt(tester, northOf(140));
      await tester.pump();

      expect(container.read(factWayProvider), isNotNull);
      expect(host.removedRouteLines, isEmpty);
      expect(find.text('60 m · $hideWay'), findsOneWidget);
    });

    testWidgets('Ankunft aus der Übersicht holt die Kamera zurück zu mir', (
      tester,
    ) async {
      await cardAt(tester, 1200);
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();
      // Wie der echte Host: die Übersicht stellt die Kamera frei.
      host.followsUser = false;
      expect(host.submitted, hasLength(1));

      await locateAt(tester, northOf(1170));
      await tester.pump();

      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(host.submitted, hasLength(2));
      expect(host.submitted.last.resumesFollow, isTrue);
      expect(host.submitted.last.change.center, northOf(1170));
      expect(find.text(backToMe), findsNothing);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);
    });

    testWidgets('Einklappen löscht den Weg, die Kamera bleibt', (tester) async {
      // `onCollapse` in `:6000`: `mapClearOverview()` und Karte zu, kein
      // `recenter`.
      final ProviderContainer container = await cardAt(tester, 1200);
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();

      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(container.read(factWayProvider), isNull);
      expect(host.submitted, hasLength(1));
    });

    testWidgets('ein anderer Ballon löscht den Weg und verlässt die '
        'Übersicht', (tester) async {
      // `sm:4969-4974`: zeigt die Karte einen anderen Fakt als der Weg, geht
      // es zurück zu dir.
      final ProviderContainer container = await cardAt(
        tester,
        1200,
        points: <MapOverlayPoint>[pointAt('7', 1200), pointAt('8', 600)],
      );
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      await tap(tester, tapOn('8', 600));

      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(container.read(factWayProvider), isNull);
      expect(host.submitted, hasLength(2));
      expect(host.submitted.last.resumesFollow, isTrue);
      expect(find.text('600 m · $showWay'), findsOneWidget);
    });

    testWidgets('wer über den Kompass zurückkehrt, sieht nicht mehr „Zurück '
        'zu mir“', (tester) async {
      await cardAt(tester, 1200);
      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();
      host.followsUser = false;
      // Eine Kamerabewegung, während sie frei steht, ändert nichts.
      host.bind(MapCameraView(center: user, zoom: 14, bearing: 0, pitch: 25));
      await tester.pump();
      await tester.pump();
      expect(find.text(backToMe), findsOneWidget);

      // Der Kompass holt das Folgen zurück, der Host meldet die Bewegung.
      host.followsUser = true;
      host.bind(MapCameraView(center: user, zoom: 16, bearing: 0, pitch: 58));
      await tester.pump();
      await tester.pump();

      expect(find.text(backToMe), findsNothing);
      expect(find.text('1,2 km · $hideWay'), findsOneWidget);
      expect(host.removedRouteLines, isEmpty);
    });

    testWidgets('ohne Ortung wartet die Linie auf den ersten Fix', (
      tester,
    ) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 1200)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await tap(tester, tapOn('7', 1200));

      await tester.tap(find.text(showWay));
      await tester.pump();

      expect(container.read(factWayProvider), isNotNull);
      expect(host.routeLines, isEmpty);
      expect(find.text(hideWay), findsOneWidget);

      await locateUser(tester);
      await tester.pump();

      expect(host.routeLines.single.path, <MapPosition>[user, northOf(1200)]);
    });

    testWidgets('liegt die Figur über einem Ballon, bekommt der Ballon den '
        'Tipp (P121, Fund 21)', (tester) async {
      host.projectionAnswer = <MapScreenPoint?>[onScreen];
      int figureTaps = 0;
      await pumpOverlay(
        tester,
        container: newContainer(
          points: <MapOverlayPoint>[pointAt('7', 100)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
          proximity: FactProximity(
            points: <FactProximityPoint>[
              FactProximityPoint(
                id: '7',
                position: northOf(100),
                style: factCategoryStylesByKey['hist']!,
                distanceInMeters: 100,
              ),
            ],
          ),
        ),
        // Die Figur steht bei 100, 200 logischen Pixeln, genau über dem Pin.
        userMarker: Stack(
          children: <Widget>[
            Positioned(
              left: 60,
              top: 120,
              width: 80,
              height: 160,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => figureTaps++,
              ),
            ),
          ],
        ),
      );
      await mapComesAlive(tester);
      await locateUser(tester);
      await tester.pump();
      final Rect balloon = tester.getRect(
        find.byKey(const ValueKey<String>('7')),
      );
      expect(balloon.center.dx, closeTo(100, 1));

      await tester.tapAt(balloon.center);
      await tester.pump();
      expect(figureTaps, 0);
      expect(find.byType(FactTeaserCard), findsOneWidget);

      // Neben dem Ballon gehört der Tipp weiter der Figur.
      await tester.tapAt(Offset(100, balloon.bottom + 40));
      await tester.pump();
      expect(figureTaps, 1);
    });

    testWidgets('der Zielpin steht am Ziel, der Ballon des Ziels nicht mehr', (
      tester,
    ) async {
      host.projectionAnswer = <MapScreenPoint?>[onScreen];
      await cardAt(
        tester,
        100,
        proximity: FactProximity(
          points: <FactProximityPoint>[
            FactProximityPoint(
              id: '7',
              position: northOf(100),
              style: factCategoryStylesByKey['hist']!,
              distanceInMeters: 100,
            ),
          ],
        ),
      );
      expect(find.byKey(const ValueKey<String>('7')), findsOneWidget);
      expect(find.byKey(FactWayTargetPin.pinKey), findsNothing);

      await tester.tap(find.text('100 m · $showWay'));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const ValueKey<String>('7')), findsNothing);
      expect(find.byKey(FactWayTargetPin.pinKey), findsOneWidget);
      // `anchor: 'bottom'`: die Spitze des Stiels auf dem Ziel, in
      // logischen Pixeln (Testfläche mit Faktor 3).
      final Rect pin = tester.getRect(find.byKey(FactWayTargetPin.pinKey));
      final double ratio = tester.view.devicePixelRatio;
      expect(pin.bottomCenter.dx, closeTo(300 / ratio, 0.01));
      expect(pin.bottomCenter.dy, closeTo(600 / ratio, 0.01));
      expect(host.projected.last, <MapPosition>[northOf(100)]);

      await tester.tap(find.text('100 m · $hideWay'));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(FactWayTargetPin.pinKey), findsNothing);
      expect(find.byKey(const ValueKey<String>('7')), findsOneWidget);
    });

    testWidgets('verschwindet die Karte vom Bildschirm, geht die Linie mit', (
      tester,
    ) async {
      await cardAt(tester, 200);
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());

      expect(host.removedRouteLines, <String>[factWayLineId]);
    });
  });

  group('Verschieben und Moduswechsel löschen den Weg (P27e)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final String showWay = de.text('tour.cta.showWay').toUpperCase();
    final String backToMe = de.text('map.cta.backToMe').toUpperCase();
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    /// Karte lebt, Nutzer geortet, Karte zum Ballon in [meters] offen und
    /// „Weg zeigen“ getippt.
    Future<ProviderContainer> wayTo(WidgetTester tester, double meters) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', meters)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester, zoom: 16.2);
      await locateUser(tester);
      await tap(tester, tapOn('7', meters));
      await tester.tap(find.textContaining(showWay));
      await tester.pump();
      // Die Übersicht misst die Karte erst, wenn sie steht (E-547).
      await tester.pump();
      expect(
        container.read(factWayProvider),
        isNotNull,
        reason: 'Vorbedingung',
      );
      return container;
    }

    /// Der Host meldet „vom Nutzer freigeschoben“; zwei Bilder aus dem Grund
    /// an [tap].
    Future<void> userPans(WidgetTester tester) async {
      host.panByUser();
      await tester.pump();
      await tester.pump();
    }

    testWidgets('Verschieben löscht den Weg, die Karte bleibt und bietet ihn '
        'wieder an', (tester) async {
      // `dragstart` (`:2948-2952`) ruft `mapClearOverview` und fasst
      // `teaserFactId` nicht an: die Karte bleibt auf dem Fakt.
      final ProviderContainer container = await wayTo(tester, 200);

      await userPans(tester);

      expect(container.read(factWayProvider), isNull);
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(find.byType(FactTeaserCard), findsOneWidget);
      expect(find.text('200 m · $showWay'), findsOneWidget);
      expect(host.submitted, isEmpty, reason: 'die Kamera bleibt, wo sie ist');
    });

    testWidgets('Verschieben aus der Übersicht verlässt sie ohne Rückfahrt', (
      tester,
    ) async {
      // `setCamMode('free')` und kein `recenter`: „Karte bleibt, wo du sie
      // hingeschoben hast (auch aus der Übersicht heraus)“ (`:2947`).
      final ProviderContainer container = await wayTo(tester, 1200);
      expect(find.text(backToMe), findsOneWidget, reason: 'Vorbedingung');

      await userPans(tester);

      expect(container.read(factWayProvider), isNull);
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(find.text(backToMe), findsNothing);
      expect(find.text('1,2 km · $showWay'), findsOneWidget);
      expect(host.submitted, hasLength(1), reason: 'nur die Übersicht');
    });

    testWidgets('Verschieben ohne Weg lässt die Karte, wie sie ist', (
      tester,
    ) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 200)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await locateUser(tester);
      await tap(tester, tapOn('7', 200));

      await userPans(tester);

      expect(host.removedRouteLines, isEmpty);
      expect(find.text('200 m · $showWay'), findsOneWidget);
    });

    testWidgets('der Flug in eine Stadt löscht den Weg und stellt die Kamera '
        'frei (P42)', (tester) async {
      // `mapFlyToCity`, `sm:4706-4714`.
      final ProviderContainer container = await wayTo(tester, 1200);
      expect(find.text(backToMe), findsOneWidget, reason: 'Vorbedingung');
      const MapPosition rome = MapPosition(latitude: 41.9, longitude: 12.48);

      container.read(mapFlightRequestProvider.notifier).toPlace(rome);
      await tester.pump();

      expect(container.read(factWayProvider), isNull);
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(find.text(backToMe), findsNothing);
      // Übersicht und Flug, dazwischen keine Rückfahrt zum Nutzer.
      expect(host.submitted, hasLength(2));
      expect(host.submitted.last.change.center, rome);
      expect(host.submitted.last.change.zoom, cityFlightZoom);
      expect(host.submitted.last.freesCamera, isTrue);
    });

    testWidgets('zweimal dieselbe Stadt fliegt zweimal', (tester) async {
      final ProviderContainer container = newContainer(
        points: const <MapOverlayPoint>[],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      const MapPosition rome = MapPosition(latitude: 41.9, longitude: 12.48);

      for (var i = 0; i < 2; i++) {
        container.read(mapFlightRequestProvider.notifier).toPlace(rome);
        await tester.pump();
      }

      expect(host.submitted, hasLength(2));
    });

    testWidgets('der Flug zu einem Fakt zeigt unten dessen Karte (P43)', (
      tester,
    ) async {
      // `fact-focus`, `sm:4193-4211`.
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 200), pointAt('8', 900)],
        facts: <Fact>[factWith(7, 'Alter Peter'), factWith(8, 'Neues Rathaus')],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      await locateUser(tester);
      await tap(tester, tapOn('7', 200));
      await tester.tap(find.textContaining(showWay));
      await tester.pump();

      container
          .read(mapFlightRequestProvider.notifier)
          .toFact(factId: '8', position: northOf(900));
      await tester.pump();

      expect(container.read(factWayProvider), isNull);
      expect(find.text('900 m · $showWay'), findsOneWidget);
      expect(host.submitted.last.change.center, northOf(900));
      expect(host.submitted.last.change.zoom, factFlightZoom);
      expect(host.submitted.last.freesCamera, isTrue);
    });

    testWidgets('der Flug zu einem unbekannten Fakt fliegt ohne Karte', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: const <MapOverlayPoint>[],
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);

      container
          .read(mapFlightRequestProvider.notifier)
          .toFact(factId: '99', position: northOf(50));
      await tester.pump();

      expect(host.submitted, hasLength(1));
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('der Moduswechsel aus der Übersicht löscht den Weg und holt '
        'die Kamera zurück', (tester) async {
      // `useEffect(..., [mode])` in `:4476-4483`: nur bei `camMode ===
      // 'overview'`.
      final ProviderContainer container = await wayTo(tester, 1200);

      container.read(mapModeProvider.notifier).select(MapMode.tour);
      await tester.pump();

      expect(container.read(factWayProvider), isNull);
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(host.submitted, hasLength(2));
      expect(host.submitted.last.resumesFollow, isTrue);
      expect(host.submitted.last.change.center, user);
      expect(host.submitted.last.change.zoom, 16.2);
      // P27c: im Rundgang steht die Karte gar nicht (`mode ===
      // 'fact-finder'`, `sm:5924`). Bis dahin stand sie hier mit „Weg
      // zeigen“.
      expect(find.byType(FactTeaserCard), findsNothing);

      container.read(mapModeProvider.notifier).select(MapMode.factFinder);
      await tester.pump();

      // Zurück im Entdecken steht sie wieder, auf demselben Fakt und ohne
      // Übersicht.
      expect(find.text(backToMe), findsNothing);
      expect(find.text('1,2 km · $showWay'), findsOneWidget);
    });

    testWidgets('der Moduswechsel ohne Übersicht lässt den Weg stehen', (
      tester,
    ) async {
      final ProviderContainer container = await wayTo(tester, 200);

      container.read(mapModeProvider.notifier).select(MapMode.tour);
      await tester.pump();

      expect(container.read(factWayProvider), isNotNull);
      expect(host.removedRouteLines, isEmpty);
      expect(host.submitted, isEmpty);
    });
  });

  group('Ein Flugwunsch wartet auf die Karte (P172)', () {
    const MapPosition rome = MapPosition(latitude: 41.9, longitude: 12.48);

    void wish(ProviderContainer container, [String factId = '7']) => container
        .read(mapFlightRequestProvider.notifier)
        .toFact(factId: factId, position: northOf(900));

    ProviderContainer withFact({Completer<MapOverlay>? overlayGate}) =>
        newContainer(
          points: <MapOverlayPoint>[pointAt('7', 900)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
          overlayGate: overlayGate,
        );

    testWidgets('er kam vor dem Overlay: ein Flug, sobald die Karte lebt', (
      tester,
    ) async {
      final ProviderContainer container = withFact();
      wish(container);
      await pumpOverlay(tester, container: container);
      expect(host.submitted, isEmpty);

      await mapComesAlive(tester);
      await mapComesAlive(tester, zoom: 15);

      expect(host.submitted, hasLength(1));
      expect(host.submitted.single.change.center, northOf(900));
      expect(host.submitted.single.change.zoom, factFlightZoom);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    testWidgets('er kam danach, aber vor der Karte: ebenso', (tester) async {
      final ProviderContainer container = withFact();
      await pumpOverlay(tester, container: container);
      wish(container);
      await tester.pump();
      expect(host.submitted, isEmpty);

      await mapComesAlive(tester);

      expect(host.submitted, hasLength(1));
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    testWidgets('kommen die Punkte später, kommt die Karte unten nach', (
      tester,
    ) async {
      final Completer<MapOverlay> points = Completer<MapOverlay>();
      final ProviderContainer container = withFact(overlayGate: points);
      wish(container);
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      expect(host.submitted, hasLength(1));
      expect(find.byType(FactTeaserCard), findsNothing);

      points.complete(
        MapOverlay(
          id: factOverlayId,
          points: <MapOverlayPoint>[pointAt('7', 900)],
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(FactTeaserCard), findsOneWidget);
      expect(host.submitted, hasLength(1));
    });

    testWidgets('ein neuerer Wunsch ersetzt den wartenden', (tester) async {
      final ProviderContainer container = withFact();
      await pumpOverlay(tester, container: container);
      wish(container);
      container.read(mapFlightRequestProvider.notifier).toPlace(rome);
      await tester.pump();

      await mapComesAlive(tester);

      expect(host.submitted, hasLength(1));
      expect(host.submitted.single.change.center, rome);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('greift der Nutzer vorher in die Karte, verfällt er', (
      tester,
    ) async {
      final ProviderContainer container = withFact();
      await pumpOverlay(tester, container: container);
      wish(container);
      await tester.pump();

      host.panByUser();
      await tester.pump();
      await mapComesAlive(tester);

      expect(host.submitted, isEmpty);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('ein ausgeführter fliegt beim Neubau nicht noch einmal', (
      tester,
    ) async {
      final ProviderContainer container = withFact();
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);
      wish(container);
      await tester.pump();
      expect(host.submitted, hasLength(1), reason: 'Vorbedingung');

      await tester.pumpWidget(const SizedBox());
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester);

      expect(host.submitted, hasLength(1));
    });
  });

  group('Die Karte „Nächster Fakt“ (P27c, sm:5918-6006)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final String showWay = de.text('tour.cta.showWay').toUpperCase();
    final String hideWay = de.text('map.cta.hideWay').toUpperCase();
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    Future<void> locateAt(WidgetTester tester, MapPosition at) async {
      location.emit(
        DevicePosition(
          latitude: at.latitude,
          longitude: at.longitude,
          accuracyInMeters: 10,
          measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        ),
      );
      await tester.pump();
    }

    /// Karte lebt, Nutzer geortet, kein Tipp.
    Future<ProviderContainer> ready(
      WidgetTester tester, {
      required List<MapOverlayPoint> points,
      List<FactId> collectedFacts = const <FactId>[],
      ActiveHunt? activeHunt,
      bool locate = true,
    }) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: points,
        collectedFacts: collectedFacts,
        activeHunt: activeHunt,
      );
      await pumpOverlay(tester, container: container);
      await mapComesAlive(tester, zoom: 16.2);
      if (locate) {
        await locateUser(tester);
        // Ein zweites Bild: die Ortung kommt als Strom-Ereignis, das
        // `setState` danach braucht ein eigenes Bild (siehe [tap]).
        await tester.pump();
      }
      return container;
    }

    Future<void> expandPill(WidgetTester tester) async {
      await tester.tap(find.byType(FactNextPill));
      await tester.pump();
      await tester.pump(FactTeaserCard.expandIn);
    }

    testWidgets('startet eingeklappt: Pille mit der Entfernung zum nächsten '
        'Fakt, keine Karte', (tester) async {
      // `useState(true)` (`:2227`): seit dem 25.10.2026 immer eingeklappt.
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 900), pointAt('8', 320)],
      );

      expect(find.byType(FactNextPill), findsOneWidget);
      expect(find.text('320 m'), findsOneWidget);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('die Pille nennt in der Vorlesehilfe die Entfernung', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 320)]);
      // Über `nfbPillIn` hinweg: bei Deckkraft 0 gibt es keine Vorlesehilfe.
      await tester.pump(FactNextPill.popIn);

      expect(
        find.bySemanticsLabel(
          de.text('map.nfb.expand', params: <String, String>{'d': '320 m'}),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('ohne Ortung steht unten nichts', (tester) async {
      // `if (!tf && !userPos) return null` (`:5944`).
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('8', 320)],
        locate: false,
      );

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('ein gesammelter Fakt ist nie der nächste', (tester) async {
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 300), pointAt('8', 600)],
        collectedFacts: const <FactId>[FactId(7)],
      );

      expect(find.text('600 m'), findsOneWidget);
      expect(find.text('300 m'), findsNothing);
    });

    testWidgets('alles gesammelt: weder Pille noch Karte', (tester) async {
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 300)],
        collectedFacts: const <FactId>[FactId(7)],
      );

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.byType(FactTeaserCard), findsNothing);
      // P65: ohne Karte unten kein Ring.
      expect(container.read(factCardTargetProvider), isNull);
    });

    testWidgets('Ring (P65): der Fakt der Karte unten ist das Ziel, auch der '
        'nächste hinter der Pille', (tester) async {
      // `mapCardFact = mapTeaserFact || nearbyFact` (`sm:4955-4958`).
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 900), pointAt('8', 320)],
      );
      expect(container.read(factCardTargetProvider), '8');

      await expandPill(tester);
      expect(container.read(factCardTargetProvider), '8');
    });

    testWidgets('die Pille klappt die Karte zum nächsten Fakt auf, und die '
        'folgt der Ortung', (tester) async {
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 900), pointAt('8', 320)],
      );

      await expandPill(tester);

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.text('320 m · $showWay'), findsOneWidget);
      expect(find.text(de.text('map.teaser.fallback')), findsOneWidget);

      // 700 m nördlich ist '7' nur noch 200 m weg, '8' aber 380 m.
      await locateAt(tester, northOf(700));
      await tester.pump();

      expect(find.text('200 m · $showWay'), findsOneWidget);
      expect(find.textContaining('380 M'), findsNothing);
    });

    testWidgets('der Pfeil klappt sie wieder ein, die Pille kommt zurück', (
      tester,
    ) async {
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 320)]);
      await expandPill(tester);

      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();

      expect(find.byType(FactTeaserCard), findsNothing);
      expect(find.byType(FactNextPill), findsOneWidget);
    });

    testWidgets('nach unten wischen über 40 Pixel klappt ein, weniger nicht', (
      tester,
    ) async {
      // `if (e.changedTouches[0].clientY - y0 > 40)` (`:5986`).
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 320)]);
      await expandPill(tester);
      final Offset start = tester.getCenter(find.byType(FactTeaserCard));

      await tester.dragFrom(start, const Offset(0, 30));
      await tester.pump();
      expect(find.byType(FactTeaserCard), findsOneWidget);
      expect(collected, isEmpty, reason: 'ein Wischen ist kein Tipp');

      await tester.dragFrom(start, const Offset(0, 60));
      await tester.pump();
      expect(find.byType(FactTeaserCard), findsNothing);
      expect(find.byType(FactNextPill), findsOneWidget);
      expect(host.submitted, isEmpty, reason: 'und auch kein „Weg zeigen“');
    });

    testWidgets('im Sammelradius geht sie von selbst auf, ohne Pfeil und '
        'ohne Wischen', (tester) async {
      // 30 m: drinnen bei 50 m, draußen bei den 18 m des automatischen
      // Sammelns. `nfbCollapsed && !tf && !near` (`:5955`).
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 30)]);

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.text(de.text('map.teaser.here')), findsOneWidget);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);
      expect(find.byKey(FactTeaserCard.collapseTargetKey), findsNothing);

      final Offset start = tester.getCenter(find.byType(FactTeaserCard));
      await tester.dragFrom(start, const Offset(0, 80));
      await tester.pump();
      expect(find.byType(FactTeaserCard), findsOneWidget);

      // Wer weitergeht, sieht wieder die Pille: eingeklappt war sie nie
      // anders.
      await locateAt(tester, northOf(-300));
      await tester.pump();
      expect(find.byType(FactTeaserCard), findsNothing);
      expect(find.text('330 m'), findsOneWidget);
    });

    testWidgets('„Einsammeln“ auf der Karte sammelt, danach steht der '
        'nächste offene Fakt da', (tester) async {
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('8', 30), pointAt('9', 500)],
      );

      await tester.tap(find.text(de.text('map.nfb.collect')));
      await tester.pump();

      expect(collected, <String>['8']);
      // „Gesammelt = erledigt“ (`:2205-2206`): unten steht jetzt '9', und
      // weil sie eingeklappt ist, als Pille.
      expect(find.text('500 m'), findsOneWidget);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('ein angetippter Ballon geht vor und klappt auf', (
      tester,
    ) async {
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 900), pointAt('8', 320)],
      );

      await tap(tester, tapOn('7', 900));

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.text('900 m · $showWay'), findsOneWidget);

      // Einklappen gibt den Ballon frei, unten steht wieder der nächste.
      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();
      expect(find.text('320 m'), findsOneWidget);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('„Weg zeigen“ hält den Fakt fest, auch wenn ein anderer '
        'näher rückt', (tester) async {
      // `setTeaserFactIdRef.current?.(mapFactKey(fact))` in
      // `mapStartOverview` (`:4763-4764`).
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 200), pointAt('8', 400)],
      );
      await expandPill(tester);

      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();
      expect(container.read(factWayProvider)?.factId, '7');

      // 380 m nördlich: '8' ist 20 m weg, '7' 180 m.
      await locateAt(tester, northOf(380));
      await tester.pump();

      expect(find.text('180 m · $hideWay'), findsOneWidget);
      expect(container.read(factWayProvider)?.factId, '7');
    });

    testWidgets('wird der festgehaltene Fakt gesammelt, gehen Weg und Karte '
        'auf den nächsten', (tester) async {
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 200), pointAt('8', 400)],
      );
      await tap(tester, tapOn('7', 200));
      await tester.tap(find.text('200 m · $showWay'));
      await tester.pump();

      // Etwa über einen zweiten Weg, der dieselbe Sammlung schreibt.
      await container
          .read(collectedFactsProvider.notifier)
          .collect(const FactId(7));
      await tester.pump();

      expect(container.read(factWayProvider), isNull);
      expect(host.removedRouteLines, <String>[factWayLineId]);
      expect(find.text('400 m'), findsOneWidget);
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('im Rundgang steht weder Pille noch Karte', (tester) async {
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('8', 320)],
      );

      container.read(mapModeProvider.notifier).select(MapMode.tour);
      await tester.pump();
      expect(find.byType(FactNextPill), findsNothing);

      // Auch ein Ballon-Tipp zeigt im Rundgang keine Karte (`:5924`).
      await tap(tester, tapOn('8', 320));
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('bei zwei fast gleich weiten Fakten springt sie nicht hin und '
        'her (E-1017)', (tester) async {
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 300), pointAt('8', -290)],
      );
      String? target() => container.read(factCardTargetProvider);
      Future<void> stand(double metersNorth) async {
        await locateUser(tester, metersNorth: metersNorth);
        await tester.pump();
        await tester.pump();
      }

      expect(target(), '8');
      // Die Ortung schwankt um die Mitte: '7' ist jetzt 6 Meter näher.
      await stand(8);
      expect(target(), '8');
      // Wirklich losgegangen: 30 Meter näher.
      await stand(20);
      expect(target(), '7');
      // Und wieder die Schwankung, von der anderen Seite.
      await stand(2);
      expect(target(), '7');
    });

    testWidgets('während einer Jagd steht weder Pille noch Karte', (
      tester,
    ) async {
      // `!activeHunt` (`:5924`). Damit verdeckt die Jagd-Pille in
      // `map_page.dart` auch keine Karte mehr.
      await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('8', 320), pointAt('9', 30)],
        activeHunt: ActiveHunt.tryFrom(
          stationOrdinal: 1,
          stationCount: 7,
          stationTitle: 'Station 1',
          stationLatitude: 48.1467,
          stationLongitude: 11.5661,
          stations: pendingHuntStations(7),
          startedAt: activeHuntStartedAt,
          difficulty: null,
          duration: HuntDuration.sixty,
        ),
      );

      expect(find.byType(FactNextPill), findsNothing);
      expect(find.byType(FactTeaserCard), findsNothing);

      await tap(tester, tapOn('8', 320));
      expect(find.byType(FactTeaserCard), findsNothing);
    });

    testWidgets('„Weg zeigen“ über 250 m: steht das Ziel frei im Bild, '
        'bleibt die Kamera', (tester) async {
      // `sm:4766-4772`. 300 und 600 Gerätepixel sind bei
      // Faktor 3 die Stilpixel 100 und 200, frei innerhalb von 24 / 150 /
      // 280 auf 400 × 900.
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 300,
          yInScreenPixels: 600,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = await ready(
        tester,
        points: <MapOverlayPoint>[pointAt('7', 1200)],
      );
      await expandPill(tester);

      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      expect(host.projected.last, <MapPosition>[northOf(1200)]);
      expect(host.submitted, isEmpty);
      expect(container.read(factWayProvider)?.factId, '7');
      expect(find.text('1,2 km · $hideWay'), findsOneWidget);
    });

    testWidgets('„Weg zeigen“ ganz nah: hinter der Karte versteckt, kommt '
        'die Übersicht auch dann (P121, Fund 25)', (tester) async {
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 1000,
          yInScreenPixels: 2100,
          isInFrontOfCamera: true,
        ),
      ];
      await ready(tester, points: <MapOverlayPoint>[pointAt('7', 56)]);
      await expandPill(tester);

      await tester.tap(find.text('56 m · $showWay'));
      await tester.pump();
      await tester.pump();

      expect(host.submitted.single, isA<MapCameraOneShot>());
      expect(
        find.text(de.text('map.cta.backToMe').toUpperCase()),
        findsOneWidget,
      );
    });

    testWidgets('„Weg zeigen“ ganz nah und gut zu sehen: der Blick bleibt', (
      tester,
    ) async {
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 600,
          yInScreenPixels: 1200,
          isInFrontOfCamera: true,
        ),
      ];
      await ready(tester, points: <MapOverlayPoint>[pointAt('7', 56)]);
      await expandPill(tester);

      await tester.tap(find.text('56 m · $showWay'));
      await tester.pump();
      await tester.pump();

      expect(host.submitted, isEmpty);
    });

    testWidgets('„Weg zeigen“ über 250 m: unter der Karte zählt nicht als '
        'im Bild, die Kamera fährt', (tester) async {
      // Stilpixel y = 2400 / 3 = 800, also im Streifen der unteren 280.
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 600,
          yInScreenPixels: 2400,
          isInFrontOfCamera: true,
        ),
      ];
      await ready(tester, points: <MapOverlayPoint>[pointAt('7', 1200)]);
      await expandPill(tester);

      await tester.tap(find.text('1,2 km · $showWay'));
      await tester.pump();
      await tester.pump();

      expect(host.submitted.single, isA<MapCameraOneShot>());
      expect(
        find.text(de.text('map.cta.backToMe').toUpperCase()),
        findsOneWidget,
      );
    });
  });

  group('Die Geschichte des Tages unten (P54, sm:5926-5942)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );
    const MapDailyInvite invite = MapDailyInvite(
      headline: 'Warum der Turm schief steht',
      cityName: 'München',
    );
    late int opens;
    late int hides;

    setUp(() {
      opens = 0;
      hides = 0;
    });

    Future<void> ready(
      WidgetTester tester, {
      required List<MapOverlayPoint> points,
      MapDailyInvite? daily = invite,
      bool locate = true,
      ActiveHunt? activeHunt,
      bool withDaily = true,
      LocationPhase? locationPhase,
      Completer<MapOverlay>? overlayGate,
      bool tourUnderway = false,
    }) async {
      host.viewport = phone;
      final ProviderContainer container = newContainer(
        points: points,
        dailyInvite: daily,
        activeHunt: activeHunt,
        locationPhase: locationPhase,
        overlayGate: overlayGate,
        tourUnderway: tourUnderway,
      );
      await pumpOverlay(
        tester,
        container: container,
        onOpenDaily: withDaily ? () => opens++ : null,
        onHideDailyToday: withDaily ? () => hides++ : null,
      );
      await mapComesAlive(tester, zoom: 16.2);
      if (locate) {
        await locateUser(tester);
        await tester.pump();
      }
      await tester.pump(MapDailyCard.enterIn);
    }

    testWidgets('ohne Fakt in der Nähe steht die Geschichte unten', (
      tester,
    ) async {
      await ready(tester, points: const <MapOverlayPoint>[]);

      expect(find.byType(MapDailyCard), findsOneWidget);
      expect(find.text('HEUTE · MÜNCHEN'), findsOneWidget);
      expect(find.text('Warum der Turm schief steht'), findsOneWidget);
      await tester.tap(find.byKey(MapDailyCard.cardKey));
      expect(opens, 1);
    });

    for (final LocationPhase phase in <LocationPhase>[
      LocationPhase.denied,
      LocationPhase.serviceOff,
      LocationPhase.later,
    ]) {
      testWidgets('ohne Ortung auch (${phase.name})', (tester) async {
        await ready(
          tester,
          points: <MapOverlayPoint>[pointAt('8', 320)],
          locate: false,
          locationPhase: phase,
        );
        expect(find.byType(MapDailyCard), findsOneWidget);
      });
    }

    testWidgets('solange der Standort gesucht wird, steht unten nichts '
        '(P121, Fund 19)', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        locate: false,
        locationPhase: LocationPhase.active,
      );
      expect(find.byType(MapDailyCard), findsNothing);

      await locateUser(tester);
      await tester.pump();
      await tester.pump(MapDailyCard.enterIn);
      expect(find.byType(MapDailyCard), findsOneWidget);
    });

    testWidgets('solange die Fakten laden, steht unten nichts (P121)', (
      tester,
    ) async {
      final Completer<MapOverlay> gate = Completer<MapOverlay>();
      await ready(tester, points: const <MapOverlayPoint>[], overlayGate: gate);
      expect(find.byType(MapDailyCard), findsNothing);

      gate.complete(
        MapOverlay(
          id: factOverlayId,
          points: <MapOverlayPoint>[pointAt('8', 900)],
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(MapDailyCard), findsNothing);
      expect(find.byType(FactNextPill), findsOneWidget);
    });

    group('kommt keine Ortung, steht sie trotzdem da (E-546)', () {
      final Finder daily = find.byType(MapDailyCard);
      final Finder pill = find.byType(FactNextPill);

      ProviderContainer containerOf(WidgetTester tester) =>
          ProviderScope.containerOf(
            tester.element(find.byType(FactCollectOverlay)),
          );

      /// Standort erlaubt, aber noch keine Ortung.
      Future<void> indoors(
        WidgetTester tester, {
        List<MapOverlayPoint>? points,
        MapDailyInvite daily = invite,
        LocationPhase phase = LocationPhase.active,
        Completer<MapOverlay>? overlayGate,
        ActiveHunt? activeHunt,
        bool tourUnderway = false,
      }) => ready(
        tester,
        points: points ?? <MapOverlayPoint>[pointAt('8', 320)],
        daily: daily,
        locate: false,
        locationPhase: phase,
        overlayGate: overlayGate,
        activeHunt: activeHunt,
        tourUnderway: tourUnderway,
      );

      Future<void> waitOut(WidgetTester tester) async {
        await tester.pump(mapDailySearchPatience);
        await tester.pump(MapDailyCard.enterIn);
      }

      for (final LocationPhase phase in <LocationPhase>[
        LocationPhase.active,
        LocationPhase.checking,
      ]) {
        testWidgets('nach wenigen Sekunden, vorher nicht (${phase.name})', (
          tester,
        ) async {
          await indoors(tester, phase: phase);
          await tester.pump(const Duration(seconds: 2));
          expect(daily, findsNothing);

          await waitOut(tester);
          expect(daily, findsOneWidget);
          await tester.tap(find.byKey(MapDailyCard.cardKey));
          expect(opens, 1);
        });
      }

      testWidgets('Ortung nach 1 s: die Karte blitzt nicht auf', (
        tester,
      ) async {
        await indoors(tester);
        await tester.pump(const Duration(seconds: 1));
        expect(daily, findsNothing);
        await locateUser(tester);
        await tester.pump();
        expect(pill, findsOneWidget);
        for (int i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          expect(daily, findsNothing);
        }
        expect(pill, findsOneWidget);
      });

      for (final int seconds in <int>[10, 60]) {
        testWidgets('Ortung nach $seconds s: die Karte bleibt unter dem '
            'Finger stehen', (tester) async {
          await indoors(tester);
          await waitOut(tester);
          expect(daily, findsOneWidget);
          final Rect before = tester.getRect(daily);
          final Element element = tester.element(daily);

          await tester.pump(Duration(seconds: seconds));
          await locateUser(tester);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));

          expect(daily, findsOneWidget);
          expect(pill, findsNothing);
          expect(tester.getRect(daily), before);
          expect(tester.element(daily), same(element));
        });
      }

      testWidgets('auch neben einem Fakt bleibt sie, bis jemand geht', (
        tester,
      ) async {
        await indoors(
          tester,
          points: <MapOverlayPoint>[pointAt('8', 20), pointAt('9', 400)],
        );
        await waitOut(tester);
        await locateUser(tester);
        await tester.pump();
        expect(daily, findsOneWidget);
        expect(collected, isEmpty);

        // 140 m: noch nicht unterwegs. 160 m: jetzt gilt der nächste Fakt.
        await locateUser(tester, metersNorth: 140);
        await tester.pump();
        expect(daily, findsOneWidget);
        await locateUser(tester, metersNorth: 160);
        await tester.pump();
        expect(daily, findsNothing);
        expect(pill, findsOneWidget);
      });

      testWidgets('wer an einem Fakt ankommt, bekommt den Fakt', (
        tester,
      ) async {
        await indoors(tester, points: <MapOverlayPoint>[pointAt('8', 120)]);
        await waitOut(tester);
        await locateUser(tester);
        await tester.pump();
        expect(daily, findsOneWidget);

        // Zu ungenau zum Einsammeln, sonst öffnete sich der Fakt gleich.
        await locateUser(tester, metersNorth: 100, accuracy: 32);
        await tester.pump();
        expect(daily, findsNothing);
        expect(find.byType(FactTeaserCard), findsOneWidget);
      });

      testWidgets('ein angetippter Ballon nimmt ihr den Platz, danach '
          'gilt der nächste Fakt', (tester) async {
        await indoors(tester);
        await waitOut(tester);
        await locateUser(tester);
        await tester.pump();
        expect(daily, findsOneWidget);

        await tap(tester, tapOn('8', 320));
        expect(daily, findsNothing);
        expect(find.byType(FactTeaserCard), findsOneWidget);

        await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
        await tester.pump();
        expect(daily, findsNothing);
        expect(pill, findsOneWidget);
      });

      testWidgets('nach dem Lesen räumt sie den Platz', (tester) async {
        await indoors(tester);
        await waitOut(tester);
        await locateUser(tester);
        await tester.pump();
        expect(daily, findsOneWidget);

        final NavigatorState navigator = tester.state(find.byType(Navigator));
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
          ),
        );
        await tester.pumpAndSettle();
        navigator.pop();
        await tester.pumpAndSettle();
        expect(daily, findsNothing);
        expect(pill, findsOneWidget);
      });

      testWidgets('ein Reiterwechsel gibt den Platz auch frei', (tester) async {
        await indoors(tester);
        await waitOut(tester);
        await locateUser(tester);
        await tester.pump();
        mapVisible.value = false;
        await tester.pump();
        mapVisible.value = true;
        await tester.pump();
        expect(daily, findsNothing);
        expect(pill, findsOneWidget);
      });

      testWidgets('offline ohne Fakten: mit Ortung und ohne', (tester) async {
        final Completer<MapOverlay> never = Completer<MapOverlay>();
        await indoors(tester, overlayGate: never);
        await waitOut(tester);
        expect(daily, findsOneWidget);
        await locateUser(tester);
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));
        expect(daily, findsOneWidget);
      });

      testWidgets('offline mit Ortung sofort: ebenso nach der Wartezeit', (
        tester,
      ) async {
        await ready(
          tester,
          points: const <MapOverlayPoint>[],
          overlayGate: Completer<MapOverlay>(),
        );
        expect(daily, findsNothing);
        await waitOut(tester);
        expect(daily, findsOneWidget);
      });

      testWidgets('über der Frage nach dem Standort steht sie nie', (
        tester,
      ) async {
        await indoors(tester, phase: LocationPhase.primeCard);
        await tester.pump(const Duration(seconds: 30));
        expect(daily, findsNothing);

        // „Erlauben“, das System fragt, danach beginnt die Wartezeit.
        final LocationAccessNotifier access = containerOf(
          tester,
        ).read(locationAccessProvider.notifier);
        access.state = LocationPhase.requesting;
        await tester.pump(const Duration(seconds: 30));
        expect(daily, findsNothing);
        access.state = LocationPhase.active;
        await tester.pump(const Duration(seconds: 2));
        expect(daily, findsNothing);
        await waitOut(tester);
        expect(daily, findsOneWidget);
      });

      testWidgets('aus „später“ wieder zur Frage: sie macht Platz', (
        tester,
      ) async {
        await indoors(tester, phase: LocationPhase.later);
        expect(daily, findsOneWidget);
        containerOf(tester).read(locationAccessProvider.notifier).showCard();
        await tester.pump();
        expect(daily, findsNothing);
      });

      testWidgets('Standort in den Einstellungen erlaubt: sie bleibt', (
        tester,
      ) async {
        await indoors(tester, phase: LocationPhase.denied);
        expect(daily, findsOneWidget);
        containerOf(tester).read(locationAccessProvider.notifier).state =
            LocationPhase.active;
        await tester.pump();
        expect(daily, findsOneWidget);
        await locateUser(tester);
        await tester.pump();
        expect(daily, findsOneWidget);
      });

      testWidgets('heute schon gelesen: sie verweist auf morgen', (
        tester,
      ) async {
        await indoors(
          tester,
          daily: const MapDailyInvite(headline: 'T', answered: true),
        );
        await waitOut(tester);
        expect(daily, findsOneWidget);
        expect(find.text(de.text('daily.card.done')), findsOneWidget);
      });

      for (final (String name, MapDailyInvite off)
          in <(String, MapDailyInvite)>[
            (
              'im Profil aus',
              const MapDailyInvite(headline: 'T', eligible: false),
            ),
            (
              'für heute ausgeblendet',
              const MapDailyInvite(headline: 'T', hiddenToday: true),
            ),
          ]) {
        testWidgets('$name: auch nach der Wartezeit nichts', (tester) async {
          await indoors(tester, daily: off);
          await waitOut(tester);
          expect(daily, findsNothing);
        });
      }

      testWidgets('während Jagd oder Gruppenrunde nichts', (tester) async {
        await indoors(
          tester,
          activeHunt: ActiveHunt.tryFrom(
            stationOrdinal: 1,
            stationCount: 7,
            stationTitle: 'Station 1',
            stationLatitude: 48.1467,
            stationLongitude: 11.5661,
            stations: pendingHuntStations(7),
            startedAt: activeHuntStartedAt,
            difficulty: null,
            duration: HuntDuration.sixty,
          ),
        );
        await waitOut(tester);
        expect(daily, findsNothing);
      });

      testWidgets('während eines Rundgangs nichts', (tester) async {
        await indoors(tester, tourUnderway: true);
        await waitOut(tester);
        expect(daily, findsNothing);
      });
    });

    testWidgets('die Pille öffnet den Fakt, den sie nennt, auch weit draußen '
        '(P121, Fund 17)', (tester) async {
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 900)]);
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(FactCollectOverlay)),
      );
      // Eingeklappt: die Pille verweist auf '8'.
      expect(find.byType(FactNextPill), findsOneWidget);
      expect(container.read(factCardTargetProvider), '8');

      // Weiter als 600 m: vorher kam hier die Geschichte des Tages.
      await tester.tap(find.byType(FactNextPill));
      await tester.pump();
      await tester.pump(MapDailyCard.enterIn);
      expect(find.byType(MapDailyCard), findsNothing);
      expect(find.byType(FactTeaserCard), findsOneWidget);
      expect(container.read(factCardTargetProvider), '8');
    });

    testWidgets('das Kreuz blendet sie für heute aus, mit Vorlesetext', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await ready(tester, points: const <MapOverlayPoint>[]);
      expect(find.bySemanticsLabel(de.text('daily.card.hide')), findsOne);
      expect(
        tester.getSize(find.byKey(MapDailyCard.hideKey)).width,
        // P121, E-621: 48 statt 44, das Kreuz steht, wo es stand.
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.byKey(MapDailyCard.hideKey));
      expect(hides, 1);
      handle.dispose();
    });

    testWidgets('für heute ausgeblendet: nichts', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        daily: const MapDailyInvite(headline: 'T', hiddenToday: true),
      );
      expect(find.byType(MapDailyCard), findsNothing);
    });

    testWidgets('im Profil abgeschaltet: nichts', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        daily: const MapDailyInvite(headline: 'T', eligible: false),
      );
      expect(find.byType(MapDailyCard), findsNothing);
    });

    testWidgets('Feed gescheitert oder kein Heute: nichts', (tester) async {
      await ready(tester, points: const <MapOverlayPoint>[], daily: null);
      expect(find.byType(MapDailyCard), findsNothing);
    });

    testWidgets('ohne Ziel zum Öffnen gibt es keine Karte', (tester) async {
      await ready(tester, points: const <MapOverlayPoint>[], withDaily: false);
      expect(find.byType(MapDailyCard), findsNothing);
    });

    testWidgets('eingeklappte Fakten-Karte geht vor', (tester) async {
      await ready(tester, points: <MapOverlayPoint>[pointAt('8', 320)]);
      expect(find.byType(FactNextPill), findsOneWidget);
      expect(find.byType(MapDailyCard), findsNothing);
    });

    testWidgets('gelesen: Hinweis auf morgen', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        daily: const MapDailyInvite(
          headline: 'Der Titel',
          answered: true,
          cityName: 'Rom',
        ),
      );
      expect(find.text(de.text('daily.card.done')), findsOneWidget);
    });

    testWidgets('Rätselstadt bleibt verdeckt', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        daily: const MapDailyInvite(headline: 'T', hidesCity: true),
      );
      expect(
        find.text(de.text('daily.card.kickerCity').toUpperCase()),
        findsOneWidget,
      );
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('während einer Jagd steht unten nichts', (tester) async {
      await ready(
        tester,
        points: const <MapOverlayPoint>[],
        activeHunt: ActiveHunt.tryFrom(
          stationOrdinal: 1,
          stationCount: 7,
          stationTitle: 'Station 1',
          stationLatitude: 48.1467,
          stationLongitude: 11.5661,
          stations: pendingHuntStations(7),
          startedAt: activeHuntStartedAt,
          difficulty: null,
          duration: HuntDuration.sixty,
        ),
      );
      expect(find.byType(MapDailyCard), findsNothing);
    });
  });

  group('Der Ablauf des Sammelns', () {
    Future<ProviderContainer> readyToCollect(WidgetTester tester) async {
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 200,
          yInScreenPixels: 400,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      return container;
    }

    testWidgets('der Sammel-Rückruf feuert sofort und nicht erst nach 1400 '
        'Millisekunden', (tester) async {
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));
      // **Kein `pump` mit Dauer**: geprüft wird der Zustand unmittelbar nach
      // dem Tipp. Die Buchung darf nicht an der Animation hängen, siehe
      // `FactCollectOverlay.onCollected`.
      await tester.pump();

      expect(collected, <String>['7']);
      expect(opened, isEmpty, reason: 'das Blatt kommt erst nach 1400 ms');
    });

    testWidgets('die Münzen fliegen an der projizierten Lage los', (
      tester,
    ) async {
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));

      expect(find.byType(FactCollectBurst), findsOneWidget);
      // **Die Projektion liefert Gerätepixel, `Positioned` rechnet in
      // logischen.** Der Testrahmen hat den Faktor 3, und genau daran ist
      // diese Zusicherung beim ersten Lauf gescheitert: erwartet war 200/400,
      // gekommen 66,7/133,3. Der Faktor steht hier deshalb ausgeschrieben und
      // nicht als fertige Zahl, sonst prüfte der Test eine Umrechnung, die er
      // selbst voraussetzt. Begründung und Gerätemessung stehen an
      // `FactBalloonOverlay._balloonAt`.
      final double ratio = tester.view.devicePixelRatio;
      expect(ratio, 3, reason: 'der Standard des Testrahmens');
      expect(
        tester.widget<FactCollectBurst>(find.byType(FactCollectBurst)).origin,
        Offset(200 / ratio, 400 / ratio),
      );
      expect(host.projected.single, <MapPosition>[northOf(20)]);
    });

    group('Funkeln beim Sammeln (P44d)', () {
      Future<void> collectWith(WidgetTester tester, {required bool on}) async {
        host.projectionAnswer = <MapScreenPoint?>[
          const MapScreenPoint(
            xInScreenPixels: 200,
            yInScreenPixels: 400,
            isInFrontOfCamera: true,
          ),
        ];
        await pumpOverlay(
          tester,
          container: newContainer(
            points: <MapOverlayPoint>[pointAt('7', 20)],
            facts: <Fact>[factWith(7, 'Alter Peter')],
            sparkle: on,
          ),
        );
        await locateUser(tester);
        await tap(tester, tapOn('7', 20));
      }

      testWidgets('angezogen: funkelt am Ballon', (tester) async {
        await collectWith(tester, on: true);

        expect(find.byType(MapSparkleBurst), findsOneWidget);
        expect(
          tester.widget<MapSparkleBurst>(find.byType(MapSparkleBurst)).origin,
          tester.widget<FactCollectBurst>(find.byType(FactCollectBurst)).origin,
        );
      });

      testWidgets('der goldene Ballon dreht sich dort (P123)', (tester) async {
        await collectWith(tester, on: false);

        final FactCollectSpin spin = tester.widget<FactCollectSpin>(
          find.byType(FactCollectSpin),
        );
        expect(
          spin.origin,
          tester.widget<FactCollectBurst>(find.byType(FactCollectBurst)).origin,
        );
        expect(spin.style.key, 'hist');
      });

      testWidgets('ohne Teil kein Funkeln', (tester) async {
        await collectWith(tester, on: false);

        expect(find.byType(FactCollectBurst), findsOneWidget);
        expect(find.byType(MapSparkleBurst), findsNothing);
      });

      testWidgets('bei „Bewegung reduzieren“ kein Funkeln', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await collectWith(tester, on: true);

        expect(find.byType(MapSparkleBurst), findsNothing);
      });
    });

    testWidgets('die Zahl im Münzflug ist die übergebene', (tester) async {
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('+10'), findsOneWidget);
      // Die 12 der Quelle ist ein gemessener Defekt (E-06, Anzeigehälfte) und
      // wird nicht nachgebaut.
      expect(find.text('+12'), findsNothing);
    });

    testWidgets('eine andere übergebene Zahl steht auch anders da', (
      tester,
    ) async {
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 0,
          yInScreenPixels: 0,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
      );
      await pumpOverlay(tester, container: container, coinAmount: 50);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('+50'), findsOneWidget);
      expect(find.text('+10'), findsNothing);
    });

    testWidgets('nach 1400 Millisekunden ist die Animation weg und das Blatt '
        'offen', (tester) async {
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 1399));

      expect(
        find.byType(FactCollectBurst),
        findsOneWidget,
        reason: 'eine Millisekunde davor läuft die Animation noch',
      );
      expect(opened, isEmpty);

      await tester.pump(const Duration(milliseconds: 1));

      expect(find.byType(FactCollectBurst), findsNothing);
      expect(opened, <String>['7']);
    });

    testWidgets('ein zweiter Tipp während der Animation tut nichts', (
      tester,
    ) async {
      // Die Sperre aus `screen-map.jsx:1474`: `if (collectAnim) return;`.
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));
      await tap(tester, tapOn('7', 20));

      expect(collected, <String>['7']);
      expect(host.projected, hasLength(1));

      await tester.pump(const Duration(milliseconds: 1400));

      expect(opened, <String>['7'], reason: 'nur einmal, nicht zweimal');
    });

    testWidgets('die Sperre greift auch, bevor die Projektion geantwortet '
        'hat', (tester) async {
      // **Das Zeitfenster, das es in der Quelle nicht gibt**, siehe
      // `_collecting`. Dort ist `mapInst.project` synchron; hier liegt
      // zwischen Tipp und Animation ein Umlauf über den Plattformkanal, und
      // ohne eigenes Sperr-Feld wäre die Sperre in dieser Lücke offen.
      host.pendingProjection = Completer<List<MapScreenPoint?>>();
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));
      expect(find.byType(FactCollectBurst), findsNothing);

      await tap(tester, tapOn('7', 20));

      expect(collected, <String>['7']);
      expect(host.projected, hasLength(1));
    });

    testWidgets('nach dem Blatt ist die Sperre wieder offen', (tester) async {
      // In der Quelle hängt sie an `collectAnim`, und das wird in derselben
      // Zeile geleert, in der das Blatt aufgeht.
      await readyToCollect(tester);

      await tap(tester, tapOn('7', 20));
      await tester.pump(const Duration(milliseconds: 1400));
      await tap(tester, tapOn('7', 20));

      // Der zweite Tipp kommt durch. Er sammelt seit P101 nicht noch einmal,
      // sondern öffnet die Akte gleich.
      expect(opened, <String>['7', '7']);
      expect(collected, <String>['7']);
    });

    testWidgets('eine gescheiterte Projektion sammelt trotzdem und fliegt '
        'von 0/0 los', (tester) async {
      // `screen-map.jsx:3059-3067` fängt den Fehler und macht mit `0/0`
      // weiter, statt abzubrechen. Eine Animation an der falschen Stelle ist
      // besser als kein Sammeln, denn das Fakt-Blatt hängt an derselben
      // Handlung.
      host.projectionAnswer = <MapScreenPoint?>[null];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));

      expect(collected, <String>['7']);
      expect(
        tester.widget<FactCollectBurst>(find.byType(FactCollectBurst)).origin,
        Offset.zero,
      );

      await tester.pump(const Duration(milliseconds: 1400));
      expect(opened, <String>['7']);
    });

    testWidgets('ein gespiegelter Punkt zählt wie keiner', (tester) async {
      // `MapScreenPoint.isInFrontOfCamera` ist `false`: die Zahlen sehen
      // gültig aus und liegen geometrisch nirgends. Die Münzen flögen sonst
      // von einer Stelle los, an der nichts steht.
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 700,
          yInScreenPixels: 900,
          isInFrontOfCamera: false,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));

      expect(
        tester.widget<FactCollectBurst>(find.byType(FactCollectBurst)).origin,
        Offset.zero,
      );
    });

    testWidgets('die Fluglängen liegen im Bereich [32, 54)', (tester) async {
      int index = 0;
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 0,
          yInScreenPixels: 0,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 20)],
      );
      await pumpOverlay(
        tester,
        container: container,
        nextDouble: () => (index++ % 10) / 10,
      );
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));

      final List<double> distances = tester
          .widgetList<FactCollectBurstCoin>(find.byType(FactCollectBurstCoin))
          .map((FactCollectBurstCoin coin) => coin.distance)
          .toList();
      expect(distances, hasLength(10));
      for (final double distance in distances) {
        expect(distance, greaterThanOrEqualTo(32));
        expect(distance, lessThan(54));
      }
    });

    testWidgets('sammeln nimmt eine stehende Vorschau weg', (tester) async {
      // `setTeaserFactRef.current?.(null)` vor `triggerCollect` (`:2132`).
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 0,
          yInScreenPixels: 0,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('fern', 900), pointAt('nah', 20)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      await tap(tester, tapOn('fern', 900));
      expect(find.byType(FactTeaserCard), findsOneWidget);

      await tap(tester, tapOn('nah', 20));

      expect(find.byType(FactTeaserCard), findsNothing);
      expect(collected, <String>['nah']);
    });
  });

  group('Ein schon gesammelter Fakt (P101, J86)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);

    Future<void> pumpCollected(
      WidgetTester tester, {
      required double meters,
      AppLanguage language = AppLanguage.de,
    }) async {
      await pumpOverlay(
        tester,
        container: newContainer(
          points: <MapOverlayPoint>[pointAt('7', meters)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
          collectedFacts: const <FactId>[FactId(7)],
          sparkle: true,
          language: language,
        ),
      );
    }

    testWidgets('vor Ort öffnet der Tipp die Akte sofort: nicht noch einmal '
        'gesammelt, keine Münzen, kein Funkeln', (tester) async {
      await pumpCollected(tester, meters: 20);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));

      expect(opened, <String>['7']);
      expect(find.byType(FactCollectBurst), findsNothing);
      expect(find.byType(MapSparkleBurst), findsNothing);
      expect(find.byType(FactTeaserCard), findsNothing);

      // Auch nach der Zeit des Münzflugs nichts weiter.
      await tester.pump(const Duration(seconds: 2));
      expect(collected, isEmpty);
      expect(opened, <String>['7']);
      expect(host.projected, isEmpty);
    });

    testWidgets('der Tipp geht danach wieder', (tester) async {
      await pumpCollected(tester, meters: 20);
      await locateUser(tester);

      await tap(tester, tapOn('7', 20));
      await tap(tester, tapOn('7', 20));

      expect(opened, <String>['7', '7']);
      expect(collected, isEmpty);
    });

    testWidgets('gesperrt heißt nicht fern: auch mit ungenauem GPS und zu '
        'schnell geht die Akte auf', (tester) async {
      // Gesperrt ist allein das Buchen, und zu buchen gibt es nichts mehr.
      // Dieselbe Einteilung wie `FactCollectGate.onSite` in der Akte.
      await pumpCollected(tester, meters: 20);
      await locateUser(tester, accuracy: 32);
      await tap(tester, tapOn('7', 20));
      expect(opened, <String>['7']);

      await locateUser(tester, speed: 6);
      await tap(tester, tapOn('7', 20));
      expect(opened, <String>['7', '7']);
      expect(collected, isEmpty);
    });

    testWidgets('fern und ohne Ortung öffnet er nichts', (tester) async {
      await pumpCollected(tester, meters: 320);
      await tap(tester, tapOn('7', 320));
      expect(opened, isEmpty);
      expect(find.byType(FactTeaserCard), findsOneWidget);

      await locateUser(tester);
      await tap(tester, tapOn('7', 320));
      await tester.pump(const Duration(seconds: 2));
      expect(opened, isEmpty);
      expect(collected, isEmpty);
    });

    for (final (AppLanguage language, String line) in <(AppLanguage, String)>[
      (
        AppLanguage.de,
        'Schon gesammelt. Vor Ort kannst du die Geschichte wieder öffnen.',
      ),
      (
        AppLanguage.en,
        'Already collected. Once you’re there, you can open the story again.',
      ),
    ]) {
      testWidgets('${language.code}: die Karte verspricht keine Münzen und '
          'bietet nach der Ankunft das Öffnen an', (tester) async {
        final AppStrings strings = AppStrings.of(language);
        await pumpCollected(tester, meters: 320, language: language);
        await locateUser(tester);
        await tap(tester, tapOn('7', 320));

        expect(find.text(line), findsOneWidget);
        expect(find.byType(AppCoin), findsNothing);
        expect(
          find.text(
            '320 m · ${strings.text('tour.cta.showWay').toUpperCase()}',
          ),
          findsOneWidget,
        );

        await locateUser(tester, metersNorth: 300);
        expect(find.text(line), findsOneWidget);
        expect(find.text(strings.text('map.nfb.collect')), findsNothing);

        await tester.tap(find.text(strings.text('map.nfb.openFact')));
        await tester.pump();
        expect(opened, <String>['7']);
        expect(collected, isEmpty);
        expect(find.byType(FactTeaserCard), findsNothing);
      });
    }

    testWidgets('ein offener Fakt behält Münzen und „Einsammeln“', (
      tester,
    ) async {
      await pumpOverlay(
        tester,
        container: newContainer(
          points: <MapOverlayPoint>[pointAt('7', 30)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
        ),
      );
      await locateUser(tester);
      await tester.pump();

      expect(find.text('10'), findsOneWidget);
      expect(find.text(de.text('map.nfb.collect')), findsOneWidget);
    });
  });

  group('Der Tipp auf einen lebenden Ballon', () {
    testWidgets('sammelt, obwohl der Punkt nicht mehr nativ liegt', (
      tester,
    ) async {
      // **Das ist der Normalfall des Sammelns und der Grund, warum dieses
      // Widget die Ballon-Überlagerung enthält.** Ein Fakt in Reichweite ist
      // aus der nativen Punktliste heraus (`factOverlayWithout`), `pointTaps`
      // meldet ihn also nicht.
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 100,
          yInScreenPixels: 200,
          isInFrontOfCamera: true,
        ),
      ];
      final ProviderContainer container = newContainer(
        // Der Punkt liegt **nicht** in der Überlagerung, genau wie am Gerät.
        points: <MapOverlayPoint>[],
        proximity: FactProximity(
          points: <FactProximityPoint>[
            FactProximityPoint(
              id: '7',
              position: northOf(20),
              style: factCategoryStylesByKey['hist']!,
              distanceInMeters: 20,
            ),
          ],
        ),
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      await mapComesAlive(tester);

      await tester.tap(find.byType(CustomPaint).last, warnIfMissed: false);
      await tester.pump();

      expect(collected, <String>['7']);

      await tester.pump(const Duration(milliseconds: 1400));
      expect(opened, <String>['7']);
    });

    testWidgets('ohne Rückruf verschluckt die Ballon-Fläche keine Geste', (
      tester,
    ) async {
      // Der Zustand, in dem `FactBalloonOverlay` außerhalb dieses Widgets
      // benutzt wird: dann liegt alles wie bisher in einem `IgnorePointer`.
      //
      // **Mit einem wirklich gezeichneten Ballon**: ohne Kamera und ohne
      // Nachbarschaft gibt der Zeichner ein `SizedBox.shrink()` zurück und
      // kommt am `IgnorePointer` gar nicht vorbei; der Test wäre grün, ohne
      // etwas zu prüfen.
      host.projectionAnswer = <MapScreenPoint?>[
        const MapScreenPoint(
          xInScreenPixels: 300,
          yInScreenPixels: 300,
          isInFrontOfCamera: true,
        ),
      ];
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: newContainer(
            points: <MapOverlayPoint>[],
            proximity: FactProximity(
              points: <FactProximityPoint>[
                FactProximityPoint(
                  id: '7',
                  position: northOf(20),
                  style: factCategoryStylesByKey['hist']!,
                  distanceInMeters: 20,
                ),
              ],
            ),
          ),
          child: const MaterialApp(
            home: Stack(
              fit: StackFit.expand,
              children: <Widget>[FactBalloonOverlay()],
            ),
          ),
        ),
      );
      await mapComesAlive(tester);

      expect(
        find.byType(FactBalloonPainter),
        findsNothing,
        reason: 'der Zeichner steckt in einem CustomPaint, nicht im Baum',
      );
      // **Auf den Zeichner eingeschränkt.** `MaterialApp` bringt selbst
      // `IgnorePointer` mit; eine Suche über den ganzen Baum fand drei und
      // hätte auch dann gepasst, wenn dieser hier fehlte.
      expect(
        find.descendant(
          of: find.byType(FactBalloonOverlay),
          matching: find.byType(IgnorePointer),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((CustomPaint paint) => paint.painter)
            .whereType<FactBalloonPainter>(),
        hasLength(1),
        reason: 'es gibt wirklich einen Ballon, der etwas verschlucken könnte',
      );
    });
  });

  group('Das automatische Sammeln', () {
    // `scanAutoOpenRef`, `screen-map.jsx:1471-1489`. Die Regel selbst hat
    // ihren eigenen Test (`fact_auto_collect_test.dart`); hier steht die
    // Verdrahtung: wer den Scan auslöst, was ihn sperrt, und dass er im
    // selben Sammelvorgang endet wie der Tipp.

    testWidgets('eine Ortung neben einem Fakt sammelt ihn ohne Tipp', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('und öffnet danach dasselbe Blatt wie ein Tipp', (
      tester,
    ) async {
      // Der automatische Weg endet in `_startCollect` und damit im selben
      // Zeitgeber. Wäre es ein zweiter Ablauf, könnte er sich mit dem des
      // Tipps überlagern.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);
      expect(opened, isEmpty);
      await tester.pump(factCollectRevealDelay);

      expect(opened, <String>['7']);
    });

    testWidgets('mit zu ungenauem GPS sammelt nichts von selbst', (
      tester,
    ) async {
      // E2: dieselbe Grenze wie beim Tipp. Ohne sie sähe der Nutzer einen
      // Münzflug, den der Server mit 22023 ablehnt.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester, accuracy: 32);

      expect(collected, isEmpty);
    });

    testWidgets('ein Fakt außerhalb des Radius bleibt liegen', (tester) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 50)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('ohne Ortung sammelt nichts von selbst', (tester) async {
      // Der Fakt liegt **auf** dem Nutzer. Nur die fehlende Ortung hält den
      // Scan auf, wie `if (!pos) return` in `:1472`.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 0)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );

      await pumpOverlay(tester, container: container);

      expect(collected, isEmpty);
    });

    testWidgets('ein schon gesammelter Fakt springt nicht auf', (tester) async {
      // Der Ausschluss aus `:1480`, und der Grund, warum
      // `CollectedFactsStore` vor dieser Mechanik gebaut werden musste: ohne
      // ihn gäbe es das Wort „noch nicht gesammelt" nicht.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        collectedFacts: const <FactId>[FactId(7)],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('eine Kennung, die keine Zahl ist, springt nicht auf', (
      tester,
    ) async {
      // Strenger als der Tipp, und begründet: ein automatisches Sammeln, das
      // niemand vermerken kann, wäre eine Buchung, die die Sammlung nie
      // erreicht.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('keine-zahl', 5)],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('der nächste Fakt gewinnt, nicht der erste in der Liste', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('17', 15), pointAt('3', 2)],
        facts: <Fact>[factWith(17, 'Weiter'), factWith(3, 'Näher')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, <String>['3']);
    });

    testWidgets('eine zweite Ortung sammelt denselben Fakt nicht erneut', (
      tester,
    ) async {
      // **Und hier hängt es allein an der Sitzungsmenge**, nicht an der
      // Sammlung: `onCollected` schreibt in diesem Test nur in eine Liste,
      // der Speicher bleibt leer. Genau so ist es auch am Gerät, wenn der
      // Schreibvorgang ins Leere läuft. Wer die Vormerkung (`_arrivals`)
      // entfernt, bekommt hier zwei Einträge.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);
      // Erst den Ablauf zu Ende laufen lassen, sonst prüfte dieser Test die
      // Animationssperre und nicht die Sitzungsmenge.
      await tester.pump(factCollectRevealDelay);
      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('während der Animation sammelt nichts Zweites von selbst', (
      tester,
    ) async {
      // Die Sperre aus `:1475` (`if (collectAnim) return;`). **Beide Fakten
      // liegen in Reichweite**, der zweite ist nach dem ersten Durchlauf
      // immer noch frisch, und nur die laufende Animation hält ihn auf. Ohne
      // die Sperre stünde unten `['nah', 'mittel']`, also zwei Sammelvorgänge
      // in derselben Sekunde, mit zwei Zeitgebern auf dasselbe Blatt.
      final ProviderContainer container = newContainer(
        // **Zahlen als Kennungen, und das ist kein Zufall.** Ein Punkt mit
        // einer nicht lesbaren Kennung wird vom Scan bewusst übersprungen,
        // siehe den Test darüber; mit 'nah' und 'mittel' war dieser Test rot.
        // Der zweite liegt 40 m weiter: ein Nachbar im Radius des
        // ersten würde mit ihm vorgemerkt (keine Kette), und dann prüfte
        // dieser Test die Vormerkung statt der Sperre.
        points: <MapOverlayPoint>[pointAt('5', 5), pointAt('45', 45)],
        facts: <Fact>[factWith(5, 'Nah'), factWith(45, 'Weiter')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);
      await locateUser(tester);
      expect(collected, <String>['5']);

      // Eine Ortung neben dem zweiten, mitten in der Animation.
      await locateUser(tester, metersNorth: 40);

      expect(collected, <String>['5']);

      // Und danach ist der zweite fällig, damit dieser Test nicht auch dann
      // grün wäre, wenn der Scan gar nichts mehr täte.
      await tester.pump(factCollectRevealDelay);
      await locateUser(tester, metersNorth: 40);

      expect(collected, <String>['5', '45']);
    });

    testWidgets('eine Ortung, die schon vorlag, schaltet beim Entstehen '
        'scharf, ohne zu sammeln', (tester) async {
      // Bis P29 sammelte dieser Fall beim Entstehen. Seit `68566b7` ist er
      // der App-Start neben einem Fakt: kein Aufpoppen, der Fakt ist
      // vorgemerkt. **Dass die Ortung trotzdem gelesen wird**, zeigt der
      // Fakt 45 m weiter: der nächste Fix dort kommt an. Ohne
      // `fireImmediately` am Hörer wäre jener Fix erst der scharfschaltende,
      // und es käme nichts an.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5), pointAt('47', 45)],
        facts: <Fact>[factWith(7, 'Alter Peter'), factWith(47, 'Weiter')],
      );
      container.read<UserLocationState>(userLocationProvider);
      location.emit(
        DevicePosition(
          latitude: user.latitude,
          longitude: user.longitude,
          accuracyInMeters: 10,
          measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await pumpOverlay(tester, container: container);
      expect(collected, isEmpty, reason: 'App-Start, nicht Ankunft');

      await locateUser(tester);
      expect(collected, isEmpty, reason: 'vorgemerkt, auch beim zweiten Fix');

      await locateUser(tester, metersNorth: 40);
      expect(collected, <String>['47']);
    });

    group('solange ein Blatt darüber liegt', () {
      testWidgets('sammelt der Scan nicht', (tester) async {
        // Die Sperre aus `:1474`. Ohne sie sammelte die Karte unter dem
        // offenen Blatt weiter, und wer liest, bekäme alle 1400
        // Millisekunden eine neue Akte vorgesetzt.
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 5)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
        );
        await pumpOverlay(tester, container: container);
        await startFarAway(tester);
        await _pushSheet(tester);

        await locateUser(tester);

        expect(collected, isEmpty);
      });

      testWidgets('nach dem Schließen sucht er nach 600 Millisekunden', (
        tester,
      ) async {
        // `setTimeout(..., 600)` in `:1544`. Der Nutzer steht noch neben dem
        // Fakt, also soll er nicht auf das nächste GPS-Signal warten.
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[pointAt('7', 5)],
          facts: <Fact>[factWith(7, 'Alter Peter')],
        );
        await pumpOverlay(tester, container: container);
        await startFarAway(tester);
        await _pushSheet(tester);
        await locateUser(tester);
        expect(collected, isEmpty);

        await _popSheet(tester);
        expect(
          collected,
          isEmpty,
          reason: 'nicht sofort, die Schließ-Animation soll durchlaufen',
        );
        await tester.pump(factAutoCollectRescanDelay);

        expect(collected, <String>['7']);
      });
    });
  });

  group('Ankunftsregeln (P29, screen-map.jsx:2358-2391)', () {
    // Die Regeln selbst prüft `fact_arrival_test.dart` samt Rändern; hier
    // steht die Verdrahtung: woher die Sperren ihre Werte bekommen und dass
    // das Gedächtnis über mehrere Ortungen lebt.

    List<MapOverlayPoint> oneFact() => <MapOverlayPoint>[pointAt('7', 5)];
    List<Fact> oneFactData() => <Fact>[factWith(7, 'Alter Peter')];

    testWidgets('wer beim Start neben einem Fakt steht, sieht ihn nicht '
        'aufpoppen, auch nicht beim nächsten Fix', (tester) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);

      await locateUser(tester);
      await locateUser(tester);

      expect(collected, isEmpty);
      await tester.pump(factCollectRevealDelay);
      expect(opened, isEmpty);
    });

    testWidgets('wer ankommt, bekommt ihn', (tester) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);

      await startFarAway(tester);
      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('kommen die Fakten nach dem ersten Fix, ist das noch der '
        'Start', (tester) async {
      // Neu im Neubau: die Überlagerung ist ein `FutureProvider`. Schaltete
      // schon der Fix ohne Fakten scharf, poppte der Fakt auf, sobald sie
      // da sind, also doch beim Start.
      final Completer<MapOverlay> gate = Completer<MapOverlay>();
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
        overlayGate: gate,
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);

      gate.complete(MapOverlay(id: factOverlayId, points: oneFact()));
      await tester.pump();
      await tester.pump();
      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('keine Kette am selben Fleck: der Nachbar springt nicht '
        'nach, auch nicht nach dem Blatt oder beim Zittern am Rand', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('5', 5), pointAt('15', 15)],
        facts: <Fact>[factWith(5, 'Nah'), factWith(15, 'Nachbar')],
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);
      await locateUser(tester);
      expect(collected, <String>['5']);
      await tester.pump(factCollectRevealDelay);

      // Blatt auf und zu: der Rescan nach 600 ms findet den Nachbarn nicht.
      await _pushSheet(tester);
      await _popSheet(tester);
      await tester.pump(factAutoCollectRescanDelay);
      await locateUser(tester);
      expect(collected, <String>['5']);

      // Der Nachbar steht bei +15 m. Von -10 m aus sind es 25: außerhalb der
      // 18, aber noch keine 10 m weg. Das ist GPS-Zittern und kein Weggehen.
      await locateUser(tester, metersNorth: -10);
      await locateUser(tester);
      expect(collected, <String>['5']);

      // Antippen sammelt ihn weiterhin.
      await tap(tester, tapOn('15', 15));
      expect(collected, <String>['5', '15']);
    });

    testWidgets('wer weggeht und wiederkommt, kommt wieder an (J9)', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      expect(collected, isEmpty, reason: 'App-Start, nicht Ankunft');

      await locateUser(tester, metersNorth: -300);
      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('das Weggehen zählt auch, während nichts aufspringen darf', (
      tester,
    ) async {
      // Wer mit dem Bus weiterfährt oder unterwegs ins Reisebuch schaut, war
      // trotzdem weg.
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      await locateUser(tester, metersNorth: -300, speed: 9);
      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('ein zu ungenauer Fix ist kein Weggehen', (tester) async {
      // Zwischen 30 und 35 m Genauigkeit: die Ortung kommt an, sagt aber
      // nicht sicher, dass man den Fakt verlassen hat.
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await locateUser(tester);
      await locateUser(tester, metersNorth: -40, accuracy: 33);
      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('nur wenn die Karte der sichtbare Reiter ist', (tester) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      mapVisible.value = false;
      await tester.pump();
      await locateUser(tester);
      expect(collected, isEmpty);

      mapVisible.value = true;
      await tester.pump();
      await locateUser(tester);
      expect(collected, <String>['7']);
    });

    testWidgets('nur wenn die App im Vordergrund ist', (tester) async {
      // Die PWA stoppt die Ortung bei `document.hidden` (`sm:4138-4139`);
      // `geolocator` liefert unter Android weiter, solange der Prozess lebt.
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await locateUser(tester);
      expect(collected, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await locateUser(tester);
      expect(collected, <String>['7']);
    });

    testWidgets('nicht während einer laufenden Jagd', (tester) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
        activeHunt: ActiveHunt.tryFrom(
          stationOrdinal: 1,
          stationCount: 7,
          stationTitle: 'Station 1',
          stationLatitude: 48.1467,
          stationLongitude: 11.5661,
          stations: pendingHuntStations(7),
          startedAt: activeHuntStartedAt,
          difficulty: null,
          duration: HuntDuration.sixty,
        ),
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, isEmpty);
    });

    testWidgets('E-119: eine gespeicherte, nicht fortgesetzte Jagd sperrt '
        'nichts', (tester) async {
      // Am Emulator gesehen (P46): App mitten in der Jagd beendet, neu
      // gestartet. Die Jagd läuft danach nirgends weiter (E-65), die Karte
      // hielt sie aber für laufend: keine Karte unten, kein Aufpoppen, auf
      // Dauer und ohne Hinweis.
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
        storedHunt: ActiveHunt.tryFrom(
          stationOrdinal: 1,
          stationCount: 7,
          stationTitle: 'Station 1',
          stationLatitude: 48.1467,
          stationLongitude: 11.5661,
          stations: pendingHuntStations(7),
          startedAt: activeHuntStartedAt,
          difficulty: null,
          duration: HuntDuration.sixty,
        ),
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester);

      expect(collected, <String>['7']);
    });

    testWidgets('nur im Schritttempo, die Grenze 2 m/s eingeschlossen', (
      tester,
    ) async {
      final ProviderContainer container = newContainer(
        points: oneFact(),
        facts: oneFactData(),
      );
      await pumpOverlay(tester, container: container);
      await startFarAway(tester);

      await locateUser(tester, speed: 2.5);
      expect(collected, isEmpty, reason: 'im Bus nichts aufpoppen lassen');

      // Gesperrt heißt nicht vorgemerkt: wer aussteigt, kommt an.
      await locateUser(tester, speed: 2);
      expect(collected, <String>['7']);
    });

    testWidgets('zu schnell beim Start schaltet nicht scharf', (tester) async {
      // Jede Sperre kehrt vor dem Scharfschalten zurück (`sm:2369` vor
      // `:2387`). Wer im Auto an einem Fakt vorbeifährt, hat damit noch
      // nichts vorgemerkt; der erste Fix zu Fuß ist der Start.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 5), pointAt('47', 45)],
        facts: <Fact>[factWith(7, 'Alter Peter'), factWith(47, 'Weiter')],
      );
      await pumpOverlay(tester, container: container);

      await locateUser(tester, speed: 12);
      await locateUser(tester, metersNorth: 40, speed: 1);
      expect(collected, isEmpty, reason: 'der erste Fix zu Fuß ist der Start');

      await locateUser(tester, speed: 1);
      expect(collected, <String>['7']);
    });
  });
}

/// Legt eine Route über den Kartenbildschirm, wie das Fakt-Blatt es tut.
///
/// `FactRoute` ist eine volle Seite (`app_routes.dart`), also liegt der
/// Kartenbildschirm darunter und ist nicht mehr `isCurrent`. Genau daran
/// hängt die Sperre des Scans, siehe `didChangeDependencies`.
Future<void> _pushSheet(WidgetTester tester) async {
  final BuildContext context = tester.element(find.byType(FactCollectOverlay));
  unawaited(
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const Text('Akte'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Schließt die Route wieder.
Future<void> _popSheet(WidgetTester tester) async {
  Navigator.of(tester.element(find.text('Akte'))).pop();
  await tester.pumpAndSettle();
}

/// Ein Karten-Host ohne Karte, mit einem steuerbaren Punkt-Tipp-Strom.
///
/// **Er muss ein Doppelgänger sein:** der echte bekommt seine Kamera erst aus
/// `onMapCreated`, und das läuft ohne Plattformkanal nie.
class _FakeCollectMapHost implements MapHost {
  final StreamController<MapPosition> _longPresses =
      StreamController<MapPosition>.broadcast();

  @override
  Stream<MapPosition> get longPresses => _longPresses.stream;

  /// Ein langer Druck auf die Karte (P107).
  void pressLong(MapPosition at) => _longPresses.add(at);

  /// Ob die Kamera dem Nutzer folgt; ein Test stellt sie frei.
  @override
  bool followsUser = true;

  /// Die Fläche der Karte; `null`, bis ein Test sie setzt.
  @override
  MapViewport? viewport;

  /// Die abgegebenen Kameraabsichten, in der Reihenfolge des Eingangs.
  final List<MapCameraIntent> submitted = <MapCameraIntent>[];

  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  final StreamController<MapOverlayPointTap> _pointTaps =
      StreamController<MapOverlayPointTap>.broadcast();

  MapCameraView? _camera;

  /// Die Anfragen an die Projektion, in der Reihenfolge des Eingangs.
  final List<List<MapPosition>> projected = <List<MapPosition>>[];

  /// Wenn gesetzt, antwortet die Projektion erst, wenn der Test es sagt.
  Completer<List<MapScreenPoint?>>? pendingProjection;

  /// Was die Projektion liefert, wenn sie sofort antwortet.
  List<MapScreenPoint?>? projectionAnswer;

  @override
  MapCameraView? get camera => _camera;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  final StreamController<void> _freedByUser =
      StreamController<void>.broadcast();

  @override
  Stream<void> get cameraFreedByUser => _freedByUser.stream;

  /// Der Nutzer schiebt die Karte frei, wie `MapCameraHost` es meldet
  /// (P27e). Die Kamera folgt danach nicht mehr.
  void panByUser() {
    followsUser = false;
    _freedByUser.add(null);
  }

  @override
  Stream<MapOverlayGroupTap> get groupTaps => const Stream.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => _pointTaps.stream;

  /// Schreibt mit und stellt die Kamera frei oder zurück, wie
  /// `MapCameraHost._execute` es **synchron** tut. Ohne das sah dieser
  /// Doppelgänger nicht, dass P27b `followsUser` erst nach der
  /// Übersicht-Absicht las und damit immer `false` bekam (P27d).
  @override
  void submitIntent(MapCameraIntent intent) {
    submitted.add(intent);
    if (intent.resumesFollow) {
      followsUser = true;
    }
    if (intent.freesCamera) {
      followsUser = false;
    }
  }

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
    final Completer<List<MapScreenPoint?>>? gate = pendingProjection;
    if (gate != null) {
      return gate.future;
    }
    return Future<List<MapScreenPoint?>>.value(
      projectionAnswer ?? List<MapScreenPoint?>.filled(positions.length, null),
    );
  }

  void tapPoint(MapOverlayPointTap tap) => _pointTaps.add(tap);

  void bind(MapCameraView view) {
    _camera = view;
    _cameras.add(view);
  }

  Future<void> close() {
    // Eine angehaltene Anfrage darf den Test nicht überleben.
    pendingProjection?.complete(const <MapScreenPoint?>[]);
    pendingProjection = null;
    return Future.wait<void>(<Future<void>>[
      _cameras.close(),
      _freedByUser.close(),
      _pointTaps.close(),
      _longPresses.close(),
    ]);
  }
}

/// Eine Sprachwahl, die feststeht.
class _FixedLanguageNotifier extends AppLanguageNotifier {
  _FixedLanguageNotifier(this._language);

  final AppLanguage _language;

  @override
  AppLanguage build() => _language;
}

class _NoProgress implements ProgressRepository {
  const _NoProgress();

  @override
  Future<ProgressSnapshot> read(String userId) async => ProgressSnapshot.zero;
}
