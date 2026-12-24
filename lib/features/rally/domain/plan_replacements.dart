import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Welche Fakten Station [station] (ab 1) ersetzen könnten, nächster zuerst.
///
/// In Frage kommt nur, was ein taugliches Rätsel hat, noch nicht im Plan steht
/// und keiner anderen Station zu nahe kommt. Ist auch die Lage des alten Orts
/// unbekannt, zählt der Abstand zur Station davor, sonst zum Treffpunkt.
List<StationFact> replacementsFor(
  int station, {
  required RallyPlan plan,
  required StationFacts facts,
  required Iterable<StationFact> candidates,
  int most = 3,
}) {
  final Set<int> used = <int>{
    for (final PlanStation each in plan.stations)
      if (each.place case FactPlace(:final int factId)) factId,
  };
  final List<RoundPoint?> points = <RoundPoint?>[
    for (final PlanStation each in plan.stations)
      pointOfPlace(each.place, facts),
  ];
  final RoundPoint around =
      points[station - 1] ??
      points.take(station - 1).nonNulls.lastOrNull ??
      plan.start.point;
  final List<RoundPoint> others = <RoundPoint>[
    for (final (int i, RoundPoint? point) in points.indexed)
      if (i != station - 1) ?point,
  ];
  final List<StationFact> fitting = <StationFact>[
    for (final StationFact fact in candidates)
      if (fact.choosable.isNotEmpty &&
          !used.contains(fact.factId) &&
          others.every(
            (RoundPoint other) =>
                other.metersTo(fact.point) >= PlanRules.tooCloseMeters,
          ))
        fact,
  ];
  fitting.sort(
    (StationFact a, StationFact b) =>
        around.metersTo(a.point).compareTo(around.metersTo(b.point)),
  );
  return fitting.take(most).toList();
}
