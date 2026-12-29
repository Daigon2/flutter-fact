/// Welche Halte einer fertigen Tour aufgegangen sind, ohne gesammelt zu sein
/// (P170). Nur im Arbeitsspeicher: Ein Neustart schließt sie wieder.
library;

import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Halt eines bestimmten Laufs. Der Beginn unterscheidet die Läufe, so muss
/// niemand beim Ende aufräumen.
typedef TourOpenedStop = (DateTime startedAt, int factId);

/// [visited] heißt, jemand war dort; [chosen] heißt „Trotzdem lesen“.
typedef TourOpenedStops = ({
  Set<TourOpenedStop> visited,
  Set<TourOpenedStop> chosen,
});

/// Besitzer von [tourOpenedStopsProvider].
class TourOpenedStopsNotifier extends Notifier<TourOpenedStops> {
  @override
  TourOpenedStops build() {
    ref.watch(tourAccountProvider);
    return const (visited: <TourOpenedStop>{}, chosen: <TourOpenedStop>{});
  }

  /// Jemand steht am Halt [factId] von [run].
  void visit(TourRun run, int factId) {
    final TourOpenedStop stop = (run.startedAt, factId);
    if (!state.visited.contains(stop)) {
      state = (
        visited: <TourOpenedStop>{...state.visited, stop},
        chosen: state.chosen,
      );
    }
  }

  /// „Trotzdem lesen“ für den einen Halt [factId].
  void readAnyway(int factId) {
    final ActiveTour? tour = ref.read(activeTourProvider);
    if (tour is TourRunning) {
      state = (
        visited: state.visited,
        chosen: <TourOpenedStop>{...state.chosen, (tour.run.startedAt, factId)},
      );
    }
  }
}

/// Siehe [TourOpenedStopsNotifier].
final NotifierProvider<TourOpenedStopsNotifier, TourOpenedStops>
tourOpenedStopsProvider =
    NotifierProvider<TourOpenedStopsNotifier, TourOpenedStops>(
      TourOpenedStopsNotifier.new,
    );
