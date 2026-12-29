/// Was der Rundgang für die übrige Karte bedeutet.
///
/// Andere Features fragen nur hier. Ohne Schalter antwortet alles mit „kein
/// Rundgang“, und niemand liest den gespeicherten Stand (A1).
library;

import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/tour_seal.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob der Rundgang auf die Karte darf. `lib/app/tours/` verbindet ihn mit dem
/// Schalter `walking-tour` und hält ihn während einer Schnitzeljagd zurück:
/// Liegt beides gespeichert da, wartet der Rundgang (N6).
final Provider<bool> tourIsOnProvider = Provider<bool>((ref) => false);

/// Vorschlag oder Rundgang, solange er auf die Karte darf.
final Provider<ActiveTour?> tourOnMapProvider = Provider<ActiveTour?>(
  (ref) => ref.watch(tourIsOnProvider) ? ref.watch(activeTourProvider) : null,
);

/// Ob gerade ein Rundgang läuft, auf Fakten wartet oder sein Ergebnis zeigt.
/// Dann gehört ihm die Karte unten.
final Provider<bool> tourUnderwayProvider = Provider<bool>(
  (ref) => switch (ref.watch(tourOnMapProvider)) {
    TourRunning() || TourWaiting(saved: SavedTourRun()) => true,
    TourWaiting() || TourProposed() || null => false,
  },
);

/// Ob jemand gerade unterwegs ist, auch auf dem Rückweg. Anders als bei
/// [tourUnderwayProvider] zählt ein Ergebnis nicht mehr.
final Provider<bool> tourIsWalkingProvider = Provider<bool>(
  (ref) => switch (ref.watch(tourOnMapProvider)) {
    TourRunning(:final TourRun run) ||
    TourWaiting(
      saved: SavedTourRun(:final TourRun run),
    ) => run.phase != TourPhase.ended,
    _ => false,
  },
);

/// Ob das Ergebnis eines beendeten Rundgangs zu sehen ist.
final Provider<bool> tourResultIsShownProvider = Provider<bool>(
  (ref) => ref.watch(tourUnderwayProvider) && !ref.watch(tourIsWalkingProvider),
);

/// Ob ein Vorschlag bereitliegt. Am Umschalter wird daraus ein Punkt.
final Provider<bool> tourIsReadyProvider = Provider<bool>(
  (ref) => ref.watch(tourOnMapProvider) is TourProposed,
);

/// Welche Fakten ein laufender Rundgang noch ansteuert.
///
/// [due] ist der Stopp, der dran ist, [open] sind alle offenen samt [due].
/// Ausgelassene fehlen, sie zählen wie jeder andere Fakt.
typedef TourTargets = ({int? due, Set<int> open});

/// Siehe [TourTargets]. Ohne laufenden Rundgang sind beide leer.
final Provider<TourTargets> tourTargetsProvider = Provider<TourTargets>((ref) {
  if (ref.watch(tourOnMapProvider) case TourRunning(
    :final TourRun run,
  ) when run.phase == TourPhase.underway) {
    return (
      due: run.stops[run.nextStopIndex!].factId,
      open: <int>{
        for (final TourRunStop stop in run.stops)
          if (stop.state == TourStopState.open) stop.factId,
      },
    );
  }
  return (due: null, open: const <int>{});
});

/// Der echte Fußweg über alle Stopps, wenn er bekannt und gerade zu sehen ist
/// (P142): in der Übersicht, bei den Stopps und unterwegs zum nächsten Stopp.
/// Bei der Zeitfrage gilt die Schätzung.
///
/// Solange es ihn gibt, nennt die Karte seinen Dienst.
final Provider<TourWalk?> tourWalkOnMapProvider = Provider<TourWalk?>((ref) {
  switch (ref.watch(tourOnMapProvider)) {
    case TourRunning(:final TourRun run) when run.phase == TourPhase.underway:
      final TourPlan? curated = ref.watch(tourCuratedPlanProvider);
      return curated != null
          ? ref.watch(tourWalksProvider).of(curated)
          : ref.watch(tourWalksProvider).between(run.start, <int>[
              for (final TourRunStop stop in run.stops) stop.factId,
            ]);
    case TourProposed(:final TourPlan plan)
        when ref.watch(tourSheetOpenProvider):
      final TourPlanning wish = ref.watch(tourPlanningProvider);
      return wish.draft == null &&
              (wish.step == TourStep.overview || wish.step == TourStep.stops)
          ? ref.watch(tourWalksProvider).of(plan)
          : null;
    case _:
      return null;
  }
});

