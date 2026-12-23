import 'package:flutter/widgets.dart';

/// Wie breit das längste Wort von [text] in [style] wird, mit der
/// Schriftgröße des Geräts und so, wie `Text` es zeichnet.
///
/// Ist der Platz schmaler, bricht Flutter mitten im Wort um. Wer das vorher
/// weiß, kann anders anordnen oder die Schrift etwas zurücknehmen (P120).
double longestWordWidth(
  BuildContext context,
  String text,
  TextStyle style, {
  TextScaler? textScaler,
}) {
  TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: drawn),
    textDirection: Directionality.of(context),
    textScaler: textScaler ?? MediaQuery.textScalerOf(context),
  )..layout();
  final double width = painter.minIntrinsicWidth;
  painter.dispose();
  return width;
}
