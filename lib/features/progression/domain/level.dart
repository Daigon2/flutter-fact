/// Das Level zu einer XP-Zahl.
///
/// Die Schwellen sind `FACT_LEVELS` aus `storage.jsx:335-346`, die Rechnung
/// `getLevelInfo` aus `storage.jsx:394-402`. Die Namen der Level fehlen hier
/// mit Absicht: die Karte zeigt nur Nummer und Fortschritt, die Namen kommen
/// mit dem Profil.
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
