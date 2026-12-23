import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Eine Aktion, von der noch niemand weiß, ob der Server sie hat.
///
/// Wartet nur an einer Station: Ankunft, Antwort, Auslassen. Ein Hinweis
/// braucht Netz, weil sein Text erst vom Server kommt.
final class WaitingAction {
  /// Erzeugt den Eintrag.
  const WaitingAction({
    required this.round,
    required this.action,
    required this.operationId,
  });

  /// In welcher Runde. In eine andere geht sie nie.
  final RoundId round;

  /// Was die Person getan hat.
  final StationAction action;

  /// Die Vorgangskennung, bei jeder Wiederholung dieselbe.
  final String operationId;

  @override
  bool operator ==(Object other) =>
      other is WaitingAction &&
      other.round == round &&
      other.action == action &&
      other.operationId == operationId;

  @override
  int get hashCode => Object.hash(round, action, operationId);

  @override
  String toString() => 'WaitingAction($action, $operationId)';
}
