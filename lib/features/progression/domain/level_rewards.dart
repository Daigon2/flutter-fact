/// Münzen je Level (P44, J4), `public.get_my_level_rewards`.
///
/// Gezahlt wird auf dem Server, einmal je Konto und Level, in derselben
/// Transaktion wie die XP (`docs/rebuild/p44-kiosk.md`). Die App meldet den
/// Aufstieg nur. Die PWA zahlt je Browser und lässt den Client den Betrag
/// nennen (E-179).
library;

/// Ein Level mit seiner Belohnung.
final class LevelReward {
  /// Erzeugt die Zeile.
  const LevelReward({
    required this.level,
    required this.minXp,
    required this.coins,
    this.paidCoins,
  });

  /// Die Levelnummer.
  final int level;

  /// Ab wie viel XP das Level erreicht ist (`private.levels`).
  final int minXp;

  /// Was das Level heute zahlt, laut aktiver Regel.
  final int coins;

  /// Was das Konto für dieses Level bekommen hat, `null`, solange nicht
  /// gezahlt.
  final int? paidCoins;
}

/// Stand der Level-Münzen eines Kontos.
final class LevelRewards {
  /// Erzeugt den Stand.
  const LevelRewards({
    required this.xp,
    required this.level,
    required this.steps,
  });

  /// XP des Kontos.
  final int xp;

  /// Level des Kontos laut Server.
  final int level;

  /// Alle Level aufsteigend.
  final List<LevelReward> steps;

  /// Die Münzen, die [level] heute zahlt, `null`, wenn es das Level nicht
  /// gibt.
  int? coinsFor(int level) {
    for (final LevelReward step in steps) {
      if (step.level == level) {
        return step.coins;
      }
    }
    return null;
  }
}

/// Ein Hinweis „Level erreicht“.
final class LevelUpNotice {
  /// Erzeugt den Hinweis.
  const LevelUpNotice({required this.level, required this.coins});

  /// Das erreichte Level.
  final int level;

  /// Die gezahlten Münzen, 0, wenn keine.
  final int coins;

  @override
  bool operator ==(Object other) =>
      other is LevelUpNotice && other.level == level && other.coins == coins;

  @override
  int get hashCode => Object.hash(level, coins);

  @override
  String toString() => 'LevelUpNotice($level, +$coins)';
}

/// Ergebnis einer Prüfung: was gemeldet wird und was danach gemerkt ist.
typedef LevelUpCheck = ({List<LevelUpNotice> notices, int seen});

/// Vergleicht [rewards] mit dem höchsten schon gemeldeten Level [seen].
///
/// Ohne Merkzettel (`null`) wird der Stand still übernommen, wie bei den
/// Medaillen: wer sich auf einem neuen Gerät anmeldet, bekommt keine neun
/// Meldungen. Gemeldet wird jedes Level über [seen] bis zum Level des
/// Kontos, aufsteigend, auch zwei auf einmal. Die PWA meldet nur das letzte
/// und zählt die Münzen zusammen (`app.jsx:297-316`).
LevelUpCheck levelUpNoticesSince({
  required int? seen,
  required LevelRewards rewards,
}) {
  if (seen == null) {
    return (notices: const <LevelUpNotice>[], seen: rewards.level);
  }
  final List<LevelUpNotice> notices = <LevelUpNotice>[
    for (final LevelReward step in rewards.steps)
      if (step.level > seen && step.level <= rewards.level)
        LevelUpNotice(level: step.level, coins: step.paidCoins ?? 0),
  ];
  return (
    notices: List<LevelUpNotice>.unmodifiable(notices),
    seen: rewards.level > seen ? rewards.level : seen,
  );
}