/// Der Weg einer laufenden fertigen Tour, wie ihn die Karte fragt: vom Start
/// über alle Halte, die es noch gibt, zum Ziel. `null` beim Rundgang.
final Provider<TourPlan?> tourCuratedPlanProvider = Provider<TourPlan?>((ref) {
  if (ref.watch(tourOnMapProvider) case TourRunning(
    :final TourRun run,
  ) when run.isCurated && run.phase == TourPhase.underway) {
    final Map<int, Fact> facts = <int, Fact>{
      for (final Fact fact in tourCandidates(
        ref.watch(allFactsProvider).value ?? const <Fact>[],
        collected: const <FactId>{},
      ))
        fact.id.value: fact,
    };
    final List<Fact> stops = <Fact>[
      for (final TourRunStop stop in run.stops) ?facts[stop.factId],
    ];
    return stops.isEmpty
        ? null
        : TourPlan(
            start: run.start,
            minutes: run.plannedMinutes,
            stops: stops,
            goal: switch (run.goal) {
              final TourGoal goal => MapPosition(
                latitude: goal.latitude,
                longitude: goal.longitude,
              ),
              null => null,
            },
          );
  }
  return null;
});

/// Welche Halte gerade geschlossen sind (P170), nach Fakt-Nummer, mit ihrer
/// Nummer auf der Tour. Leer ohne fertige Tour.
final Provider<Map<int, int>> tourSealedStopsProvider = Provider<Map<int, int>>(
  (ref) {
    final TourRun? run = switch (ref.watch(tourOnMapProvider)) {
      TourRunning(:final TourRun run) ||
      TourWaiting(saved: SavedTourRun(:final TourRun run)) => run,
      _ => null,
    };
    if (run == null || !run.isCurated) {
      return const <int, int>{};
    }
    final Set<FactId> collected = ref.watch(collectedFactsProvider).toSet();
    final TourOpenedStops opened = ref.watch(tourOpenedStopsProvider);
    return <int, int>{
      for (final (int index, TourRunStop stop) in run.stops.indexed)
        if (isTourStopSealed(
          run,
          stop.factId,
          isCollected: collected.contains(FactId(stop.factId)),
          isOpened:
              opened.visited.contains((run.startedAt, stop.factId)) ||
              opened.chosen.contains((run.startedAt, stop.factId)),
        ))
          stop.factId: index + 1,
    };
  },
);

/// Ob jemand bei diesem Halt „Trotzdem lesen“ gewählt hat.
final tourReadByChoiceProvider = Provider.autoDispose.family<bool, int>((
  ref,
  int factId,
) {
  if (ref.watch(tourOnMapProvider) case TourRunning(
    :final TourRun run,
  ) when run.phase != TourPhase.ended) {
    return ref.watch(tourOpenedStopsProvider).chosen.contains((
      run.startedAt,
      factId,
    ));
  }
  return false;
});

/// Was die Akte des Fakts zum Rundgang sagt.
sealed class TourFactRole {
  const TourFactRole();
}

/// Der Fakt ist Stopp [number] von [total].
final class TourFactIsStop extends TourFactRole {
  /// Erzeugt die Rolle.
  const TourFactIsStop({required this.number, required this.total});

  /// Seine Nummer auf der Route.
  final int number;

  /// Wie viele Stopps die Route hat.
  final int total;
}

/// Der Fakt liegt nur am Weg.
final class TourFactIsDetour extends TourFactRole {
  /// Erzeugt die Rolle.
  const TourFactIsDetour();
}

/// Die Rolle des Fakts im laufenden Rundgang, `null` ohne Rundgang und für
/// alles, was nicht auf ihm eingesammelt wurde. Sonst trüge jede alte
/// Geschichte aus der Sammlung das Schild „Abstecher am Weg“.
final tourFactRoleProvider = Provider.autoDispose.family<TourFactRole?, int>((
  ref,
  int factId,
) {
  if (ref.watch(tourOnMapProvider) case TourRunning(
    :final TourRun run,
  ) when run.phase != TourPhase.ended) {
    final int index = run.stops.indexWhere(
      (TourRunStop stop) => stop.factId == factId,
    );
    return index >= 0
        ? TourFactIsStop(number: index + 1, total: run.stops.length)
        : run.detours.contains(factId)
        ? const TourFactIsDetour()
        : null;
  }
  return null;
});
