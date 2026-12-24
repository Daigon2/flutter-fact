import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plans.dart';

/// Acht Orte im Kreis um den Treffpunkt: für jede Zahl von Teams fair.
final List<RoundPoint> _ring = ring(250, 8);

/// Fakt 1 und 2 liegen dort, wo Station 3 des guten Plans steht, Fakt 3 bei
/// Station 5.
final Map<int, StationFact> _facts = <int, StationFact>{
  1: StationFact(
    factId: 1,
    place: 'Dom',
    point: _ring[2],
    puzzles: const <StationPuzzle>[
      StationPuzzle(id: 'gut', question: 'Wie viele Tore?'),
      StationPuzzle(
        id: 'nur-deutsch',
        question: 'Wer steht hier?',
        fit: PuzzleFit.missingLanguage,
      ),
      StationPuzzle(
        id: 'schaetzen',
        question: 'Wie hoch?',
        fit: PuzzleFit.notForRounds,
      ),
      StationPuzzle(id: 'turm', question: 'Wie viele Stufen hat der Turm?'),
      StationPuzzle(id: 'innen', question: 'Was glänzt?', hint: 'Im Inneren.'),
    ],
  ),
  2: StationFact(
    factId: 2,
    place: 'Altes Tor',
    point: _ring[2],
    isArchived: true,
    puzzles: const <StationPuzzle>[
      StationPuzzle(id: 'alt', question: 'Welche Farbe?'),
    ],
  ),
  3: StationFact(
    factId: 3,
    place: 'Brunnen',
    point: _ring[4],
    puzzles: const <StationPuzzle>[
      StationPuzzle(id: 'gut', question: 'Wie viele Tore?'),
    ],
  ),
};

/// Acht Stationen, eine Schätzfrage, Zeit genug: nichts zu melden.
RallyPlan _good({
  String title = 'Samstag mit Lea',
  Map<int, PlanStation> changed = const <int, PlanStation>{},
  int teams = PlanRules.defaultTeams,
  Duration? limit = const Duration(minutes: 90),
  OwnPlace start = const OwnPlace(planStart, name: 'Marienplatz'),
  OwnPlace? finish,
}) => RallyPlan(
  cityId: planOf(const <PlanStation>[]).cityId,
  languageCode: 'de',
  start: start,
  finish: finish,
  title: title,
  stations: <PlanStation>[
    for (final (int i, RoundPoint point) in _ring.indexed)
      changed[i + 1] ??
          ownStation(
            point,
            question: i == 7 ? estimateQuestion : simpleQuestion,
          ),
  ],
  settings: PlanSettings(teamCount: teams, limit: limit),
);

List<PlanIssue> _issuesOf(RallyPlan plan) =>
    RallyPlanCheck(plan, (int id) => _facts[id]).issues;

/// Station 3 mit dieser eigenen Lösung.
RallyPlan _withSolution(OwnSolution solution, {String question = 'Und?'}) =>
    _good(
      changed: <int, PlanStation>{
        3: ownStation(
          _ring[2],
          question: OwnQuestion(question: question, solution: solution),
        ),
      },
    );

/// Station 3 an Fakt [factId] mit Rätsel [puzzleId].
RallyPlan _withPuzzle(String puzzleId, {int factId = 1}) => _good(
  changed: <int, PlanStation>{
    3: PlanStation(place: FactPlace(factId), question: FactQuestion(puzzleId)),
  },
);

RallyPlan _with(int no, PlanStation station) =>
    _good(changed: <int, PlanStation>{no: station});

PlanIssue _at3(PlanIssueKind kind, {PlanField? field, int? other}) =>
    PlanIssue(kind, station: 3, field: field, otherStation: other);

String _long(int length) => 'a' * length;

