/// Münzstand und Fortschritt eines Kontos, wie der Server sie führt.
///
/// Quelle: die Views `public.wallet_balance` und `public.progress_totals`,
/// nach einem Sammeln auch die Antwort von `collect_fact`. Der Client
/// rechnet hier nichts selbst (E-06, E-49).
final class ProgressSnapshot {
  /// Erzeugt einen Stand. Negative Werte gibt es auf dem Server nicht.
  const ProgressSnapshot({
    required this.coinBalance,
    required this.xp,
    required this.score,
  }) : assert(coinBalance >= 0 && xp >= 0 && score >= 0);

  /// Der Stand eines Gasts und eines Kontos ohne jede Buchung.
  static const ProgressSnapshot zero = ProgressSnapshot(
    coinBalance: 0,
    xp: 0,
    score: 0,
  );

  /// Münzen.
  final int coinBalance;

  /// Erfahrungspunkte, aus ihnen folgt das Level.
  final int xp;

  /// Ranglistenpunkte.
  final int score;

  @override
  bool operator ==(Object other) =>
      other is ProgressSnapshot &&
      other.coinBalance == coinBalance &&
      other.xp == xp &&
      other.score == score;

  @override
  int get hashCode => Object.hash(coinBalance, xp, score);

  @override
  String toString() =>
      'ProgressSnapshot(coins: $coinBalance, xp: $xp, score: $score)';
}
