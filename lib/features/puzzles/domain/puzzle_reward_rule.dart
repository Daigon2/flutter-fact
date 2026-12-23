/// Was ein gelöstes Rätsel nach aufgedeckten Tipps einbringt (J24, J30).
///
/// **Nur für die Beschriftung.** Gerechnet und gebucht wird allein auf dem
/// Server (`private.puzzle_reward_coins`), und was gutgeschrieben wurde, liest
/// die App aus seiner Antwort. Die Zahlen stehen hier, weil der Satz unter
/// „Tipp anzeigen“ sie nennt, bevor der Server etwas gesagt hat. Ändert eine
/// Migration die Regel, fällt `puzzle_reward_rule_test.dart`.
abstract final class PuzzleRewardRule {
  /// Münzen ohne Tipp, die Regel `puzzle_solved`.
  static const int baseCoins = 10;

  /// Was jeder aufgedeckte Tipp abzieht.
  static const int coinsPerHint = 3;

  /// Weniger gibt es nie.
  static const int minimumCoins = 1;

  /// Die Münzen nach [hints] aufgedeckten Tipps: 10, 7, 4, 1 und dabei bleibt
  /// es.
  static int coinsAfter(int hints) {
    final int coins = baseCoins - coinsPerHint * hints;
    return coins < minimumCoins ? minimumCoins : coins;
  }

  /// Ob Tipp [number] (ab 1) den Lohn noch um [coinsPerHint] senkt.
  ///
  /// Für die ersten drei stimmt das genau. Ab dem vierten ist der Mindestlohn
  /// erreicht, und die Datenbank begrenzt die Zahl der Tipps nicht.
  static bool hintLowersReward(int number) =>
      coinsAfter(number - 1) - coinsAfter(number) == coinsPerHint;
}
