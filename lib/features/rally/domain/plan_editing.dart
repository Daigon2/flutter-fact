/// Was der Planer mit den Stationen macht. Nummern zählen ab 1.
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_suggester.dart';

/// Siehe Bibliothek.
extension PlanEditing on RallyPlan {
  /// Ohne Station [no].
  RallyPlan withoutStation(int no) =>
      copyWith(stations: <PlanStation>[...stations]..removeAt(no - 1));

  /// Station [from] steht danach an Stelle [to].
  RallyPlan withStationMoved(int from, int to) {
    final List<PlanStation> order = <PlanStation>[...stations];
    return copyWith(stations: order..insert(to - 1, order.removeAt(from - 1)));
  }

  /// Station [no] ist jetzt bei [fact].
  ///
  /// Eine eigene Frage und die Texte bleiben stehen, denn sie gehören der
  /// Person. Eine Frage von FACT gehört zum Ort und wechselt mit ihm.
  RallyPlan withStationAt(int no, StationFact fact) {
    final PlanStation old = stations[no - 1];
    final String? puzzle = puzzleFor(fact);
    return copyWith(
      stations: <PlanStation>[...stations]
        ..[no - 1] = PlanStation(
          place: FactPlace(fact.factId),
          question: switch (old.question) {
            final OwnQuestion own => own,
            _ => puzzle == null ? null : FactQuestion(puzzle),
          },
          text: old.text,
          playerNote: old.playerNote,
        ),
    );
  }

  /// Mit [fact] als weiterer Station an der Stelle mit dem kleinsten Umweg.
  /// Dazu die Nummer, die sie bekommen hat.
  (RallyPlan, int) withStationAdded(StationFact fact, StationFacts facts) {
    final int no = bestPlaceFor(fact, this, facts);
    return (
      copyWith(
        stations: <PlanStation>[...stations]
          ..insert(no - 1, stationAt(fact, puzzleFor(fact)!)),
      ),
      no,
    );
  }
}
