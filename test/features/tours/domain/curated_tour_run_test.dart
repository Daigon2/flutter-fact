import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/tour_seal.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Eine fertige Tour (P170): eigenes Ziel, feste Halte, geschlossene Halte.
void main() {
  const TourGoal goal = TourGoal(
    latitude: 48.14,
    longitude: 11.58,
    name: 'Friedensengel',
  );

  TourRun curated([int count = 3]) => TourRun.start(
    start: center,
    plannedMinutes: 60,
    plannedMeters: 2400,
    factIds: <int>[for (int n = 1; n <= count; n++) 100 + n],
    at: tourStartedAt,
    goal: goal,
    curatedId: 'old-town',
  );

  List<TourStopState> states(TourRun run) => <TourStopState>[
    for (final TourRunStop stop in run.stops) stop.state,
  ];

  test('die Sammlung hakt bei einer fertigen Tour nichts von selbst ab', () {
    final TourRun run = curated();

    final TourRun next = run.apply(
      const TourCollectionSynced(<int>{101, 102, 103}),
      later(1),
    );

    expect(identical(next, run), isTrue);
  });

  test('am Halt gewesen: ein gesammelter Halt ist erreicht', () {
    final TourRun next = curated().apply(const TourStopVisited(102), later(1));

    expect(states(next), <TourStopState>[
      TourStopState.open,
      TourStopState.reached,
      TourStopState.open,
    ]);
    expect(next.lastReachedIndex, 1);
  });

  test('ein Rundgang kennt „am Halt gewesen“ nicht', () {
    final TourRun run = runOf(3);

    expect(
      identical(run.apply(const TourStopVisited(102), later(1)), run),
      isTrue,
    );
  });

  test('alle Halte dran, aber nicht am Ziel: noch auf dem Weg', () {
    TourRun run = curated(1);
    run = run.apply(const TourStopVisited(101), later(1));
    expect(run.phase, TourPhase.returning);

    run = run.apply(const TourLocated(isAtStart: true), later(2));
    expect(run.phase, TourPhase.arrived);
  });

  test('am Ziel vorbei, bevor alle Halte dran waren: noch nicht fertig', () {
    TourRun run = curated(2);
    run = run.apply(const TourLocated(isAtStart: true), later(1));
    expect(run.phase, TourPhase.underway);
    run = run.apply(const TourLocated(isAtStart: false), later(2));
    run = run.apply(const TourStopVisited(101), later(3));
    run = run.apply(const TourStopVisited(102), later(4));

    expect(run.phase, TourPhase.returning);
    expect(run.arrivedAt, isNull);
  });

  test('Ziel und Kennung überstehen das Speichern, die Version bleibt 1', () {
    final Map<String, Object?> payload = SavedTourRun(curated()).toPayload();
    final SavedTour? read = SavedTour.tryFromPayload(payload);

    expect(payload['version'], 1);
    final TourRun run = (read! as SavedTourRun).run;
    expect(run.goal, goal);
    expect(run.curatedId, 'old-town');
    expect(run.stops, curated().stops);
  });

  test('ein Stand ohne die neuen Felder bleibt lesbar und unverändert', () {
    final Map<String, Object?> old = runOf(2).toPayload();
    expect(old.containsKey('goal'), isFalse);
    expect(old.containsKey('curated'), isFalse);

    final TourRun run = TourRun.tryFromPayload(old)!;

    expect(run.goal, isNull);
    expect(run.curatedId, isNull);
  });

  test('ein kaputtes Ziel verwirft den Stand', () {
    final Map<String, Object?> broken = curated().toPayload()
      ..['goal'] = <String, Object?>{'lat': 200, 'lng': 11, 'name': 'x'};

    expect(TourRun.tryFromPayload(broken), isNull);
  });

  group('geschlossen', () {
    bool sealed(
      TourRun run, {
      bool isCollected = false,
      bool isOpened = false,
    }) => isTourStopSealed(
      run,
      102,
      isCollected: isCollected,
      isOpened: isOpened,
    );

    test('ein offener, nicht gesammelter Halt einer fertigen Tour', () {
      expect(sealed(curated()), isTrue);
    });

    test('nicht gesammelt oder geöffnet, erreicht, ausgelassen, beendet', () {
      expect(sealed(curated(), isCollected: true), isFalse);
      expect(sealed(curated(), isOpened: true), isFalse);
      expect(
        sealed(curated().apply(const TourFactCollected(102), later(1))),
        isFalse,
      );
      expect(
        sealed(curated().apply(const TourStopSkipped(102), later(1))),
        isFalse,
      );
      expect(sealed(curated().apply(const TourEnded(), later(1))), isFalse);
    });

    test('ein Rundgang und ein fremder Fakt nie', () {
      expect(sealed(runOf(3)), isFalse);
      expect(
        isTourStopSealed(curated(), 999, isCollected: false, isOpened: false),
        isFalse,
      );
    });
  });
}
