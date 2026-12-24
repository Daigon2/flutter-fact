/// Wo das Team aus Sicht dieses Handys steht: der Stand des Servers und das,
/// was hier noch wartet.
library;

import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

/// Was an einer Station als Nächstes zu tun ist.
enum StationStep {
  /// Hingehen.
  ahead,

  /// Lesen und weitergehen: keine Frage, und niemand muss hin.
  read,

  /// Antworten.
  open,

  /// Noch einmal antworten.
  secondTry,

  /// Nichts, die Antwort ist noch nicht beim Server. Ob sie stimmt, weiß hier
  /// niemand.
  sent,

  /// Nichts mehr.
  done,
}

/// Der Schritt an [station]. [waiting] ist, was in dieser Runde noch nicht
/// gesendet ist, die älteste Aktion zuerst.
StationStep stepOf(
  RoundSnapshot round,
  RoundStation station,
  Iterable<StationAction> waiting,
) {
  if (station.state.isSettled) {
    return StationStep.done;
  }
  final List<int> order = <int>[
    for (final RoundStation each in round.stations) each.no,
  ];
  final int index = order.indexOf(station.no);
  // Eine Verabredung kann erlauben, die Fragen überall zu öffnen.
  final bool isOpenAnywhere = !(round.planned?.opensOnSite ?? true);
  final bool hasQuestion = station.question != null;
  StationStep step = switch (station.state) {
    StationState.ahead when isOpenAnywhere =>
      hasQuestion ? StationStep.open : StationStep.read,
    StationState.ahead => StationStep.ahead,
    StationState.open => StationStep.open,
    StationState.secondTry => StationStep.secondTry,
    _ => StationStep.done,
  };
  for (final StationAction action in waiting) {
    // Wer weitergeht, schließt die Station davor (E-461).
    final bool movesOn =
        (action is ReportArrival || action is SkipStation) &&
        order.indexOf(action.station) > index;
    // Ohne Frage ist mit der Ankunft alles getan.
    final bool wasThere =
        action is ReportArrival && action.station == station.no && !hasQuestion;
    if (movesOn || wasThere || action == SkipStation(station.no)) {
      return StationStep.done;
    }
    if (action.station == station.no) {
      step = action is AnswerStation
          ? StationStep.sent
          : step == StationStep.ahead
          ? StationStep.open
          : step;
    }
  }
  return step;
}

/// Hatte die Frage einen zweiten Versuch? Auswahl und Kompass nicht, sonst wäre
/// Raten sicher, und eine Schätzung ist nie falsch.
bool allowsSecondTry(RoundQuestion question) =>
    !question.isEstimate &&
    question.choices.isEmpty &&
    question.type != 'kompass';
