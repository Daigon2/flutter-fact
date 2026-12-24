import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_replacements.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plans.dart';

StationFact _fact(
  int id,
  num north, {
  bool isArchived = false,
  PuzzleFit fit = PuzzleFit.good,
}) => StationFact(
  factId: id,
  place: 'Ort $id',
  point: metersOff(0, north),
  isArchived: isArchived,
  puzzles: <StationPuzzle>[
    StationPuzzle(id: 'raetsel-$id', question: 'Und?', fit: fit),
  ],
);

/// T101: Ersatz für eine rote Station.
void main() {
  final RallyPlan plan = planOf(const <PlanStation>[
    PlanStation(place: FactPlace(1)),
    PlanStation(place: FactPlace(2)),
    PlanStation(place: FactPlace(3)),
  ]);
  final Map<int, StationFact> facts = <int, StationFact>{
    1: _fact(1, 200),
    2: _fact(2, 600, isArchived: true),
    3: _fact(3, 1000),
  };

  List<int> idsFor(
    Iterable<StationFact> candidates, {
    Map<int, StationFact>? known,
    int station = 2,
  }) => <int>[
    for (final StationFact fact in replacementsFor(
      station,
      plan: plan,
      facts: (int id) => (known ?? facts)[id],
      candidates: candidates,
    ))
      fact.factId,
  ];

  test('T101: die drei nächsten, der nächste zuerst', () {
    expect(
      idsFor(<StationFact>[
        _fact(10, 900),
        _fact(11, 650),
        _fact(12, 400),
        _fact(13, 5000),
        _fact(14, 500),
      ]),
      <int>[11, 14, 12],
    );
  });

  test('T101: nichts, was selbst nicht taugt oder schon dabei ist', () {
    expect(
      idsFor(<StationFact>[
        facts[1]!,
        facts[2]!,
        _fact(10, 610, isArchived: true),
        _fact(11, 620, fit: PuzzleFit.missingLanguage),
        _fact(12, 630, fit: PuzzleFit.notForRounds),
        _fact(13, 980),
        _fact(14, 960),
      ]),
      <int>[14],
      reason: '13 läge nur 20 m neben Station 3',
    );
  });

  test('T101: ist der Ort unbekannt, zählt die Station davor', () {
    final Map<int, StationFact> known = <int, StationFact>{
      1: facts[1]!,
      3: facts[3]!,
    };
    final List<StationFact> candidates = <StationFact>[
      _fact(10, 600),
      _fact(11, 300),
    ];
    expect(idsFor(candidates, known: known), <int>[11, 10]);
    expect(
      idsFor(
        <StationFact>[_fact(10, 700), _fact(11, 50)],
        known: <int, StationFact>{2: facts[2]!, 3: facts[3]!},
        station: 1,
      ),
      <int>[11, 10],
      reason: 'vor der ersten steht nur der Treffpunkt',
    );
  });
}
