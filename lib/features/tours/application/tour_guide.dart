/// Was unterwegs angesteuert wird, und wie weit es ist.
library;

import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So lange gilt eine Ortung unterwegs als frisch.
const Duration tourSignalLostAfter = Duration(seconds: 20);

/// Die Fakten zu den Stopps des laufenden Rundgangs, nach Nummer. Was es nicht
/// mehr gibt, fehlt.
final Provider<Map<int, Fact>> tourRunFactsProvider = Provider<Map<int, Fact>>((
  ref,
) {
  final Set<int> stops = switch (ref.watch(tourOnMapProvider)) {
    TourRunning(:final TourRun run) => <int>{
      for (final TourRunStop stop in run.stops) stop.factId,
    },
    _ => const <int>{},
  };
  return <int, Fact>{
    if (stops.isNotEmpty)
      for (final Fact fact in tourCandidates(
        ref.watch(allFactsProvider).value ?? const <Fact>[],
        collected: const <FactId>{},
      ))
        if (stops.contains(fact.id.value)) fact.id.value: fact,
  };
});

/// Wie weit und wohin. [bearing] ist die Peilung in Grad ab Norden, `null`,
/// wenn jemand praktisch darauf steht. Mit [isStale] ist die Ortung alt.
typedef TourWay = ({double meters, double? bearing, bool isStale});

/// Der Weg von hier nach [target], `null`, solange es nie eine Ortung gab.
TourWay? tourWayTo(MapPosition target, {TourFix? fresh, TourFix? last}) {
  final MapPosition? here = (fresh ?? last)?.position;
  if (here == null) {
    return null;
  }
  final double meters = here.distanceInMetersTo(target);
  return (
    meters: meters,
    bearing: meters < 5 ? null : here.bearingInDegreesTo(target),
    isStale: fresh == null,
  );
}
