import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Vom Wunsch zum Vorschlag (RG5 und RG6), die Regeln ohne Oberfläche.
void main() {
  late DateTime now;
  late List<Fact> facts;

  setUp(() {
    now = tourStartedAt;
    facts = referenceFacts(300, 2500, seed: 7);
  });

  TourFix fixAt(double north, {double accuracy = 12, DateTime? at}) => TourFix(
    position: MapPosition(
      latitude: centerLatitude + north / metersPerDegree,
      longitude: centerLongitude,
    ),
    accuracyInMeters: accuracy,
    measuredAt: at ?? now,
  );

  Future<ProviderContainer> open({
    TourFix? fix,
    List<FactId> collected = const <FactId>[],
    City? city,
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourClockProvider.overrideWithValue(() => now),
        _fix.overrideWith(() => _Fix(fix ?? fixAt(0))),
        tourFixProvider.overrideWith((ref) => ref.watch(_fix)),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
        positionCityProvider.overrideWithValue(city),
        currentCityProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(activeTourProvider, (_, _) {})
      ..listen(tourProposalStandProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  TourPlanningNotifier planning(ProviderContainer container) =>
      container.read(tourPlanningProvider.notifier);

  TourPlan plan(ProviderContainer container) =>
      (container.read(activeTourProvider)! as TourProposed).plan;

  TourProposalStand stand(ProviderContainer container) =>
      container.read(tourProposalStandProvider);

  test('B1, B2: der eigene Standort gilt bis 100 m und 60 Sekunden', () {
    expect(fixAt(0, accuracy: 100).canStartAt(now), isTrue);
    expect(fixAt(0, accuracy: 101).canStartAt(now), isFalse);
    expect(fixAt(0).canStartAt(now.add(const Duration(seconds: 60))), isTrue);
    expect(fixAt(0).canStartAt(now.add(const Duration(seconds: 61))), isFalse);
  });

  test('ohne Startpunkt plant niemand', () async {
    final ProviderContainer container = await open(
      fix: fixAt(0, accuracy: 101),
    );
    planning(container).plan();
    expect(container.read(activeTourProvider), isNull);
    expect(container.read(tourPlanningProvider).step, TourStep.wish);
  });

  test('ein Tipp plant 90 Minuten vom eigenen Standort', () async {
    final ProviderContainer container = await open();
    expect(stand(container), TourProposalStand.none);
    planning(container).plan();
    expect(plan(container).minutes, 90);
    expect(plan(container).start.kind, TourStartKind.own);
    expect(plan(container).stops, hasLength(7));
    expect(container.read(tourPlanningProvider).step, TourStep.route);
    expect(stand(container), TourProposalStand.current);
  });

  test('B4: 30 Minuten reichen nicht, 60 schon', () async {
    facts = <Fact>[for (int n = 1; n <= 4; n++) factAt(n, north: 330.0 * n)];
    final ProviderContainer container = await open();
    planning(container)
      ..setMinutes(30)
      ..plan();
    final TooFewStories tooFew = container.read(tourPlanningProvider).tooFew!;
    // Bis zum dritten und zurück: 1980 m Luftlinie und drei Stopps, 56 Minuten.
    expect(tooFew.enoughFromMinutes, 60);
    expect(container.read(activeTourProvider), isNull);

    planning(container)
      ..setMinutes(tooFew.enoughFromMinutes!)
      ..plan();
    expect(plan(container).minutes, tooFew.enoughFromMinutes);
    expect(container.read(tourPlanningProvider).tooFew, isNull);
  });

  test('wer den Wunsch ändert, sieht die alte Absage nicht mehr', () async {
    facts = <Fact>[factAt(1, north: 50)];
    final ProviderContainer container = await open();
    planning(container).plan();
    expect(container.read(tourPlanningProvider).tooFew, isNotNull);
    planning(container).toggleTopic(FactTopic.nature);
    expect(container.read(tourPlanningProvider).tooFew, isNull);
  });

  test('die Zeit bleibt zwischen 30 und 240 Minuten', () async {
    final ProviderContainer container = await open();
    planning(container).setMinutes(20);
    expect(container.read(tourPlanningProvider).minutes, 30);
    planning(container).setMinutes(250);
    expect(container.read(tourPlanningProvider).minutes, 240);
  });

  test('B5: gelaufen und umsortiert, der Vorschlag bleibt', () async {
    final ProviderContainer container = await open();
    planning(container).plan();
    final List<int> before = <int>[
      for (final Fact stop in plan(container).stops) stop.id.value,
    ];
    container.read(_fix.notifier).set(fixAt(150));
    facts = facts.reversed.toList();
    container.invalidate(allFactsProvider);
    await pumpEventQueue();
    expect(<int>[
      for (final Fact stop in plan(container).stops) stop.id.value,
    ], before);
    expect(stand(container), TourProposalStand.current);

    // Weiter weg passt der alte Startpunkt nicht mehr zum Wunsch „hier“.
    container.read(_fix.notifier).set(fixAt(160));
    expect(stand(container), TourProposalStand.outdated);
  });

  test('B14: „Neu planen“ lohnt erst, wenn etwas anders wäre', () async {
    final ProviderContainer container = await open();
    planning(container).plan();
    expect(stand(container), TourProposalStand.current);
    planning(container).remove(plan(container).stops.first.id);
    expect(plan(container).stops, hasLength(6));
    expect(stand(container), TourProposalStand.edited);
    planning(container).plan();
    expect(plan(container).stops, hasLength(7));
    expect(stand(container), TourProposalStand.current);
    planning(container).setMinutes(100);
    expect(stand(container), TourProposalStand.outdated);
    planning(container).setMinutes(90);
    expect(stand(container), TourProposalStand.current);
  });

  test('neue Geschichten ringsum bieten „Neu planen“ an', () async {
    final ProviderContainer container = await open();
    planning(container).plan();
    facts = <Fact>[...facts, factAt(900, north: 40, east: 90, quality: 3)];
    container.invalidate(allFactsProvider);
    await pumpEventQueue();
    expect(stand(container), TourProposalStand.edited);
  });

  test('K11: passt nichts mehr dazu, sagt es ein Satz', () async {
    facts = <Fact>[for (int n = 1; n <= 4; n++) factAt(n, north: 150.0 * n)];
    final ProviderContainer container = await open();
    planning(container)
      ..plan()
      ..addStop();
    expect(plan(container).stops, hasLength(4));
    expect(
      container.read(tourPlanningProvider).notice,
      TourPlanningNotice.nothingFits,
    );
    // Drei Stopps bleiben.
    planning(container)
      ..remove(const FactId(1))
      ..remove(const FactId(2));
    expect(plan(container).stops.toSet(), facts.skip(1).toSet());
    expect(container.read(tourPlanningProvider).notice, isNull);
  });

  test('K12: geänderte Stopps gehen nur auf ein Ja verloren', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..plan()
      ..remove(plan(container).stops.first.id)
      ..back()
      ..setMinutes(120);
    TourPlanning state = container.read(tourPlanningProvider);
    expect(state.asked, isNotNull);
    expect(state.minutes, 90);

    planning(container).declineAsked();
    state = container.read(tourPlanningProvider);
    expect(state.asked, isNull);
    expect(state.minutes, 90);
    expect(plan(container).stops, hasLength(6));

    planning(container)
      ..setMinutes(120)
      ..acceptAsked();
    state = container.read(tourPlanningProvider);
    expect(state.minutes, 120);
    expect(state.step, TourStep.wish);
    expect(plan(container).minutes, 120);
    expect(plan(container).stops, hasLength(10));

    // Danach ist nichts mehr zu verlieren.
    planning(container).setMinutes(60);
    expect(container.read(tourPlanningProvider).asked, isNull);
  });

  test('ein gewählter Ort bleibt, bis jemand anders wählt', () async {
    const TourStart place = TourStart(
      latitude: centerLatitude + 0.004,
      longitude: centerLongitude,
      kind: TourStartKind.search,
    );
    final ProviderContainer container = await open();
    planning(container)
      ..openStart()
      ..choose(place, name: 'Klenzestraße 1');
    expect(container.read(tourPlanningProvider).step, TourStep.wish);
    expect(container.read(tourPlanningProvider).startName, 'Klenzestraße 1');
    planning(container).plan();
    expect(plan(container).start, place);
    planning(container).chooseOwn();
    expect(stand(container), TourProposalStand.outdated);
  });

  test('B10: wer die Wahl abbricht, behält den alten Startpunkt', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..choose(
        const TourStart(
          latitude: 48.14,
          longitude: 11.58,
          kind: TourStartKind.mapPoint,
        ),
      )
      ..openStart()
      ..back();
    final TourPlanning state = container.read(tourPlanningProvider);
    expect(state.step, TourStep.wish);
    expect(state.start!.kind, TourStartKind.mapPoint);
  });

  test('ein gespeicherter Vorschlag bringt seinen Wunsch mit', () async {
    final ProviderContainer container = await open();
    container
        .read(activeTourProvider.notifier)
        .propose(
          TourPlan(
            start: tourStartSpotsForCity(_munich).first.start,
            minutes: 120,
            topics: const <FactTopic>{FactTopic.myth},
            stops: facts.sublist(0, 3),
          ),
        );
    planning(container).open();
    final TourPlanning state = container.read(tourPlanningProvider);
    expect(state.minutes, 120);
    expect(state.topics, <FactTopic>{FactTopic.myth});
    expect(state.start!.spotId, tourStartSpotsForCity(_munich).first.id);
    // Wer einen Vorschlag hat, sieht ihn sofort.
    expect(state.step, TourStep.route);
  });

  group('Startpunkte', () {
    final City munich = City(
      id: const CityId('stadt-1'),
      slug: 'muenchen',
      name: 'München',
      countryCode: 'DE',
      center: const CityPoint(latitude: 48.137, longitude: 11.575),
    );

    Fact beside(TourStartSpot spot, int id, {double north = 0}) =>
        factAt(id).copyWith(
          coordinates: FactCoordinates(
            latitude: spot.start.latitude + north / metersPerDegree,
            longitude: spot.start.longitude,
          ),
        );

    test(
      'B11: mit Geschichten, die meisten zuerst, dann nach Kennung',
      () async {
        final List<TourStartSpot> spots = tourStartSpotsForCity(_munich);
        // Zwei Orte, die weit genug auseinanderliegen.
        final TourStartSpot a = spots.first;
        final TourStartSpot b = spots.firstWhere(
          (TourStartSpot spot) =>
              spot.start.position.distanceInMetersTo(a.start.position) > 2000,
        );
        facts = <Fact>[
          for (int n = 1; n <= 3; n++) beside(a, n),
          for (int n = 4; n <= 6; n++) beside(b, n),
          beside(b, 7, north: 501),
        ];
        final ProviderContainer container = await open(
          city: munich,
          collected: const <FactId>[],
        );
        final List<TourSpotChoice> shown = container
            .read(tourSpotChoicesProvider)
            .where((TourSpotChoice c) => c.spot.id == a.id || c.spot.id == b.id)
            .toList();
        expect(shown.map((TourSpotChoice c) => c.stories), <int>[3, 3]);
        final List<String> ids = <String>[a.id, b.id]..sort();
        expect(shown.map((TourSpotChoice c) => c.spot.id), ids);
        expect(
          container
              .read(tourSpotChoicesProvider)
              .every((TourSpotChoice c) => c.stories > 0),
          isTrue,
        );
      },
    );

    test('Gesammeltes zählt nicht mit', () async {
      final TourStartSpot spot = tourStartSpotsForCity(_munich).first;
      facts = <Fact>[beside(spot, 1)];
      final ProviderContainer container = await open(
        city: munich,
        collected: <FactId>[const FactId(1)],
      );
      expect(container.read(tourSpotChoicesProvider), isEmpty);
    });

    test('ohne Stadt gibt es keine Liste', () async {
      expect((await open()).read(tourSpotChoicesProvider), isEmpty);
    });

    test('B3: die drei nächsten, an denen ein Rundgang möglich ist', () async {
      final List<TourStartSpot> spots = tourStartSpotsForCity(_munich);
      int id = 0;
      facts = <Fact>[
        for (final TourStartSpot spot in spots.skip(1))
          for (int n = 0; n < 3; n++) beside(spot, ++id),
        beside(spots.first, ++id, north: -490),
      ];
      final ProviderContainer container = await open(city: munich);
      final MapPosition from = spots.first.start.position;
      final List<TourSpotChoice> near = container.read(
        tourSpotsNearProvider(spots.first.start),
      );
      expect(near, hasLength(3));
      final List<double> distances = <double>[
        for (final TourSpotChoice c in near)
          c.spot.start.position.distanceInMetersTo(from),
      ];
      expect(distances, [...distances]..sort());
    });
  });
}

const FactCity _munich = FactCity('München');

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
