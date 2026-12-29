/// Ob ein Halt noch zu ist (E20): In einer laufenden fertigen Tour verrät die
/// App die Geschichte erst, wenn jemand da ist. Eine Regel der App, keine
/// Sperre auf dem Server.
library;

import 'package:fact_app/features/tours/domain/entities/tour_run.dart';

/// Ob [factId] in [run] geschlossen ist. [isOpened] heißt: jemand war schon
/// dort oder hat „Trotzdem lesen“ gewählt.
bool isTourStopSealed(
  TourRun run,
  int factId, {
  required bool isCollected,
  required bool isOpened,
}) =>
    run.curatedId != null &&
    run.endedAt == null &&
    !isCollected &&
    !isOpened &&
    run.stops.any(
      (TourRunStop stop) =>
          stop.factId == factId && stop.state == TourStopState.open,
    );