/// T99: jede Meldung einmal, und nur sie.
void main() {
  test('T99: der gute Plan ist wirklich gut', () {
    final RallyPlanCheck check = RallyPlanCheck(_good(), (_) => null);
    expect(check.issues, isEmpty);
    expect(check.isPlayable, isTrue);
    expect(check.isSavable, isTrue);
    expect(_issuesOf(_withPuzzle('gut')), isEmpty);
  });

  final Map<String, (RallyPlan, PlanIssue)>
  cases = <String, (RallyPlan, PlanIssue)>{
    'ohne Titel': (
      _good(title: '  '),
      const PlanIssue(PlanIssueKind.titleMissing),
    ),
    'Titel nur aus Zeichen': (
      _good(title: '!!!'),
      const PlanIssue(PlanIssueKind.titleUnreadable),
    ),
    'Titel mit 61 Zeichen': (
      _good(title: _long(61)),
      const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.title),
    ),
    'Name des Treffpunkts mit 61': (
      _good(start: OwnPlace(planStart, name: _long(61))),
      const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.start),
    ),
    'Name des Ziels mit 61': (
      _good(finish: OwnPlace(planStart, name: _long(61))),
      const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.finish),
    ),
    'archivierter Fakt': (
      _withPuzzle('alt', factId: 2),
      _at3(PlanIssueKind.factGone),
    ),
    'gelöschter Fakt': (
      _withPuzzle('alt', factId: 99),
      _at3(PlanIssueKind.factGone),
    ),
    'verschwundenes Rätsel': (
      _withPuzzle('weg'),
      _at3(PlanIssueKind.puzzleGone),
    ),
    'Rätsel ohne Englisch': (
      _withPuzzle('nur-deutsch'),
      _at3(PlanIssueKind.puzzleNotTranslated),
    ),
    'Schätzfrage von FACT': (
      _withPuzzle('schaetzen'),
      _at3(PlanIssueKind.puzzleNotForRounds),
    ),
    'T173: dasselbe Rätsel zweimal': (
      _good(
        changed: const <int, PlanStation>{
          3: PlanStation(place: FactPlace(1), question: FactQuestion('gut')),
          5: PlanStation(place: FactPlace(3), question: FactQuestion('gut')),
        },
      ),
      const PlanIssue(
        PlanIssueKind.puzzleRepeated,
        station: 5,
        otherStation: 3,
      ),
    ),
    'leere Frage': (
      _withSolution(const TextSolution(<String>['ja']), question: ' '),
      _at3(PlanIssueKind.questionMissing),
    ),
    'keine richtige Antwort': (
      _withSolution(const ChoiceSolution(<String>['rot', 'blau'])),
      _at3(PlanIssueKind.correctChoiceMissing),
    ),
    'richtige Antwort gelöscht': (
      _withSolution(const ChoiceSolution(<String>['rot', 'blau'], correct: 2)),
      _at3(PlanIssueKind.correctChoiceMissing),
    ),
    'nur eine Antwort': (
      _withSolution(const ChoiceSolution(<String>['rot'], correct: 0)),
      _at3(PlanIssueKind.choiceMissing),
    ),
    'eine leere Antwort': (
      _withSolution(
        const ChoiceSolution(<String>['rot', ' ', 'blau'], correct: 0),
      ),
      _at3(PlanIssueKind.choiceMissing),
    ),
    'sieben Antworten': (
      _withSolution(
        const ChoiceSolution(<String>[
          '1',
          '2',
          '3',
          '4',
          '5',
          '6',
          '7',
        ], correct: 0),
      ),
      _at3(PlanIssueKind.tooManyChoices),
    ),
    'doppelte Antworten': (
      _withSolution(
        const ChoiceSolution(<String>['Löwe', 'Bär', ' löwe '], correct: 0),
      ),
      _at3(PlanIssueKind.choiceRepeated),
    ),
    'Antwort mit 81 Zeichen': (
      _withSolution(ChoiceSolution(<String>['a', _long(81)], correct: 0)),
      _at3(PlanIssueKind.textTooLong, field: PlanField.answer),
    ),
    'Zahl fehlt': (
      _withSolution(const NumberSolution(null)),
      _at3(PlanIssueKind.numberMissing),
    ),
    'Schätzwert fehlt': (
      _withSolution(const EstimateSolution(null)),
      _at3(PlanIssueKind.numberMissing),
    ),
    'Schätzwert über einer Milliarde': (
      _withSolution(
        const EstimateSolution(PlanNumber.thousandths(1000000000001)),
      ),
      _at3(PlanIssueKind.numberOutOfRange),
    ),
    'negativer Spielraum': (
      _withSolution(
        const NumberSolution(
          PlanNumber.whole(5),
          tolerance: PlanNumber.whole(-1),
        ),
      ),
      _at3(PlanIssueKind.numberOutOfRange),
    ),
    'keine Antwort gilt': (
      _withSolution(const TextSolution(<String>['', '?'])),
      _at3(PlanIssueKind.answerMissing),
    ),
    'elf Schreibweisen': (
      _withSolution(TextSolution(<String>[for (int i = 0; i < 11; i++) '$i'])),
      _at3(PlanIssueKind.tooManyAnswers),
    ),
    'weder Frage noch Text': (
      _with(3, ownStation(_ring[2], question: null)),
      _at3(PlanIssueKind.nothingToDo),
    ),
    'eigener Ort ohne Namen': (
      _with(3, ownStation(_ring[2], name: ' ')),
      _at3(PlanIssueKind.placeNameMissing),
    ),
    'eigener Ort mit 61 Zeichen': (
      _with(3, ownStation(_ring[2], name: _long(61))),
      _at3(PlanIssueKind.textTooLong, field: PlanField.placeName),
    ),
    'Text mit 501 Zeichen': (
      _with(3, ownStation(_ring[2], text: _long(501))),
      _at3(PlanIssueKind.textTooLong, field: PlanField.text),
    ),
    'Nachricht mit 301 Zeichen': (
      _with(3, ownStation(_ring[2], playerNote: _long(301))),
      _at3(PlanIssueKind.textTooLong, field: PlanField.playerNote),
    ),
    for (final (PlanField field, OwnQuestion question)
        in <(PlanField, OwnQuestion)>[
          (
            PlanField.question,
            OwnQuestion(
              question: _long(301),
              solution: simpleQuestion.solution,
            ),
          ),
          (
            PlanField.hint,
            OwnQuestion(
              question: 'Und?',
              hint: _long(201),
              solution: simpleQuestion.solution,
            ),
          ),
          (
            PlanField.explanation,
            OwnQuestion(
              question: 'Und?',
              explanation: _long(501),
              solution: simpleQuestion.solution,
            ),
          ),
        ])
      'zu lang: ${field.name}': (
        _with(3, ownStation(_ring[2], question: question)),
        _at3(PlanIssueKind.textTooLong, field: field),
      ),
    'zwei Stationen fast am selben Fleck': (
      _with(
        3,
        ownStation(RoundPoint(_ring[1].latitude + 0.00026, _ring[1].longitude)),
      ),
      _at3(PlanIssueKind.tooClose, other: 2),
    ),
    'eigene Frage zum Turm': (
      _withSolution(
        const TextSolution(<String>['ja']),
        question: 'Kommt man auf den Turm? Zählt die Stufen am Turm.',
      ),
      _at3(PlanIssueKind.mayNeedEntry),
    ),
    'Rätsel zum Turm': (_withPuzzle('turm'), _at3(PlanIssueKind.mayNeedEntry)),
    'Hinweis nach innen': (
      _withPuzzle('innen'),
      _at3(PlanIssueKind.mayNeedEntry),
    ),
    'große Zahl ohne Spielraum': (
      _withSolution(const NumberSolution(PlanNumber.whole(21))),
      _at3(PlanIssueKind.toleranceMissing),
    ),
    'keine Schätzfrage': (
      _with(8, ownStation(_ring[7])),
      const PlanIssue(PlanIssueKind.noEstimate),
    ),
  };

  for (final MapEntry<String, (RallyPlan, PlanIssue)>(
        key: String title,
        value: (RallyPlan plan, PlanIssue issue),
      )
      in cases.entries) {
    test('T99: $title', () => expect(_issuesOf(plan), <PlanIssue>[issue]));
  }

  group('T99: der ganze Weg,', () {
    List<PlanIssue> of(
      List<RoundPoint> points, {
      int teams = 2,
      Duration? limit,
      RoundPoint? finish,
    }) => RallyPlanCheck(
      planOf(
        <PlanStation>[
          for (final (int i, RoundPoint point) in points.indexed)
            ownStation(
              point,
              question: i == 0 ? estimateQuestion : simpleQuestion,
            ),
        ],
        teams: teams,
        limit: limit,
        finish: finish,
      ),
      (_) => null,
    ).issues;

    test('keine Station', () {
      expect(of(const <RoundPoint>[]), const <PlanIssue>[
        PlanIssue(PlanIssueKind.noStations),
      ]);
    });

    test('zwei sind wenige, drei nicht mehr', () {
      expect(of(ring(200, 2)), const <PlanIssue>[
        PlanIssue(PlanIssueKind.fewStations),
      ]);
      expect(of(ring(200, 3)), isEmpty);
    });

    test('30 gehen, 31 sind zu viele', () {
      const Duration limit = Duration(minutes: 360);
      expect(of(ring(250, 30), limit: limit), isEmpty);
      expect(of(ring(250, 31), limit: limit), const <PlanIssue>[
        PlanIssue(PlanIssueKind.tooManyStations),
      ]);
    });

    test('mehr Teams als Stationen', () {
      expect(of(ring(200, 3), teams: 3), isEmpty);
      expect(of(ring(200, 3), teams: 4), const <PlanIssue>[
        PlanIssue(PlanIssueKind.moreTeamsThanStations),
      ]);
    });

    test('ungleiche Wege bei dieser Zahl von Teams', () {
      expect(of(line(200, 300, 6)), const <PlanIssue>[
        PlanIssue(
          PlanIssueKind.unfairRoutes,
          teamCounts: <int>[2, 3, 4, 5, 6, 7, 8],
        ),
      ]);
    });

    test('ungleiche Wege nur bei anderen', () {
      expect(of(line(190, 100, 3), teams: 3), const <PlanIssue>[
        PlanIssue(PlanIssueKind.unfairForOthers, teamCounts: <int>[2]),
      ]);
    });

    test('T177: das Limit reicht genau, eine Viertelstunde weniger nicht', () {
      // Der Prototyp warnt schon bei 75: Er zählt den Rückweg mit.
      expect(of(ring(350, 8), limit: const Duration(minutes: 75)), isEmpty);
      expect(
        of(ring(350, 8), limit: const Duration(minutes: 60)),
        const <PlanIssue>[
          PlanIssue(PlanIssueKind.overTimeLimit, time: Duration(minutes: 75)),
        ],
      );
    });

    test('T177: das zweite Team schafft es nicht', () {
      // Der Prototyp schweigt: Er rechnet nur die Reihenfolge von Team 1.
      expect(
        of(line(200, 300, 6), limit: const Duration(minutes: 90)).last,
        const PlanIssue(
          PlanIssueKind.overTimeLimit,
          time: Duration(minutes: 98),
        ),
      );
    });

    test('genau 150 Minuten sind nicht lang, 151 schon', () {
      // 30 Stationen mal 4 Minuten, dazu 2.000 m Weg bis zum Ziel.
      List<PlanIssue> long(double first, {Duration? limit}) => of(
        line(first, 50, 30),
        finish: metersOff(0, first + 29 * 50),
        limit: limit,
      ).where((PlanIssue i) => i.kind == PlanIssueKind.longTour).toList();
      const double first = 2000 / 1.3 - 29 * 50;
      expect(long(first), isEmpty);
      expect(long(first + 60), const <PlanIssue>[
        PlanIssue(PlanIssueKind.longTour, time: Duration(minutes: 151)),
      ]);
      expect(
        long(first + 60, limit: const Duration(minutes: 360)),
        isEmpty,
        reason: 'mit Zeitlimit gilt das',
      );
    });
  });

  group('T99: gerade noch erlaubt,', () {
    final Map<String, RallyPlan> fine = <String, RallyPlan>{
      '60 Zeichen im Titel': _good(title: _long(60)),
      'zwei Antworten': _withSolution(
        const ChoiceSolution(<String>['rot', 'blau'], correct: 1),
      ),
      'sechs Antworten': _withSolution(
        const ChoiceSolution(<String>[
          '1',
          '2',
          '3',
          '4',
          '5',
          '6',
        ], correct: 5),
      ),
      'zehn Schreibweisen': _withSolution(
        TextSolution(<String>[for (int i = 0; i < 10; i++) '$i']),
      ),
      'eine Milliarde': _withSolution(
        const EstimateSolution(PlanNumber.whole(1000000000)),
      ),
      'zwanzig ohne Spielraum': _withSolution(
        const NumberSolution(PlanNumber.whole(20)),
      ),
      'große Zahl mit Spielraum': _withSolution(
        const NumberSolution(
          PlanNumber.whole(128),
          tolerance: PlanNumber.whole(5),
        ),
      ),
      'eine Jahreszahl': _withSolution(
        const NumberSolution(PlanNumber.whole(1158)),
      ),
      'eine Frage nach dem Jahr': _withSolution(
        const NumberSolution(PlanNumber.whole(800)),
        question: 'In welchem Jahr?',
      ),
      'Station nur mit Text': _with(
        3,
        ownStation(_ring[2], question: null, text: 'Schaut nach oben.'),
      ),
      '31 m auseinander': _with(
        3,
        ownStation(RoundPoint(_ring[1].latitude + 0.00028, _ring[1].longitude)),
      ),
    };
    for (final MapEntry<String, RallyPlan>(:String key, :RallyPlan value)
        in fine.entries) {
      test(key, () {
        final List<PlanIssue> issues = _issuesOf(value);
        // Verschiebt man eine Station, werden die Wege ungleich. Darum geht es
        // hier nicht.
        expect(
          issues.where(
            (PlanIssue i) => i.kind != PlanIssueKind.unfairForOthers,
          ),
          isEmpty,
        );
      });
    }
  });

  test('ein Fehler verhindert das Anlegen, nicht das Speichern', () {
    final RallyPlanCheck unfinished = RallyPlanCheck(
      _good(title: ''),
      (_) => null,
    );
    expect(unfinished.isPlayable, isFalse);
    expect(unfinished.isSavable, isTrue);

    final RallyPlanCheck tooMuch = RallyPlanCheck(
      _good(title: _long(61)),
      (_) => null,
    );
    expect(tooMuch.isPlayable, isFalse);
    expect(tooMuch.isSavable, isFalse);

    final RallyPlanCheck unusual = RallyPlanCheck(
      _with(8, ownStation(_ring[7])),
      (_) => null,
    );
    expect(unusual.isPlayable, isTrue);
  });

  test('Fehler, Hinweis und Info wie im Prototyp', () {
    List<PlanIssueKind> at(PlanIssueLevel level) => PlanIssueKind.values
        .where((PlanIssueKind k) => k.level == level)
        .toList();
    expect(at(PlanIssueLevel.warning), <PlanIssueKind>[
      PlanIssueKind.fewStations,
      PlanIssueKind.nothingToDo,
      PlanIssueKind.placeNameMissing,
      PlanIssueKind.tooClose,
      PlanIssueKind.mayNeedEntry,
      PlanIssueKind.toleranceMissing,
      PlanIssueKind.noEstimate,
      PlanIssueKind.moreTeamsThanStations,
      PlanIssueKind.unfairRoutes,
      PlanIssueKind.overTimeLimit,
    ]);
    expect(at(PlanIssueLevel.info), <PlanIssueKind>[
      PlanIssueKind.unfairForOthers,
      PlanIssueKind.longTour,
    ]);
  });
}
