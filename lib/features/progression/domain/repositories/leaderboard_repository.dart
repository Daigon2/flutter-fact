import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';

/// Liest die öffentliche Rangliste und die eigene Sichtbarkeit darin.
///
/// Alle Methoden werfen [LeaderboardUnavailable], wenn der Server nicht oder
/// unlesbar antwortet.
abstract interface class LeaderboardRepository {
  /// Die ersten [limit] Plätze, 1 bis 100.
  Future<List<RankedPlayer>> top({required int limit});

  /// Der Eintrag zur öffentlichen Kennung [handle], oder `null`, wenn die
  /// Person nicht (mehr) gelistet ist.
  Future<RankedPlayer?> card(String handle);

  /// Der Eintrag des angemeldeten Kontos [userId], oder `null`, wenn es nicht
  /// gelistet ist: ohne Benutzernamen oder ausgeblendet.
  Future<RankedPlayer?> own(String userId);

  /// Ob das angemeldete Konto [userId] gelistet werden darf.
  Future<bool> isVisible(String userId);

  /// Ändert das und liefert den Stand, den der Server danach bestätigt.
  ///
  /// Nach einem Fehler ist offen, ob der Server geschrieben hat.
  Future<bool> setVisible(String userId, {required bool visible});
}

/// Der Server war nicht erreichbar oder hat unlesbar geantwortet.
final class LeaderboardUnavailable implements Exception {
  /// Erzeugt den Fehler mit einem kurzen Code für die Diagnose.
  const LeaderboardUnavailable(this.code);

  /// Was schiefging, etwa `SocketException` oder ein PostgREST-Code.
  final String code;

  @override
  String toString() => 'LeaderboardUnavailable($code)';
}

/// Der Standard, solange `bootstrap()` keinen Adapter einsetzt.
const LeaderboardRepository unavailableLeaderboardRepository =
    _UnavailableLeaderboardRepository();

class _UnavailableLeaderboardRepository implements LeaderboardRepository {
  const _UnavailableLeaderboardRepository();

  static const LeaderboardUnavailable _error = LeaderboardUnavailable(
    'leaderboard_repository_not_configured',
  );

  @override
  Future<List<RankedPlayer>> top({required int limit}) async => throw _error;

  @override
  Future<RankedPlayer?> card(String handle) async => throw _error;

  @override
  Future<RankedPlayer?> own(String userId) async => throw _error;

  @override
  Future<bool> isVisible(String userId) async => throw _error;

  @override
  Future<bool> setVisible(String userId, {required bool visible}) async =>
      throw _error;
}
