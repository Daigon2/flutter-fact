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

  test('Wer statt einer Frage etwas schrieb, bekommt beim Tauschen keine', () {
    final RallyPlan written = plan.withStation(
      2,
      (PlanStation old) => old.copyWith(question: () => null, text: 'Pause!'),
    );
    final PlanStation moved = written.withStationAt(2, facts[9]!).stations[1];
    expect(moved.place, const FactPlace(9));
    expect(moved.question, isNull);
    expect(moved.text, 'Pause!');
  });

  group('Ein selbst gesetzter Ort', () {
    final OwnPlace bench = OwnPlace(metersOff(230, 230), name: 'Unsere Bank');

    test('kommt an der Stelle mit dem kleinsten Umweg dazu, ohne Frage', () {
      final (RallyPlan more, int no) = plan.withOwnPlaceAdded(
        bench,
        (int id) => facts[id],
      );
      expect(no, 2);
      expect(more.stations[1], PlanStation(place: bench));
    });

    test('lässt die Frage von FACT zurück, die eigene nicht', () {
      final RallyPlan moved = plan
          .withStation(1, (PlanStation old) => old.copyWith(text: 'Hoch!'))
          .withStationAtOwn(1, bench);
      expect(moved.stations.first, PlanStation(place: bench, text: 'Hoch!'));
      final RallyPlan own = plan
          .withStation(
            1,
            (PlanStation old) => old.copyWith(question: () => simpleQuestion),
          )
          .withStationAtOwn(1, bench);
      expect(own.stations.first.question, simpleQuestion);
    });
  });

  group('Ein neuer Vorschlag kostet nichts Eigenes', () {
    PlanStation fact(int id) =>
        PlanStation(place: FactPlace(id), question: FactQuestion('p$id'));
    StationFact? find(int id) => facts[id];

    test('derselbe Ort behält seine eigene Frage', () {
      final RallyPlan own = plan.withStation(
        2,
        (PlanStation old) => old.copyWith(question: () => simpleQuestion),
      );
      final RallyPlan next = own.withSuggested(<PlanStation>[
        fact(9),
        fact(2),
        fact(3),
      ], find);
      expect(order(next), <int>[9, 2, 3]);
      expect(next.stations[1].question, simpleQuestion);
    });

    test('Ein Ort im Umkreis kommt mit und löst den nächsten ab', () {
      final RallyPlan own = plan.withStation(
        2,
        (PlanStation old) => old.copyWith(question: () => simpleQuestion),
      );
      final RallyPlan next = own.withSuggested(<PlanStation>[
        fact(1),
        fact(9),
        fact(3),
      ], find);
      expect(next.stations, hasLength(3));
      expect(order(next), <int>[1, 2, 3]);
      expect(next.stations[1].question, simpleQuestion);
    });

    test('Liegt er zu weit weg, zieht die Frage um', () {
      facts[8] = _fact(8, 9000, 0);
      final RallyPlan own = planOf(<PlanStation>[
        const PlanStation(
          place: FactPlace(8),
          question: simpleQuestion,
          playerNote: 'Weiter!',
        ),
      ]);
      final RallyPlan next = own.withSuggested(<PlanStation>[
        fact(1),
        fact(2),
      ], find);
      expect(order(next), <int>[1, 2]);
      expect(next.stations[1].question, simpleQuestion);
      expect(next.stations[1].playerNote, 'Weiter!');
      expect(next.stations[0], fact(1));
    });
  });
}
