import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:fact_app/features/tours/presentation/tour_overlay.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/recording_map_host.dart';
import '../fake_tour_walks.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Der Rundgang auf einem erfundenen Telefon: Karte, Ortung, Uhr, Suche und
/// Speicher sind Stellvertreter, alles andere ist echt.
class TourHarness {
  TourHarness({RecordingMapHost? map}) : map = map ?? RecordingMapHost();

  final RecordingMapHost map;
  final InMemoryKeyValueStore device = InMemoryKeyValueStore();
  final TourSearch search = TourSearch();
  DateTime now = tourStartedAt;
  Future<List<Fact>> Function() facts = () async =>
      referenceFacts(300, 2500, seed: 7);
  List<FactId> collected = const <FactId>[];
  TourFix? firstFix;
  TourLocationAccess access = TourLocationAccess.granted;
  City? city = _munich;

  /// Die bestätigten Highlight-Orte. Ohne sie fehlt das Feld.
  List<TourHighlightRecord> highlights = const <TourHighlightRecord>[];

  /// Die Startpunkte vom Server, sonst gelten die mitgelieferten.
  Future<List<TourStartSpot>> Function()? servedSpots;

  /// Wer echte Fußwege kennt, sonst niemand.
  FakeTourWalks? walks;

  /// Die Nadel, solange ihre Karte zu sehen ist.
  MapSpotPicker? pin;

  /// Ob das Blatt offen ist; ein Test macht es mittendrin zu.
  final ValueNotifier<bool> isPlanning = ValueNotifier<bool>(true);

  /// Was die übrige Karte beiträgt.
  TourMapLink Function() link = () => const TourMapLink();

  /// Was der Rundgang nach außen gemeldet hat.
  final List<String> events = <String>[];

  late ProviderContainer container;

  static final City _munich = City(
    id: const CityId('stadt-1'),
    slug: 'muenchen',
    name: 'München',
    countryCode: 'DE',
    center: const CityPoint(latitude: 48.137, longitude: 11.575),
  );

  /// Eine Ortung [north] und [east] Meter neben der Mitte.
  TourFix fixAt(double north, {double east = 0, double accuracy = 12}) {
    final MapPosition at = tourStopPosition(
      factAt(1, north: north, east: east),
    );
    return TourFix(position: at, accuracyInMeters: accuracy, measuredAt: now);
  }

  Future<void> locate(WidgetTester tester, TourFix? fix) async {
    container.read(_fix.notifier).set(fix);
    await tester.pump();
    await tester.pump();
  }

  /// Jemand sammelt [ids], so wie die App es vermerkt.
  void collect(Iterable<FactId> ids) {
    for (final FactId id in ids) {
      unawaited(container.read(collectedFactsProvider.notifier).collect(id));
    }
  }

  TourPlanningNotifier get planning =>
      container.read(tourPlanningProvider.notifier);

  ActiveTourNotifier get tour => container.read(activeTourProvider.notifier);

  ActiveTour? get state => container.read(activeTourProvider);

  Future<void> pump(
    WidgetTester tester, {
    bool isPlanning = true,
    AppLanguage language = AppLanguage.de,
    bool isDark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool stillness = false,
    bool hasSearch = true,
    bool isOpened = true,
    Widget? background,
    Widget pinMap = const SizedBox.expand(),
    ThemeData Function(ThemeData theme)? restyle,
  }) async {
    this.isPlanning.value = isPlanning;
    map.viewport = MapViewport(
      widthInScreenPixels: size.width,
      heightInScreenPixels: size.height,
    );
    final ThemeData theme = isDark ? FactTheme.dark() : FactTheme.light();
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      // Beim Einrichten ist die Leiste weg, unten bleibt der Rand.
      ..padding = FakeViewPadding(
        top: 47 * 3,
        bottom: (isPlanning ? 34 : 83) * 3,
      );
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          mapHostProvider.overrideWithValue(map),
          tourIsOnProvider.overrideWithValue(true),
          tourClockProvider.overrideWithValue(() => now),
          _fix.overrideWith(() => _Fix(firstFix)),
          tourFixProvider.overrideWith((ref) => ref.watch(_fix)),
          tourLocationAccessProvider.overrideWithValue(access),
          activeTourStoreForAccountProvider.overrideWith(
            (ref, String? account) =>
                KeyValueActiveTourStore(device, account: account),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(collected),
          ),
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[
              for (final Fact fact in await facts())
                fact.copyWith(city: const FactCity('München')),
            ],
          ),
          tourHighlightRecordsProvider.overrideWithValue(highlights),
          tourContentRepositoryProvider.overrideWithValue(switch (servedSpots) {
            null => bundledTourContent,
            final spots => _ServedContent(spots),
          }),
          askTourWalkProvider.overrideWithValue(walks?.ask),
          positionCityProvider.overrideWithValue(city),
          currentCityProvider.overrideWithValue(null),
          placeSearchProvider.overrideWithValue(hasSearch ? search : null),
        ],
        child: MaterialApp.router(
          theme: restyle?.call(theme) ?? theme,
          debugShowCheckedModeBanner: false,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: stillness,
            ),
            child: child!,
          ),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (_, _) => Scaffold(
                  extendBody: true,
                  body: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      background ?? const SizedBox.expand(),
                      TourPinLayer(
                        map: (MapSpotPicker picker) {
                          pin = picker;
                          return pinMap;
                        },
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: this.isPlanning,
                        builder: (_, bool isPlanning, _) => TourOverlay(
                          isPlanning: isPlanning,
                          onClose: () => events.add('close'),
                          onShowCities: () => events.add('cities'),
                          attribution: const Text(
                            '© OpenStreetMap',
                            textScaler: TextScaler.noScaling,
                          ),
                          mapTop: 104,
                          onAskLocation: () => events.add('ask'),
                          onPlanAgain: () => events.add('plan'),
                          map: link(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(
      tester.element(find.byType(TourOverlay)),
    );
    await tester.pump();
    if (isPlanning && isOpened) {
      planning.open();
    }
    await tester.pump(const Duration(milliseconds: 500));
  }
}

class _ServedContent implements TourContentRepository {
  const _ServedContent(this._spots);

  final Future<List<TourStartSpot>> Function() _spots;

  @override
  Future<List<TourStartSpot>> startSpots(String citySlug) => _spots();

  @override
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug) async =>
      const <ThemedTourRoute>[];
}

/// Eine Suche, deren Antworten der Test einzeln gibt.
class TourSearch implements PlaceSearch {
  final List<PlaceQuery> asked = <PlaceQuery>[];
  final List<Completer<List<FoundPlace>>> answers =
      <Completer<List<FoundPlace>>>[];

  static FoundPlace place(String name) => FoundPlace(
    name: name,
    detail: '80469 München',
    kind: FoundPlaceKind.street,
    latitude: 48.13,
    longitude: 11.57,
  );

  @override
  PlaceSearchCall find(PlaceQuery query) {
    asked.add(query);
    final Completer<List<FoundPlace>> answer = Completer<List<FoundPlace>>();
    answers.add(answer);
    return _Call(answer.future);
  }
}

class _Call implements PlaceSearchCall {
  _Call(this.places);

  @override
  final Future<List<FoundPlace>> places;

  @override
  void cancel() => places.ignore();
}

final NotifierProvider<_Fix, TourFix?> _fix = NotifierProvider<_Fix, TourFix?>(
  () => _Fix(null),
);

class _Fix extends Notifier<TourFix?> {
  _Fix(this._first);
  final TourFix? _first;
  @override
  TourFix? build() => _first;
  void set(TourFix? fix) => state = fix;
}
