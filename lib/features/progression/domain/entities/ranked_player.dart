/// Was die Rangliste über eine Person öffentlich zeigt (P10).
///
/// Quelle sind `get_leaderboard` und `get_player_card`. Beide liefern
/// dieselben Felder und nie die Konto-ID.
final class RankedPlayer {
  /// Erzeugt einen Eintrag.
  const RankedPlayer({
    required this.handle,
    required this.username,
    required this.score,
    required this.rank,
    this.medals = const <String>[],
  });

  /// Die öffentliche Kennung (`public_handle`), nicht die Konto-ID. Nie
  /// anzeigen, sie dient nur zum Wiederfinden.
  final String handle;

  /// Der Benutzername.
  final String username;

  /// Ranglistenpunkte. Das ist **keine** Zahl von Geschichten.
  final int score;

  /// Der Platz ab 1. Bei Gleichstand haben mehrere denselben.
  final int rank;

  /// Titel der Medaillen in der Vitrine, höchstens drei.
  final List<String> medals;
}
