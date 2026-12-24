import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/tour_content_contract.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Woher Startpunkte und Themenrouten kommen, und was aus einer Route wird
/// (RG10, D40).
void main() {
  group('die mitgelieferte Liste, Vertrag:', () {
    tourContentContract(
      open: () async => bundledTourContent,
      citySlug: 'muenchen',
      hasRoutes: false,
    );
  });

  late _FakeContent content;
  late List<Fact> facts;
  setUp(() {
    content = _FakeContent();
    // Alle in Reichweite der erfundenen Mitte.
    facts = <Fact>[for (int n = 1; n <= 6; n++) factAt(n, north: 100.0 * n)];
  });

  Future<ProviderContainer> open({
    List<FactId> collected = const <FactId>[],
    AppLanguage language = AppLanguage.de,
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourContentRepositoryProvider.overrideWithValue(content),
        tourClockProvider.overrideWithValue(() => tourStartedAt),
        tourFixProvider.overrideWithValue(null),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
        positionCityProvider.overrideWithValue(_munich),
        currentCityProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(activeTourProvider, (_, _) {})
      ..listen(tourSpotChoicesProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  List<String> ids(ProviderContainer container) => <String>[
    for (final TourSpotChoice choice in container.read(tourSpotChoicesProvider))
      choice.spot.id,
  ];

  group('Startpunkte', () {
    test('vom Server ersetzen sie die mitgelieferten der Stadt', () async {
      content.spots = <TourStartSpot>[_spot('neu')];
      final ProviderContainer container = await open();
      expect(ids(container), <String>['neu']);
      expect(content.asked, <String>['starts muenchen']);
    });

    test('hat der Server keine, gilt die mitgelieferte Liste', () async {
      final ProviderContainer container = await open();
      expect(ids(container), contains('muc-marienplatz'));
    });

    test('solange er lädt und wenn er ausfällt auch', () async {
      content.waiting = Completer<void>();
      final ProviderContainer container = await open();
      expect(ids(container), contains('muc-marienplatz'));
      content.waiting!.completeError(const TourContentUnavailable('x'));
      await pumpEventQueue();
      expect(ids(container), contains('muc-marienplatz'));
    });

    test('ein Ausfall wird nicht von selbst wiederholt', () async {
      final content = _FakeContent()
        ..waiting = (Completer<void>()
          ..future.ignore()
          ..completeError(const TourContentUnavailable('x')));
      final container = ProviderContainer(
        overrides: [tourContentRepositoryProvider.overrideWithValue(content)],
      );
      addTearDown(container.dispose);
      container
        ..listen(tourStartSpotsProvider('muenchen'), (_, _) {})
        ..listen(themedTourRoutesProvider('muenchen'), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(content.asked, <String>['starts muenchen', 'routes muenchen']);
    });

    test('ein neuer behält seinen Namen auf dem Blatt', () async {
      content.spots = <TourStartSpot>[_spot('neu')];
      final ProviderContainer container = await open(language: AppLanguage.en);
      container
          .read(tourPlanningProvider.notifier)
          .choose(container.read(tourSpotChoicesProvider).single.spot.start);
      expect(container.read(tourPlanningProvider).startName, 'Place neu');
    });
  });

  group('Themenrouten', () {
    ThemedTourRoute route(List<int> factIds, {String startId = 'neu'}) =>
        ThemedTourRoute(
          id: 'bier',
          startId: startId,
          factIds: factIds,
          names: const <String, String>{'de': 'Bier', 'en': 'Beer'},
          descriptions: const <String, String>{'de': 'Text', 'en': 'Text'},
        );
    setUp(() => content.spots = <TourStartSpot>[_spot('neu')]);

    Future<List<ThemedRouteChoice>> choices(ProviderContainer container) async {
      container.listen(themedRouteChoicesProvider, (_, _) {});
      await pumpEventQueue();
      return container.read(themedRouteChoicesProvider);
    }

    List<int> stops(Iterable<Fact> facts) => <int>[
      for (final Fact fact in facts) fact.id.value,
    ];

    test('niemand fragt danach, bevor sie jemand zeigt', () async {
      final ProviderContainer container = await open();
      expect(content.asked, <String>['starts muenchen']);
      await choices(container);
      expect(content.asked.last, 'routes muenchen');
    });

    test('die Stopps kommen in der Reihenfolge der Redaktion', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[5, 1, 3]),
      ];
      final ThemedRouteChoice choice = (await choices(await open())).single;
      expect(stops(choice.stops), <int>[5, 1, 3]);
      expect(choice.start, content.spots.single.start);
      expect(choice.collected, 0);
      expect(choice.isKnown, isFalse);
    });

    test('R2: gesammelte fallen weg, bleibt keiner, ist sie bekannt', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[5, 1, 3]),
        route(<int>[1, 2, 5]),
      ];
      final List<ThemedRouteChoice> found = await choices(
        await open(collected: const <FactId>[FactId(5), FactId(1), FactId(3)]),
      );
      expect(found.first.stops, isEmpty);
      expect(found.first.collected, 3);
      expect(found.first.isKnown, isTrue);
      expect(stops(found.last.stops), <int>[2]);
      expect(found.last.isKnown, isFalse);
    });

    test('ein Fakt, den die App nicht kennt, fehlt nur', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[1, 99, 2]),
      ];
      final ThemedRouteChoice choice = (await choices(await open())).single;
      expect(stops(choice.stops), <int>[1, 2]);
      expect(choice.collected, 0);
    });

    test('ohne ihren Startpunkt oder einen Stopp gibt es sie nicht', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[1, 2, 3], startId: 'weg'),
        route(<int>[97, 98, 99]),
      ];
      expect(await choices(await open()), isEmpty);
    });

    test('fällt der Server aus, gibt es keine und keinen Fehler', () async {
      final ProviderContainer container = await open();
      content.waiting = Completer<void>()
        ..future.ignore()
        ..completeError(const TourContentUnavailable('x'));
      expect(await choices(container), isEmpty);
    });

    test('wer sie nimmt, sieht sie als Vorschlag und kann losgehen', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[5, 1, 3]),
      ];
      final ProviderContainer container = await open(
        collected: const <FactId>[FactId(1)],
      );
      final ThemedRouteChoice choice = (await choices(container)).single;
      final TourPlanningNotifier planning = container.read(
        tourPlanningProvider.notifier,
      )..toggleTopic(FactTopic.myth);

      planning.takeRoute(choice);
      final TourPlan plan =
          (container.read(activeTourProvider)! as TourProposed).plan;
      expect(stops(plan.stops), <int>[5, 3], reason: 'die Reihenfolge bleibt');
      expect(plan.start, choice.start);
      expect(plan.topics, isEmpty);
      // Auf den nächsten Zehner, damit der Regler die Zeit zeigen kann.
      expect(plan.minutes % tourMinutesStep, 0);
      expect(plan.minutes, greaterThanOrEqualTo(plan.totalMinutes));
      final TourPlanning state = container.read(tourPlanningProvider);
      expect(state.step, TourStep.route);
      expect(state.minutes, plan.minutes);
      expect(state.start, choice.start);
      expect(state.startName, 'Ort neu');

      // K12: ein anderer Wunsch würfe die Route weg, darum fragt das Blatt.
      planning.setMinutes(120);
      expect(container.read(tourPlanningProvider).asked, isNotNull);
      planning
        ..declineAsked()
        ..setOff();
      final ActiveTour? tour = container.read(activeTourProvider);
      expect((tour! as TourRunning).run.stops, hasLength(2));
    });

    test('eine lange Route bleibt im Regler', () async {
      facts = <Fact>[for (int n = 1; n <= 20; n++) factAt(n, north: 900.0 * n)];
      content.routes = <ThemedTourRoute>[
        route(<int>[for (int n = 1; n <= 20; n++) n]),
      ];
      final ProviderContainer container = await open();
      container
          .read(tourPlanningProvider.notifier)
          .takeRoute((await choices(container)).single);
      expect(container.read(tourPlanningProvider).minutes, tourLongestMinutes);
    });

    test('eine bekannte Route schlägt nichts vor', () async {
      content.routes = <ThemedTourRoute>[
        route(<int>[1, 2, 3]),
      ];
      final ProviderContainer container = await open(
        collected: const <FactId>[FactId(1), FactId(2), FactId(3)],
      );
      final ThemedRouteChoice choice = (await choices(container)).single;
      container.read(tourPlanningProvider.notifier).takeRoute(choice);
      expect(container.read(activeTourProvider), isNull);
      expect(container.read(tourPlanningProvider).step, TourStep.wish);
    });
  });
}

const City _munich = City(
  id: CityId('stadt-1'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{},
  countryCode: 'DE',
  center: null,
);

TourStartSpot _spot(String id) => TourStartSpot(
  id: id,
  emoji: '📍',
  names: <String, String>{'de': 'Ort $id', 'en': 'Place $id'},
  latitude: centerLatitude,
  longitude: centerLongitude,
);

class _FakeContent implements TourContentRepository {
  List<TourStartSpot> spots = const <TourStartSpot>[];
  List<ThemedTourRoute> routes = const <ThemedTourRoute>[];
  Completer<void>? waiting;
  final List<String> asked = <String>[];

  @override
  Future<List<TourStartSpot>> startSpots(String citySlug) async {
    asked.add('starts $citySlug');
    await waiting?.future;
    return spots;
  }

  @override
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug) async {
    asked.add('routes $citySlug');
    await waiting?.future;
    return routes;
  }
}
