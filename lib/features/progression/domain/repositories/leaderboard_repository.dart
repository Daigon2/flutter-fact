import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';

/// Liest die öffentliche Rangliste und die eigene Sichtbarkeit darin.
///
/// Alle Methoden werfen [LeaderboardUnavailable], wenn der Server nicht oder
/// unlesbar antwortet.
abstract interface class LeaderboardRepository {
  /// Die ersten [limit] Plätze der Rangliste [filter], 1 bis 100. Nur Leute
  /// mit Punkten in diesem Zeitraum und dieser Stadt.
  Future<List<RankedPlayer>> top({
    required LeaderboardFilter filter,
    required int limit,
  });

  /// Der Eintrag zur öffentlichen Kennung [handle], oder `null`, wenn die
  /// Person nicht (mehr) gelistet ist.
  Future<RankedPlayer?> card(String handle);

  /// Der Eintrag des angemeldeten Kontos [userId] in der Rangliste [filter],
  /// auch weit hinter der Liste. `null`, wenn es dort keinen Platz hat: ohne
  /// Benutzernamen, ausgeblendet oder ohne Punkte in diesem Zeitraum.
  ///
  /// Ist gerade ein anderes Konto angemeldet, scheitert die Frage, statt
  /// dessen Platz zu liefern (E-100).
  Future<RankedPlayer?> own(String userId, {required LeaderboardFilter filter});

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
  Future<List<RankedPlayer>> top({
    required LeaderboardFilter filter,
    required int limit,
  }) async => throw _error;

  @override
  Future<RankedPlayer?> card(String handle) async => throw _error;

  @override
  Future<RankedPlayer?> own(
    String userId, {
    required LeaderboardFilter filter,
  }) async => throw _error;

  @override
  Future<bool> isVisible(String userId) async => throw _error;

  @override
  Future<bool> setVisible(String userId, {required bool visible}) async =>
      throw _error;
}
