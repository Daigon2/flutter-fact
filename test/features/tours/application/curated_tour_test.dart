import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/tours/tour_map_harness.dart' show WatchedStore;
import '../tour_fixtures.dart';

/// Der Besitzer des Zustands bei einer fertigen Tour (P170).
void main() {
  // Halte 500 m auseinander, das Ziel 2 km im Norden.
  final List<Fact> facts = <Fact>[
    for (int i = 1; i <= 3; i++) factAt(i, north: i * 500),
  ];
  final MapPosition goalAt = tourStopPosition(factAt(9, north: 2000));
  final TourGoal goal = TourGoal(
    latitude: goalAt.latitude,
    longitude: goalAt.longitude,
    name: 'Friedensengel',
  );

  late WatchedStore device;

  Future<ProviderContainer> open({
    List<Fact>? stories,
    List<int> collected = const <int>[],
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        tourIsOnProvider.overrideWithValue(true),
        tourClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 29)),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(device, account: account),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(<FactId>[
            for (final int id in collected) FactId(id),
          ]),
        ),
        allFactsProvider.overrideWith((ref) async => stories ?? facts),
        tourIsAtStopProvider.overrideWithValue(
          (MapPosition at, double accuracy, MapPosition stop) =>
              at.distanceInMetersTo(stop) < 50,
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(activeTourProvider, (_, _) {});
    await container.read(allFactsProvider.future);
    return container;
  }

  setUp(() => device = WatchedStore());

  bool start(ProviderContainer container, {TourGoal? to}) => container
      .read(activeTourProvider.notifier)
      .startCurated(
        curatedId: 'old-town',
        start: center,
        goal: to ?? goal,
        factIds: <int>[1, 2, 3],
        minutes: 60,
        meters: 2400,
      );

  TourRun runIn(ProviderContainer container) =>
      (container.read(activeTourProvider)! as TourRunning).run;

  void walkTo(ProviderContainer container, double north) => container
      .read(activeTourProvider.notifier)
      .locate(
        tourStopPosition(factAt(9, north: north)),
        accuracyInMeters: 5,
        isWalking: true,
      );

  test('geht ohne Vorschlag los, auch fern vom ersten Halt', () async {
    final ProviderContainer container = await open();

    expect(start(container), isTrue);

    expect(runIn(container).phase, TourPhase.underway);
    expect(runIn(container).nextStopIndex, 0);
  });

  test('läuft schon etwas, passiert nichts', () async {
    final ProviderContainer container = await open();
    container.read(activeTourProvider.notifier)
      ..propose(TourPlan(start: center, minutes: 90, stops: facts))
      ..setOff();

    expect(start(container), isFalse);
    expect(runIn(container).curatedId, isNull);
  });

  test('alle schon gesammelt: die Tour läuft trotzdem', () async {
    final ProviderContainer container = await open(collected: <int>[1, 2, 3]);

    start(container);

    expect(runIn(container).reachedCount, 0);
    walkTo(container, 500);
    expect(runIn(container).reachedCount, 1);
    walkTo(container, 1000);
    walkTo(container, 1500);
    walkTo(container, 2000);
    expect(runIn(container).phase, TourPhase.arrived);
  });

  test('der letzte Halt liegt am Ziel: angekommen ohne weiteren Weg', () async {
    final ProviderContainer container = await open(collected: <int>[1, 2, 3]);
    final MapPosition last = tourStopPosition(facts[2]);
    start(
      container,
      to: TourGoal(
        latitude: last.latitude,
        longitude: last.longitude,
        name: 'Ende',
      ),
    );

    walkTo(container, 500);
    walkTo(container, 1000);
    walkTo(container, 1500);

    expect(runIn(container).phase, TourPhase.arrived);
  });

  test('ein archivierter Halt gilt als weg, die Nummern bleiben', () async {
    final ProviderContainer container = await open(
      stories: <Fact>[
        facts[0],
        factAt(2, north: 1000).copyWith(isArchived: true),
        facts[2],
      ],
    );

    start(container);

    expect(runIn(container).stops, hasLength(3));
    expect(runIn(container).isGone(2), isTrue);
  });

  test('gehen alle Halte verloren, greift hasOnlyLostStops', () async {
    final ProviderContainer container = await open(stories: <Fact>[factAt(99)]);

    start(container);

    expect(runIn(container).hasOnlyLostStops, isTrue);
  });

  test('nach dem Neustart sind Halte, Ziel und Kennung da', () async {
    start(await open());
    await Future<void>.delayed(Duration.zero);

    final ProviderContainer again = await open();
    await Future<void>.delayed(Duration.zero);

    expect(runIn(again).curatedId, 'old-town');
    expect(runIn(again).goal, goal);
    expect(runIn(again).stops.map((TourRunStop s) => s.factId), <int>[1, 2, 3]);
  });

  test('ein Gast meldet sich unterwegs an: die Tour geht mit', () async {
    final StateProviderLike account = StateProviderLike();
    final ProviderContainer container = ProviderContainer(
      overrides: [
        tourAccountProvider.overrideWith((ref) => ref.watch(account.provider)),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(device, account: account),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
      ],
    );
    addTearDown(container.dispose);
    container.listen(activeTourProvider, (_, _) {});
    await container.read(allFactsProvider.future);
    start(container);

    account.signIn(container, 'anna');
    await Future<void>.delayed(Duration.zero);

    expect(runIn(container).curatedId, 'old-town');
    expect(runIn(container).goal, goal);
  });

  test('Ziel gleich Start: angekommen ist man wie beim Rundweg', () async {
    final ProviderContainer container = await open(collected: <int>[1, 2, 3]);
    start(
      container,
      to: TourGoal(
        latitude: center.latitude,
        longitude: center.longitude,
        name: 'Start',
      ),
    );

    walkTo(container, 500);
    walkTo(container, 1000);
    walkTo(container, 1500);
    expect(runIn(container).phase, TourPhase.returning);
    walkTo(container, 0);

    expect(runIn(container).phase, TourPhase.arrived);
  });

  test('auch geschlossene Halte behalten ihre Marke', () async {
    final ProviderContainer container = await open();
    start(container);

    final List<TourMapPoint> points = tourRunPoints(
      runIn(container),
      <int, Fact>{for (final Fact fact in facts) fact.id.value: fact},
    );

    expect(container.read(tourSealedStopsProvider), hasLength(3));
    expect(points.map((TourMapPoint point) => point.id), <String>[
      'start',
      'goal',
      '1',
      '2',
      '3',
    ]);
  });

  group('geschlossene Halte', () {
    test('zu, bis jemand da ist; dort gewesen bleibt offen', () async {
      final ProviderContainer container = await open();
      start(container);
      expect(container.read(tourSealedStopsProvider), <int, int>{
        1: 1,
        2: 2,
        3: 3,
      });

      walkTo(container, 500);
      walkTo(container, 700);

      expect(container.read(tourSealedStopsProvider).keys, <int>[2, 3]);
    });

    test(
      '„Trotzdem lesen“ öffnet den einen, sammelt nicht, rückt nicht vor',
      () async {
        final ProviderContainer container = await open();
        start(container);
        final TourRun before = runIn(container);

        container.read(tourOpenedStopsProvider.notifier).readAnyway(2);

        expect(container.read(tourSealedStopsProvider).keys, <int>[1, 3]);
        expect(identical(runIn(container), before), isTrue);
        expect(container.read(collectedFactsProvider), isEmpty);
      },
    );

    test('ohne laufende fertige Tour ist nichts zu', () async {
      final ProviderContainer container = await open();
      container.read(activeTourProvider.notifier)
        ..propose(TourPlan(start: center, minutes: 90, stops: facts))
        ..setOff();

      expect(container.read(tourSealedStopsProvider), isEmpty);
    });
  });
}

/// Ein Konto, das sich mitten im Test anmeldet.
class StateProviderLike {
  final NotifierProvider<TourTestAccount, String?> provider =
      NotifierProvider<TourTestAccount, String?>(TourTestAccount.new);

  void signIn(ProviderContainer container, String name) =>
      container.read(provider.notifier).set(name);
}

class TourTestAccount extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String name) => state = name;
}
