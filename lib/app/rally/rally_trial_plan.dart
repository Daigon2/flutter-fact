/// Der Beispielplan des Probebetriebs: Er zeigt alles, was eine geplante Rallye
/// kann, ohne dass man vorher etwas schreiben muss.
library;

import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Was im Beispielplan nicht von FACT ist.
typedef TrialWords = ({
  String title,
  String estimate,
  String question,
  String words,
  String note,
});

/// Die Station mit der Schätzfrage.
const int trialEstimateStation = 2;

const int _ownStation = 4;
const int _wordsStation = 5;
const int _stations = 6;

/// Ein fertiger Plan aus [puzzles]: in der Stadt mit den meisten Rätseln von
/// Ort zu Ort, immer zum nächsten. Dazu eine Schätzfrage fürs Finale, eine
/// eigene Frage, eine Station ohne Frage und eine Nachricht. `null` ohne genug
/// Orte.
RallyPlan? trialPlanOf(
  Iterable<RallyPuzzle> puzzles, {
  required String languageCode,
  required TrialWords words,
}) {
  final Map<CityId, List<RallyPuzzle>> cities = <CityId, List<RallyPuzzle>>{};
  final Set<int> facts = <int>{};
  for (final RallyPuzzle puzzle in puzzles) {
    if (puzzle.isEligible(<String>[languageCode]) && facts.add(puzzle.factId)) {
      (cities[puzzle.cityId] ??= <RallyPuzzle>[]).add(puzzle);
    }
  }
  if (cities.isEmpty) {
    return null;
  }
  final List<RallyPuzzle> left = cities.values.reduce(
    (List<RallyPuzzle> a, List<RallyPuzzle> b) => b.length > a.length ? b : a,
  );
  if (left.length < _stations) {
    return null;
  }
  // In die Mitte der Liste, dort liegen nach Kennung meist bekannte Orte.
  final List<RallyPuzzle> route = <RallyPuzzle>[
    left.removeAt(left.length ~/ 2),
  ];
  while (route.length < _stations) {
    final RoundPoint here = route.last.point;
    final RallyPuzzle next = left.reduce(
      (RallyPuzzle a, RallyPuzzle b) =>
          here.metersTo(b.point) < here.metersTo(a.point) ? b : a,
    );
    left.remove(next);
    route.add(next);
  }
  return RallyPlan(
    cityId: route.first.cityId,
    languageCode: languageCode,
    title: words.title,
    start: OwnPlace(
      route.first.point,
      name: route.first.texts[languageCode]!.place,
    ),
    stations: <PlanStation>[
      for (final (int i, RallyPuzzle puzzle) in route.indexed)
        PlanStation(
          place: FactPlace(puzzle.factId),
          question: switch (i + 1) {
            trialEstimateStation => OwnQuestion(
              question: words.estimate,
              solution: const EstimateSolution(PlanNumber.whole(8430)),
            ),
            _ownStation => OwnQuestion(
              question: words.question,
              solution: const TextSolution(<String>['FACT']),
            ),
            _wordsStation => null,
            _ => FactQuestion(puzzle.puzzleId),
          },
          text: i + 1 == _wordsStation ? words.words : '',
          playerNote: i == 0 ? words.note : '',
        ),
    ],
    // Mit Zeitlimit, sonst ließe sich das Verlängern nicht ausprobieren.
    settings: const PlanSettings(limit: Duration(minutes: 60)),
  );
}
