/// Schrift, die auf ihrem Grund lesbar ist (P67, E-186, E-190).
///
/// Die Textfarben aus J45 (`goldText`, `redText`, `ink3Text`) sind gegen
/// `bg`, `surface` und `surface2` gemessen. Steht Schrift auf einem Grund,
/// den eine Farbe erst tönt (ein gewählter Filterknopf, eine Pille in
/// Stadtfarbe) oder in einer Farbe, die nicht aus dem Theme kommt (die
/// Stadtfarbe im Leser), reicht das nicht. [readableInkOn] mischt dann gerade
/// so viel Schwarz oder Weiß in die gewünschte Farbe, bis sie besteht. Der
/// Farbton bleibt, und eine Farbe, die schon reicht, bleibt unverändert.
///
/// Dieselbe Bauform wie `readableCategoryColor` in der Akte (P50) und wie
/// das Abdunkeln der Einbände (E-189): in Schritten von 5 Prozent.
library;

import 'package:flutter/painting.dart';

/// Der kleinste Kontrast für normale Schrift nach WCAG 2.1, 1.4.3.
const double readableTextContrast = 4.5;

/// Der kleinste Kontrast für große Schrift (ab 18 Pixeln, fett ab 14).
const double readableLargeTextContrast = 3;

const Color _black = Color(0xFF000000);
const Color _white = Color(0xFFFFFFFF);

/// Das Kontrastverhältnis zweier deckender Farben, 1 bis 21.
double contrastBetween(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// [ink] als Schrift auf jedem der [grounds], mit mindestens [minimum].
///
/// Die Richtung hängt am ersten Grund: auf hellem wird zu Schwarz gemischt,
/// auf dunklem zu Weiß. Alle Gründe müssen deshalb gleich hell oder gleich
/// dunkel sein, wie die Flächen eines Themes. Reicht kein Schritt, kommt das
/// reine Schwarz oder Weiß zurück.
Color readableInkOn(
  Color ink, {
  required List<Color> grounds,
  double minimum = readableTextContrast,
}) {
  assert(grounds.isNotEmpty, 'ohne Grund gibt es keinen Kontrast');
  final Color first = grounds.first;
  final Color end =
      contrastBetween(_black, first) >= contrastBetween(_white, first)
      ? _black
      : _white;
  for (int step = 0; step < 20; step++) {
    final Color mixed = Color.lerp(ink, end, step / 20)!;
    if (grounds.every((Color g) => contrastBetween(mixed, g) >= minimum)) {
      return mixed;
    }
  }
  return end;
}
