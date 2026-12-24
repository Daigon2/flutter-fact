/// Was der Planer mit den Stationen macht. Nummern zählen ab 1.
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_suggester.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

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
  /// Person. Eine Frage von FACT gehört zum Ort und wechselt mit ihm. Wo jemand
  /// statt einer Frage etwas geschrieben hat, kommt keine dazu.
  RallyPlan withStationAt(int no, StationFact fact) => withStation(
    no,
    (PlanStation old) => old.copyWith(
      place: FactPlace(fact.factId),
      question: old.question is OwnQuestion || old.isTextOnly
          ? null
          : () => factQuestionAt(fact),
    ),
  );

  /// Station [no] liegt jetzt am selbst gesetzten [place]. Eine Frage von FACT
  /// bleibt bei ihrer Geschichte zurück.
  RallyPlan withStationAtOwn(int no, OwnPlace place) => withStation(
    no,
    (PlanStation old) => old.copyWith(
      place: place,
      question: old.question is FactQuestion ? () => null : null,
    ),
  );

  /// Station [no] nach [change].
  RallyPlan withStation(int no, PlanStation Function(PlanStation old) change) =>
      copyWith(
        stations: <PlanStation>[...stations]
          ..[no - 1] = change(stations[no - 1]),
      );

  /// Mit [fact] als weiterer Station an der Stelle mit dem kleinsten Umweg.
  /// Dazu die Nummer, die sie bekommen hat.
  (RallyPlan, int) withStationAdded(StationFact fact, StationFacts facts) {
    return _inserted(stationAt(fact, puzzleFor(fact)!), fact.point, facts);
  }

  /// Dasselbe mit einem selbst gesetzten [place], noch ohne Frage.
  (RallyPlan, int) withOwnPlaceAdded(OwnPlace place, StationFacts facts) =>
      _inserted(PlanStation(place: place), place.point, facts);

  (RallyPlan, int) _inserted(
    PlanStation station,
    RoundPoint at,
    StationFacts facts,
  ) {
    final int no = bestPlaceFor(at, this, facts);
    return (
      copyWith(stations: <PlanStation>[...stations]..insert(no - 1, station)),
      no,
    );
  }

  /// Dieser Plan mit den vorgeschlagenen Stationen [suggested], in denen alles
  /// Eigene weiterlebt. Ein neuer Vorschlag soll keine Frage kosten, an der
  /// jemand gesessen hat.
  ///
  /// * Der Ort ist noch dabei: Das Eigene steht wieder dort.
  /// * Er liegt im neuen Umkreis: Die Station kommt mit und löst die nächste von
  ///   FACT ab.
  /// * Er liegt zu weit weg: Die Frage zieht zur nächsten Station um. Nur ein
  ///   selbst gesetzter Ort bleibt, wo er ist.
  RallyPlan withSuggested(List<PlanStation> suggested, StationFacts facts) {
    RallyPlan next = copyWith(stations: suggested);
    final double reach =
        <double>[
          for (final PlanStation station in suggested)
            ?pointOfPlace(station.place, facts)?.metersTo(start.point),
        ].fold<double>(0, (double a, double b) => a > b ? a : b) *
        1.2;
    for (final PlanStation own in stations.where((PlanStation s) => s.isOwn)) {
      final int same = next.stations.indexWhere(
        (PlanStation s) => s.place == own.place,
      );
      if (same >= 0) {
        next = next.withStation(same + 1, (_) => own);
        continue;
      }
      final RoundPoint? at = pointOfPlace(own.place, facts);
      final int? nearest = at == null ? null : next._nearestOfFact(at, facts);
      final bool stays =
          at != null &&
          (own.place is OwnPlace || at.metersTo(start.point) <= reach);
      if (!stays) {
        next = next.withStation(
          nearest ?? next._firstOfFact ?? 1,
          (PlanStation old) => own.copyWith(
            place: old.place,
            question: own.question is FactQuestion ? () => old.question : null,
          ),
        );
        continue;
      }
      if (nearest != null) {
        next = next.withoutStation(nearest);
      }
      next = next._inserted(own, at, facts).$1;
    }
    return next;
  }

  int? get _firstOfFact {
    final int i = stations.indexWhere((PlanStation s) => !s.isOwn);
    return i < 0 ? null : i + 1;
  }

  /// Die Station ohne Eigenes, die [at] am nächsten liegt.
  int? _nearestOfFact(RoundPoint at, StationFacts facts) {
    int? best;
    double away = double.infinity;
    for (final (int i, PlanStation station) in stations.indexed) {
      final RoundPoint? there = station.isOwn
          ? null
          : pointOfPlace(station.place, facts);
      if (there != null && there.metersTo(at) < away) {
        away = there.metersTo(at);
        best = i + 1;
      }
    }
    return best;
  }
}

/// Die Frage, die FACT bei [fact] stellt.
PlanQuestion? factQuestionAt(StationFact fact) => switch (puzzleFor(fact)) {
  null => null,
  final String puzzle => FactQuestion(puzzle),
};

/// Siehe Bibliothek.
extension StationWriting on PlanStation {
  /// Statt einer Frage steht hier ein Text.
  bool get isTextOnly => question == null && text.isNotEmpty;
}
