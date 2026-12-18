import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Ablauf der laufenden Jagd, `app.jsx:1473-1540`.
void main() {
  final DateTime start = DateTime(2026, 12, 16, 12);
  HuntRun runOf(int stops) => HuntRun.start(_plan(stops), startedAt: start);
  List<HuntStopStatus> statusOf(HuntRun run) => <HuntStopStatus>[
    for (final HuntRunStop stop in run.stops) stop.status,
  ];

  test('beginnt an der ersten Station, alles offen, keine Coins', () {
    final HuntRun run = runOf(3);
    expect(statusOf(run).toSet(), <HuntStopStatus>{HuntStopStatus.pending});
    expect(run.currentStopIndex, 0);
    expect(run.coinsEarned, 0);
    expect(run.isFinished, isFalse);
    expect(run.duration, isNull);
  });

  test('lösen, verpassen und überspringen rücken weiter', () {
    final HuntRun run = runOf(4)
        .solveStop(0, coins: 10, at: start)
        .missStop(1, at: start)
        .skipStop(2, at: start);
    expect(statusOf(run), <HuntStopStatus>[
      HuntStopStatus.solved,
      HuntStopStatus.missed,
      HuntStopStatus.skipped,
      HuntStopStatus.pending,
    ]);
    expect(run.currentStopIndex, 3);
    expect(run.isFinished, isFalse);
  });

  test('gesucht wird nur dahinter, nie von vorn', () {
    // Station 2 wird erledigt, während 0 und 1 noch offen sind.
    expect(runOf(4).solveStop(2, coins: 0, at: start).currentStopIndex, 3);
  });

  test('nach der letzten bleibt der Zeiger stehen, und die Zeit steht', () {
    final DateTime end = start.add(const Duration(minutes: 42));
    final HuntRun run = runOf(
      2,
    ).solveStop(0, coins: 10, at: start).skipStop(1, at: end);
    expect(run.isFinished, isTrue);
    expect(run.currentStopIndex, 1);
    expect(run.duration, const Duration(minutes: 42));

    // Coins, die erst danach bestätigt werden, zählen mit und ändern die
    // Dauer nicht.
    final HuntRun later = run.addFactCoins(1, 10);
    expect(later.coinsEarned, 20);
    expect(later.duration, const Duration(minutes: 42));
  });

  test('zweimal gemeldet zählt einmal', () {
    final HuntRun once = runOf(2).solveStop(0, coins: 10, at: start);
    final HuntRun twice = once
        .solveStop(0, coins: 10, at: start)
        .missStop(0, at: start);
    expect(twice.coinsEarned, 10);
    expect(twice.stops[0].status, HuntStopStatus.solved);
    expect(twice.currentStopIndex, 1);
  });

  test('Coins eines Fakts landen an seiner Station', () {
    final HuntRun run = runOf(3).addFactCoins(2, 10);
    expect(
      <int>[for (final HuntRunStop stop in run.stops) stop.coinsEarned],
      <int>[0, 10, 0],
    );
    // Ein Fakt aus einer anderen Jagd zählt hier nicht.
    expect(runOf(3).addFactCoins(99, 10).coinsEarned, 0);
  });

  test('ein Weg-Hinweis wird je Station einmal aufgedeckt (D17)', () {
    final HuntRun once = runOf(3).unlockHint(1, 2).unlockHint(1, 0);
    final HuntRun twice = once.unlockHint(1, 2);

    expect(identical(twice, once), isTrue);
    expect(once.stops[1].unlockedHintIndices, <int>[0, 2]);
    expect(once.stops[0].unlockedHintIndices, isEmpty);
    expect(() => once.unlockHint(1, -1), throwsArgumentError);
    expect(() => once.unlockHint(3, 0), throwsRangeError);
  });

  test('das alte Objekt bleibt unverändert, die Liste ist fest', () {
    final HuntRun run = runOf(2);
    run.solveStop(0, coins: 10, at: start);
    expect(run.stops[0].status, HuntStopStatus.pending);
    expect(() => run.stops.add(run.stops.first), throwsUnsupportedError);
  });

  test('die gespeicherte Fassung beschreibt die aktuelle Station', () {
    final HuntPlan plan = _plan(7);
    final ActiveHunt? activeHunt = HuntRun.start(
      plan,
      startedAt: start,
    ).skipStop(0, at: start).skipStop(1, at: start).toActiveHunt();

    expect(activeHunt!.stationOrdinal, 3);
    expect(activeHunt.stationCount, 7);
    expect(activeHunt.stationTitle, plan.stops[2].fact.canonicalTitle);
    expect(activeHunt.stationLatitude, plan.stops[2].position.latitude);
    expect(activeHunt.stationLongitude, plan.stops[2].position.longitude);
    expect(activeHunt.difficulty, plan.difficulty);
    expect(activeHunt.duration, plan.duration);
  });
}

/// Ein [HuntPlan] mit [stopCount] Stationen, für Tests, die nur den
/// Fortschritt eines Laufs prüfen und nicht die Auswahl des Generators.
HuntPlan _plan(
  int stopCount, {
  PuzzleDifficulty difficulty = PuzzleDifficulty.leicht,
  HuntDuration duration = HuntDuration.thirty,
}) {
  return HuntPlan(
    stops: <HuntStop>[
      for (int i = 1; i <= stopCount; i++)
        HuntStop(fact: _fact(i), puzzle: _puzzle(i)),
    ],
    difficulty: difficulty,
    duration: duration,
  );
}

/// Ein Fakt mit Kennung [id] und einer Koordinate, die sich von jeder anderen
/// in [_plan] unterscheidet, damit ein vertauschter Index auffällt.
Fact _fact(int id) => Fact(
  id: FactId(id),
  content: FactText(title: 'Fakt $id'),
  coordinates: FactCoordinates(latitude: 48.0 + id, longitude: 11.0 + id),
  puzzles: <FactPuzzle>[_puzzle(id)],
);

FactPuzzle _puzzle(int factId) => FactPuzzle(
  id: 'p-$factId',
  question: 'Wie viele Löwen bewachen das Tor?',
  type: 'inschrift',
  difficulty: PuzzleDifficulty.leicht,
  confidence: 'curated',
);
