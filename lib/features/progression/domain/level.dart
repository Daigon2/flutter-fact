/// Das Level zu einer XP-Zahl.
///
/// Die Schwellen sind `FACT_LEVELS` aus `storage.jsx:335-346`, die Rechnung
/// `getLevelInfo` aus `storage.jsx:394-402`. Namen und Symbole stehen seit
/// P35 in [levelTiers], gebraucht von der Level-Blase und „Dein Weg“.
final class LevelInfo {
  /// Erzeugt eine Auskunft.
  const LevelInfo({required this.level, required this.percent});

  /// Die Levelnummer, 1 bis [levelThresholds] `.length`.
  final int level;

  /// Fortschritt zum nächsten Level, 0 bis 100. Im letzten Level 100.
  final double percent;

  @override
  bool operator ==(Object other) =>
      other is LevelInfo && other.level == level && other.percent == percent;

  @override
  int get hashCode => Object.hash(level, percent);

  @override
  String toString() => 'LevelInfo(level: $level, percent: $percent)';
}

/// Ab wie viel XP ein Level erreicht ist, Level 1 an Stelle 0.
const List<int> levelThresholds = <int>[
  0,
  50,
  120,
  220,
  350,
  520,
  750,
  1050,
  1450,
  2000,
];

/// `getLevelInfo(xp)`. Der Prozentwert wird wie dort auf ganze Zahlen
/// gerundet und bei 100 gekappt.
LevelInfo levelForXp(int xp) {
  int index = 0;
  for (int i = 0; i < levelThresholds.length; i++) {
    if (xp >= levelThresholds[i]) {
      index = i;
    } else {
      break;
    }
  }
  if (index == levelThresholds.length - 1) {
    return LevelInfo(level: index + 1, percent: 100);
  }
  final int from = levelThresholds[index];
  final int to = levelThresholds[index + 1];
  final double percent = (((xp - from) / (to - from)) * 100)
      .roundToDouble()
      .clamp(0, 100);
  return LevelInfo(level: index + 1, percent: percent);
}

/// XP je gesammelter Geschichte.
///
/// Das ist die Regel `discover` auf dem Server,
/// `configure_discovery_reward_rule(50, 10, 10, …)` in
/// `supabase/migrations/20261023124500_discovery_rewards.sql:60`, und
/// zugleich `COLLECT_XP` der Quelle (`storage.jsx:372`). Ein Test liest die
/// Zahl aus der Migration; ändert sich die Regel, fällt er.
const int xpPerStory = 10;

/// Ein Level mit Schwelle, Namen und Symbol, `FACT_LEVELS` aus
/// `storage.jsx:335-346`.
///
/// Die Namen sind Daten der Quelle und keine i18n-Schlüssel, deshalb tragen
/// sie beide Sprachen selbst, wie `Trophy.labelDe` und `labelEn`. Welche
/// gezeigt wird, entscheidet die Oberfläche.
final class LevelTier {
  /// Erzeugt ein Level.
  const LevelTier({
    required this.level,
    required this.xp,
    required this.nameDe,
    required this.nameEn,
    required this.icon,
  });

  /// Die Levelnummer ab 1.
  final int level;

  /// Ab wie viel XP das Level erreicht ist.
  final int xp;

  /// Der Name auf Deutsch, zugleich der Titel, den das Level verleiht.
  final String nameDe;

  /// Der Name auf Englisch.
  final String nameEn;

  /// Das Symbol, ein Emoji.
  final String icon;
}

/// Die zehn Level in der Reihenfolge der Quelle. Die Schwellen sind dieselben
/// wie in [levelThresholds]; ein Test hält beide gleich.
const List<LevelTier> levelTiers = <LevelTier>[
  LevelTier(
    level: 1,
    xp: 0,
    nameDe: 'Tagestourist',
    nameEn: 'Day Tourist',
    icon: '🎒',
  ),
  LevelTier(
    level: 2,
    xp: 50,
    nameDe: 'Neugieriger',
    nameEn: 'Curious',
    icon: '🗺',
  ),
  LevelTier(
    level: 3,
    xp: 120,
    nameDe: 'Entdecker',
    nameEn: 'Explorer',
    icon: '🔍',
  ),
  LevelTier(
    level: 4,
    xp: 220,
    nameDe: 'Stadtspürer',
    nameEn: 'City Sleuth',
    icon: '📖',
  ),
  LevelTier(
    level: 5,
    xp: 350,
    nameDe: 'Einheimischer',
    nameEn: 'Local',
    icon: '🏘',
  ),
  LevelTier(
    level: 6,
    xp: 520,
    nameDe: 'Insider',
    nameEn: 'Insider',
    icon: '🗣',
  ),
  LevelTier(
    level: 7,
    xp: 750,
    nameDe: 'Stadtkenner',
    nameEn: 'City Expert',
    icon: '🎓',
  ),
  LevelTier(
    level: 8,
    xp: 1050,
    nameDe: 'Chronist',
    nameEn: 'Chronicler',
    icon: '📜',
  ),
  LevelTier(
    level: 9,
    xp: 1450,
    nameDe: 'Botschafter',
    nameEn: 'Ambassador',
    icon: '🌍',
  ),
  LevelTier(
    level: 10,
    xp: 2000,
    nameDe: 'Legende',
    nameEn: 'Legend',
    icon: '🏛',
  ),
];

/// Das Level mit der Nummer [level], 1 bis [levelTiers] `.length`.
LevelTier levelTierFor(int level) => levelTiers[level - 1];

/// Wie viele Geschichten bis zum nächsten Level fehlen, `null` im letzten.
///
/// `screen-map.jsx:5061`: `max(1, ceil((next.xp - xp) / COLLECT_XP))`.
/// Aufgerundet, weil eine angefangene Geschichte nicht zählt: bei 41 XP
/// fehlen 9, und dafür braucht es eine ganze. Die Untergrenze 1 greift nur,
/// wenn die XP-Zahl schon über der nächsten Schwelle läge, was
/// [levelForXp] ausschließt; sie steht da, damit die Blase nie „Noch 0“
/// sagt.
int? storiesToNextLevel(int xp) {
  final int level = levelForXp(xp).level;
  if (level >= levelTiers.length) {
    return null;
  }
  final int missing = levelTierFor(level + 1).xp - xp;
  final int stories = (missing / xpPerStory).ceil();
  return stories < 1 ? 1 : stories;
}

/// Wie viele Geschichten bis zum Level [level] fehlen, 0 wenn erreicht.
///
/// `screen-profil.jsx:1226`: `max(0, ceil((lv.xp - xp) / perStory))`.
int storiesUntilLevel({required int xp, required int level}) {
  final int missing = levelTierFor(level).xp - xp;
  if (missing <= 0) {
    return 0;
  }
  return (missing / xpPerStory).ceil();
}
