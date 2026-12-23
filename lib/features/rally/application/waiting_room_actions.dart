import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was im Warteraum gerade unterwegs ist.
final class RoomActing {
  /// Erzeugt einen Stand.
  const RoomActing({this.phase = SendingPhase.idle, this.action, this.failure});

  /// Wie weit die Aktion ist.
  final SendingPhase phase;

  /// Die letzte Aktion.
  final RoundAction? action;

  /// Warum sie nicht ging.
  final RallyFailure? failure;
}

/// Starten, Teams ändern, entfernen, absagen, gehen.
///
/// Immer nur eine Aktion zugleich. Eine Reihe wie unterwegs braucht es nicht:
/// Ohne Netz gibt es im Warteraum nichts vorwegzunehmen.
final NotifierProvider<WaitingRoomActions, RoomActing>
waitingRoomActionsProvider =
    NotifierProvider.autoDispose<WaitingRoomActions, RoomActing>(
      WaitingRoomActions.new,
    );

/// Führt [waitingRoomActionsProvider].
class WaitingRoomActions extends Notifier<RoomActing> {
  late RoundSending _sending;

  @override
  RoomActing build() {
    _sending = RoundSending(
      () => state = RoomActing(
        phase: _sending.phase,
        action: state.action,
        failure: state.failure,
      ),
    );
    ref.onDispose(_sending.dispose);
    return const RoomActing();
  }

  /// `true`, wenn der Server [action] ausgeführt hat oder sie schon galt.
  Future<bool> run(RoundAction action) async {
    state = RoomActing(phase: _sending.phase, action: action);
    final CurrentRoundNotifier round = ref.read(currentRoundProvider.notifier);
    try {
      final RoundReply? reply = await _sending.run(
        action,
        (String operationId) => round.act(action, operationId),
      );
      return reply != null;
    } on RallyFailure catch (failure) {
      if (ref.mounted) {
        state = RoomActing(
          phase: _sending.phase,
          action: action,
          failure: failure,
        );
      }
      return false;
    }
  }
}
