/// Was der Server zu einem gezählten Sammelversuch sagt.
///
/// Alle Beträge kommen vom Server. Der Client rechnet keine Belohnung aus
/// (`docs/engineering/security.md`, E-19); er zeigt an, was hier steht.
class CollectOutcome {
  /// Erzeugt die Antwort.
  const CollectOutcome({
    required this.factId,
    required this.confirmedAtUtc,
    required this.rewarded,
    required this.alreadyClaimed,
    required this.creditedCoins,
    required this.creditedXp,
    required this.creditedScore,
    required this.coinBalance,
    required this.xp,
    required this.score,
  });

  /// Die Nummer des Fakts.
  final int factId;

  /// Wann der Server die Sammlung bestätigt hat, UTC.
  final DateTime confirmedAtUtc;

  /// `true` beim ersten Sammeln dieses Fakts durch dieses Konto.
  final bool rewarded;

  /// `true`, wenn der Fakt schon früher belohnt wurde.
  final bool alreadyClaimed;

  /// Gutgeschriebene Münzen, 0 wenn [alreadyClaimed].
  final int creditedCoins;

  /// Gutgeschriebene Erfahrung, 0 wenn [alreadyClaimed].
  final int creditedXp;

  /// Gutgeschriebene Ranglistenpunkte, 0 wenn [alreadyClaimed].
  final int creditedScore;

  /// Kontostand nach dieser Buchung.
  final int coinBalance;

  /// Erfahrung insgesamt nach dieser Buchung.
  final int xp;

  /// Ranglistenpunkte insgesamt nach dieser Buchung.
  final int score;
}
