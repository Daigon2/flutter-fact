import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/app/tours/tours_on_main_map.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../features/tours/tour_fixtures.dart';
import '../../support/fake_location.dart';
import '../../support/fake_walking_routes.dart';
import '../../support/recording_map_host.dart';

/// Die echte Kartenseite mit dem echten Rundgang darüber. Stellvertreter sind
/// nur Kartenfläche, Ortung, Speicher und Fakten.
class TourMapHarness {
  final RecordingMapHost map = RecordingMapHost();
  final StreamingFakeLocationService gps = StreamingFakeLocationService();
  final FakeLocationPermissionService permission =
      FakeLocationPermissionService();
  final WatchedStore device = WatchedStore();
  DateTime now = DateTime.utc(2026, 12, 23, 12);
  List<Fact> facts = referenceFacts(300, 2500, seed: 7);
  List<City> cities = <City>[
    City(
      id: const CityId('stadt-1'),
      slug: 'muenchen',
      name: 'München',
      countryCode: 'DE',
      center: const CityPoint(
        latitude: centerLatitude,
        longitude: centerLongitude,
      ),
    ),
  ];
  bool isOn = true;
  bool isHunting = false;

  final FakeWalkingRoutes routes = FakeWalkingRoutes();

  /// Der Knopf zur Geschichte des Tages, oder keiner.
  VoidCallback? onOpenDaily;

  /// Was heute eingeladen wird.
  MapDailyInvite? daily;

  /// Was der Kreis der Tagesgeschichte schon gesagt hat.
  MapDailySpeechStore speech = InMemoryMapDailySpeechStore();

  /// Was die App noch neben die Karte legt.
  List<Widget> extras = const <Widget>[];

  /// Was der Server zum Sammeln sagt. Ohne ihn sammelt ein Gast.
  CollectFactService? server;

  /// Der Hinweis auf den Kiosk.
  Widget? nudge;

  /// Was ein Test zusätzlich einsetzt.
  List<Override> more = <Override>[];

  /// Welche Akten aufgingen.
  final List<int> opened = <int>[];

  late ProviderContainer container;

  /// Lässt die Bilder der Karte zeichnen, bis [isDone] stimmt.
  Future<void> paintUntil(WidgetTester tester, bool Function() isDone) async {
    for (int i = 0; i < 400 && !isDone(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  TourPlanningNotifier get planning =>
      container.read(tourPlanningProvider.notifier);

  ActiveTourNotifier get tour => container.read(activeTourProvider.notifier);

  /// So lange fährt das Blatt herein oder hinaus.
  Future<void> settleSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  void select(MapMode mode) =>
      container.read(mapModeProvider.notifier).select(mode);

  /// Geht mit einem Rundgang über [stops] los, der in der Mitte beginnt.
  Future<void> setOff(WidgetTester tester, List<Fact> stops) async {
    tour
      ..propose(TourPlan(start: center, minutes: 90, stops: stops))
      ..setOff();
    await tester.pump();
    await tester.pump();
  }

  /// Tippt auf den Ballon von [fact].
  Future<void> tapBalloon(WidgetTester tester, Fact fact) async {
    map.tap(
      MapOverlayPointTap(
        overlayId: factOverlayId,
        pointId: '${fact.id.value}',
        position: tourStopPosition(fact),
      ),
    );
    for (int frame = 0; frame < 4; frame++) {
      await tester.pump();
      // In keinem einzigen Bild zwei Karten übereinander.
      expect(
        find.byType(TourWalkCard).evaluate().length +
            find.byType(FactTeaserCard).evaluate().length,
        lessThanOrEqualTo(1),
      );
    }
  }

  /// Wartet, bis eine Akte aufgegangen sein kann.
  Future<void> waitForFile(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 3));

  /// Eine Ortung [north] und [east] Meter neben der Mitte.
  Future<void> walkTo(
    WidgetTester tester,
    double north, {
    double east = 0,
    double accuracy = 5,
  }) async {
    final MapPosition at = tourStopPosition(
      factAt(1, north: north, east: east),
    );
    gps.emit(
      DevicePosition(
        latitude: at.latitude,
        longitude: at.longitude,
        accuracyInMeters: accuracy,
        measuredAtUtc: now,
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 47 * 3, bottom: 83 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...toursOverrides(),
          ...more,
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (isOn) NewFeature.walkingTour,
          }),
          huntRunningProvider.overrideWith((ref) => ref.watch(huntSwitch)),
          huntSwitch.overrideWith(() => HuntSwitch(isHunting)),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          mapHostProvider.overrideWithValue(map),
          locationServiceProvider.overrideWithValue(gps),
          locationPermissionServiceProvider.overrideWithValue(permission),
          tourClockProvider.overrideWithValue(() => now),
          activeTourStoreForAccountProvider.overrideWith(
            (ref, String? account) =>
                KeyValueActiveTourStore(device, account: account),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
          walkingRoutesProvider.overrideWithValue(routes),
          if (server case final CollectFactService server)
            collectFactServiceProvider.overrideWithValue(server),
          mapDailyInviteProvider.overrideWith((ref) => daily),
          mapDailySpeechStoreProvider.overrideWithValue(speech),
          mapDailyClockProvider.overrideWithValue(() => now),
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[
              for (final Fact fact in facts)
                fact.copyWith(city: const FactCity('München')),
            ],
          ),
          citiesProvider.overrideWith((ref) async => cities),
          cityPositionProvider.overrideWith((ref) {
            final DevicePosition? fix = ref.watch(
              userLocationProvider.select((UserLocationState it) => it.fix),
            );
            return fix == null
                ? null
                : CityPoint(latitude: fix.latitude, longitude: fix.longitude);
          }),
          mapOrientationStoreProvider.overrideWithValue(
            InMemoryMapOrientationStore(MapOrientation.north),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          // Wie in der App: darüber messen sich die Teile der Karte.
          builder: (_, Widget? child) => AnchorScope(child: child!),
          home: Scaffold(
            extendBody: true,
            body: Stack(
              children: <Widget>[
                MapPage(
                  mapSurface: const SizedBox.expand(),
                  onOpenFact: opened.add,
                  onOpenDaily: onOpenDaily,
                  nudge: nudge,
                  tourPin: const TourPinOnMainMap(),
                  tourOverlay: const ToursOnMainMap(),
                ),
                ...extras,
              ],
            ),
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.byType(MapPage)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Ob eine Jagd läuft; ein Test startet sie mittendrin.
final NotifierProvider<HuntSwitch, bool> huntSwitch =
    NotifierProvider<HuntSwitch, bool>(() => HuntSwitch(false));

class HuntSwitch extends Notifier<bool> {
  HuntSwitch(this._first);
  final bool _first;
  @override
  bool build() => _first;
  void set({required bool isRunning}) => state = isRunning;
}

/// Merkt sich, welche Schlüssel gelesen wurden.
class WatchedStore implements KeyValueStore {
  final InMemoryKeyValueStore _inner = InMemoryKeyValueStore();
  final List<String> read = <String>[];

  @override
  bool? readBool(String key) {
    read.add(key);
    return _inner.readBool(key);
  }

  @override
  String? readString(String key) {
    read.add(key);
    return _inner.readString(key);
  }

  @override
  Future<void> writeBool(String key, bool value) =>
      _inner.writeBool(key, value);

  @override
  Future<void> writeString(String key, String value) =>
      _inner.writeString(key, value);

  @override
  Future<void> remove(String key) => _inner.remove(key);
}
