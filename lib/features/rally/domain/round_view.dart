import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

/// Welcher Bildschirm zu einem Stand gehört. Zu jedem Stand genau einer.
sealed class RoundView {
  const RoundView();

  /// Die Ansicht zu [round]. [now] ist Serverzeit, siehe `RoundClock`.
  factory RoundView.of(RoundSnapshot round, DateTime now) {
    switch (round.state) {
      case RoundState.open:
        return const WaitingRoomView();
      case RoundState.revealing:
        return const RevealingView();
      case RoundState.finished:
        return const ResultView();
      case RoundState.cancelled:
        return const CancelledView();
      case RoundState.running:
        final DateTime? endsAt = round.endsAt;
        if (endsAt != null && !now.isBefore(endsAt)) {
          return const LastAnswersView();
        }
        if (round.myTeam == null) {
          return const NoTeamView();
        }
        final RoundStation? station = round.currentStation;
        return switch (station?.state) {
          null => const TeamDoneView(),
          StationState.ahead => OnTheWayView(station!),
          _ => QuestionView(station!),
        };
    }
  }
}

/// Code, Namen, „Los geht’s“.
final class WaitingRoomView extends RoundView {
  /// Erzeugt die Ansicht.
  const WaitingRoomView();
}

/// Der Weg zu [station].
final class OnTheWayView extends RoundView {
  /// Erzeugt die Ansicht.
  const OnTheWayView(this.station);

  /// Wohin es geht.
  final RoundStation station;
}

/// Die Frage an [station], im ersten oder zweiten Versuch.
final class QuestionView extends RoundView {
  /// Erzeugt die Ansicht.
  const QuestionView(this.station);

  /// Welche Station.
  final RoundStation station;
}

/// Alles erledigt, das andere Team ist noch unterwegs.
final class TeamDoneView extends RoundView {
  /// Erzeugt die Ansicht.
  const TeamDoneView();
}

/// Die Zeit ist um, die letzten Antworten kommen noch an.
final class LastAnswersView extends RoundView {
  /// Erzeugt die Ansicht.
  const LastAnswersView();
}

/// Die Runde läuft, aber die Person spielt nicht mit. Erst ab Stufe 2.
final class NoTeamView extends RoundView {
  /// Erzeugt die Ansicht.
  const NoTeamView();
}

/// Die Leitung löst auf, siehe `RoundReveal`.
final class RevealingView extends RoundView {
  /// Erzeugt die Ansicht.
  const RevealingView();
}

/// Das Ergebnis.
final class ResultView extends RoundView {
  /// Erzeugt die Ansicht.
  const ResultView();
}

/// Abgesagt oder verfallen, `RoundSnapshot.closedBecause` sagt es.
final class CancelledView extends RoundView {
  /// Erzeugt die Ansicht.
  const CancelledView();
}
