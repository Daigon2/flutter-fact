import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_editing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plans.dart';

StationFact _fact(int id, num east, num north) => StationFact(
  factId: id,
  place: 'Ort $id',
  point: metersOff(east, north),
  puzzles: <StationPuzzle>[
    StationPuzzle(id: 'krypta$id', question: 'Was steht in der Krypta?'),
    StationPuzzle(id: 'p$id', question: 'Was hält der Löwe?'),
  ],
);

void main() {
  final Map<int, StationFact> facts = <int, StationFact>{
    1: _fact(1, 0, 400),
    2: _fact(2, 400, 0),
    3: _fact(3, 0, -400),
    9: _fact(9, 230, 230),
  };
  final RallyPlan plan = planOf(<PlanStation>[
    for (int id = 1; id <= 3; id++)
      PlanStation(place: FactPlace(id), question: FactQuestion('p$id')),
  ]);
  List<int> order(RallyPlan plan) => <int>[
    for (final PlanStation station in plan.stations)
      (station.place as FactPlace).factId,
  ];

  test('entfernen und verschieben', () {
    expect(order(plan.withoutStation(2)), <int>[1, 3]);
    expect(order(plan.withStationMoved(1, 3)), <int>[2, 3, 1]);
    expect(order(plan.withStationMoved(3, 2)), <int>[1, 3, 2]);
  });

  test('dazunehmen an der Stelle mit dem kleinsten Umweg', () {
    final (RallyPlan more, int no) = plan.withStationAdded(
      facts[9]!,
      (int id) => facts[id],
    );
    expect(no, 2);
    expect(order(more), <int>[1, 9, 2, 3]);
    // Lieber keine Frage, für die man Eintritt zahlt.
    expect(more.stations[1].question, const FactQuestion('p9'));
  });

  test('Ein anderer Ort bringt seine Frage mit, eine eigene bleibt', () {
    expect(
      plan.withStationAt(2, facts[9]!).stations[1],
      const PlanStation(place: FactPlace(9), question: FactQuestion('p9')),
    );
    final RallyPlan own = planOf(const <PlanStation>[
      PlanStation(place: FactPlace(1), question: simpleQuestion, text: 'Hoch!'),
    ]);
    final PlanStation moved = own.withStationAt(1, facts[9]!).stations.single;
    expect(moved.question, simpleQuestion);
    expect(moved.text, 'Hoch!');
  });
}
