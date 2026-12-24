/// Die Kategorie in der Akte: Farben aus [FactCategory] und lesbare Schrift.
///
/// Bis P50 kannte die Akte nur acht Kategorien und schrieb für Persönlichkeiten,
/// Kultur, Dunkles und Kirche „Historisch“ (E-81, J34).
library;

import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';

/// Die Farben einer Kategorie als `Color`.
extension FactCategoryColors on FactCategory {
  /// Die Kategoriefarbe, für Flächen, Rahmen und die Kachel.
  Color get color => Color(colorArgb);

  /// Die dunkle Schwester, für den harten Schatten der Kachel.
  Color get darkColor => Color(darkColorArgb);

  /// Die Farben des Zeichens auf [color].
  SymbolColors get symbolColors => SymbolColors.argb(symbolArgb);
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
