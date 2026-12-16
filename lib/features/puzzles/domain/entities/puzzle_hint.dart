/// Ein Tipp zu einem Rätsel (`get_puzzle_hints`, P15).
final class PuzzleHint {
  /// Erzeugt einen Tipp.
  const PuzzleHint({
    required this.number,
    required this.price,
    required this.isOpen,
    this.text,
  });

  /// Die Nummer, ab 1. Aufgedeckt wird der Reihe nach.
  final int number;

  /// Der Preis in Coins, den der Server gerade verlangt. Heute 0 (J30).
  final int price;

  /// Hat dieses Konto ihn schon aufgedeckt?
  final bool isOpen;

  /// Der Text, nur wenn [isOpen].
  final String? text;
}

/// Was nach dem Aufdecken gilt (`buy_puzzle_hint`).
final class PuzzleHintPurchase {
  /// Erzeugt ein Ergebnis.
  const PuzzleHintPurchase({
    required this.number,
    required this.text,
    required this.paidCoins,
    required this.coinBalance,
  });

  /// Die Nummer des Tipps.
  final int number;

  /// Der Text.
  final String text;

  /// Was dieser Aufruf gekostet hat.
  final int paidCoins;

  /// Kontostand danach.
  final int coinBalance;
}
