/// Ein Text, dessen Wörter nie in der Mitte umbrechen (E-348).
library;

import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Wie [Text], nur wird die Schrift gerade so viel kleiner, dass das längste
/// Wort in eine Zeile passt. Bei normaler Schrift ändert sich nichts.
///
/// Flutter meldet einen Umbruch mitten im Wort nicht: „München“ stand bei
/// größter Schrift auf 320 Pixeln als „Münch / en“ auf dem Buchdeckel.
class LibraryWholeWordText extends StatelessWidget {
  /// [style] braucht eine Schriftgröße.
  const LibraryWholeWordText(
    this.text, {
    required this.style,
    this.textAlign,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Der Textstil bei normaler Schrift.
  final TextStyle style;

  /// Die Ausrichtung, wie bei [Text].
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) => Text(
      text,
      textAlign: textAlign,
      style: style,
      textScaler: _scalerFor(context, constraints.maxWidth),
    ),
  );

  TextScaler _scalerFor(BuildContext context, double width) {
    TextScaler scaler = MediaQuery.textScalerOf(context);
    // Mehrere Schritte, weil die Laufweite nicht mit der Schrift schrumpft.
    for (int step = 0; step < 6; step++) {
      final double longest = longestWordWidth(
        context,
        text,
        style,
        textScaler: scaler,
      );
      if (longest <= width || width <= 0) {
        break;
      }
      final double size = style.fontSize!;
      // Ein Hauch weniger, sonst bricht die Rundung das Wort doch.
      scaler = TextScaler.linear(
        0.98 * scaler.scale(size) / size * width / longest,
      );
    }
    return scaler;
  }
}
