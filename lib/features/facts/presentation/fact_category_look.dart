/// Die Kategorie in der Akte: Farben aus [FactCategory] und lesbare Schrift.
///
/// Bis P50 kannte die Akte nur acht Kategorien und schrieb für Persönlichkeiten,
/// Kultur, Dunkles und Kirche „Historisch“ (E-81, J34).
library;

import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';

/// Die Farben einer Kategorie als `Color`.
extension FactCategoryColors on FactCategory {
  /// Die Kategoriefarbe, für Flächen, Rahmen und die Kachel.
  Color get color => Color(colorArgb);

  /// Die dunkle Schwester, für den harten Schatten der Kachel.
  Color get darkColor => Color(darkColorArgb);

  /// Das Zeichen auf der Münze im Kopf einer Geschichte. Keine Emojis als
  /// Symbole (E11); Ballon und Pille tragen sie noch.
  IconData get icon => switch (this) {
    FactCategory.hist => Icons.account_balance,
    FactCategory.myth => Icons.bolt,
    FactCategory.fun => Icons.sentiment_very_satisfied,
    FactCategory.geo => Icons.map,
    FactCategory.arch => Icons.location_city,
    FactCategory.nat => Icons.eco,
    FactCategory.kul => Icons.restaurant,
    FactCategory.pers => Icons.person,
    FactCategory.kult => Icons.theater_comedy,
    FactCategory.dark => Icons.fingerprint,
    FactCategory.kirche => Icons.church,
    FactCategory.heute => Icons.photo_camera,
    FactCategory.unknown => Icons.place,
  };
}

/// Die Deckkraft der Pille unter dem Kategorienamen, `${cat.color}18`
/// (`screen-fact.jsx:357`).
const int factCategoryChipFillAlpha = 0x18;

/// Der kleinste erlaubte Kontrast für Text dieser Größe (WCAG AA).
const double minimumTextContrast = 4.5;

/// Das Kontrastverhältnis zweier deckender Farben, 1 bis 21.
double contrastRatio(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// Die Kategoriefarbe als Schrift auf [surface].
///
/// Die Quelle nimmt `cat.color` unverändert (`screen-fact.jsx:365`). Auf hellem
/// Grund reicht das bei keiner einzigen Kategorie, Gelb kommt auf 1,5 zu 1.
/// Deshalb wird gerade so viel [ink] beigemischt, bis [minimumTextContrast]
/// erreicht ist; der Farbton bleibt erkennbar.
Color readableCategoryColor(
  FactCategory category, {
  required Color surface,
  required Color ink,
}) {
  for (int step = 0; step < 20; step++) {
    final Color mixed = Color.lerp(category.color, ink, step / 20)!;
    if (contrastRatio(mixed, surface) >= minimumTextContrast) {
      return mixed;
    }
  }
  return ink;
}
