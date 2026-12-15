import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';

/// Liest Münzstand und Fortschritt eines Kontos vom Server.
abstract interface class ProgressRepository {
  /// Der Stand des angemeldeten Kontos [userId].
  ///
  /// Wirft [ProgressUnavailable], wenn der Server nicht antwortet.
  Future<ProgressSnapshot> read(String userId);
}

/// Der Server war nicht erreichbar oder hat unlesbar geantwortet.
final class ProgressUnavailable implements Exception {
  /// Erzeugt den Fehler mit einem kurzen Code für die Diagnose.
  const ProgressUnavailable(this.code);

  /// Was schiefging, etwa `SocketException` oder ein PostgREST-Code.
  final String code;

  @override
  String toString() => 'ProgressUnavailable($code)';
}

/// Der Standard, solange `bootstrap()` keinen Adapter einsetzt.
const ProgressRepository unavailableProgressRepository =
    _UnavailableProgressRepository();

class _UnavailableProgressRepository implements ProgressRepository {
  const _UnavailableProgressRepository();

  @override
  Future<ProgressSnapshot> read(String userId) async {
    throw const ProgressUnavailable('progress_repository_not_configured');
  }
}
