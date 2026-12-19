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
    this.medals = const <RankedMedal>[],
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

  /// Die Medaillen in der Vitrine, höchstens drei, in Platzfolge.
  final List<RankedMedal> medals;
}

/// Eine Medaille aus der Vitrine einer anderen Person (P62).
///
/// Der Server liefert Schlüssel und Titel, aber keine Stufe; darum zeigt die
/// Rangliste sie ohne Stufenfarbe (D24).
final class RankedMedal {
  /// Erzeugt die Medaille.
  const RankedMedal({required this.key, required this.title});

  /// Schlüssel wie `collector`.
  final String key;

  /// Name aus der Datenbank, für eine Medaille, die die App nicht kennt.
  final String title;

  @override
  bool operator ==(Object other) =>
      other is RankedMedal && other.key == key && other.title == title;

  @override
  int get hashCode => Object.hash(key, title);
}
