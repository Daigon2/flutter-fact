import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';

/// Wo die Reihe eines Kontos den Tod der App übersteht. Mehr liegt von einer
/// Runde nicht am Gerät (ADR-009).
abstract interface class RoundQueueStore {
  /// Die Reihe, die älteste Aktion zuerst.
  List<WaitingAction> read();

  /// Ersetzt die Reihe. Leer heißt: nichts bleibt liegen.
  ///
  /// Aufrufe wirken in ihrer Reihenfolge, auch ohne `await`. Ein hängendes
  /// Schreiben holt also nichts zurück, was danach gelöscht wurde.
  Future<void> write(List<WaitingAction> queue);
}

/// Flüchtig, als Voreinstellung ohne Gerätespeicher.
final class InMemoryRoundQueueStore implements RoundQueueStore {
  List<WaitingAction> _queue = const <WaitingAction>[];

  @override
  List<WaitingAction> read() => _queue;

  @override
  Future<void> write(List<WaitingAction> queue) async => _queue = queue;
}
