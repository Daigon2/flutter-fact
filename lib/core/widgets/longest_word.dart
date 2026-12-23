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

/// Ein Text, dessen Wörter immer ganz bleiben: passt das längste nicht in die
/// Breite, wird die Schrift nur so weit kleiner, bis es passt (E-348).
///
/// Für Überschriften bei sehr großer Schrift auf schmalen Geräten.
class WholeWordText extends StatelessWidget {
  /// Erzeugt den Text.
  const WholeWordText(
    this.text, {
    required this.style,
    this.textAlign,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Sein Stil, [TextStyle.fontSize] muss gesetzt sein.
  final TextStyle style;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final double size = style.fontSize!;
      final double needed = longestWordWidth(context, text, style);
      final double scale = MediaQuery.textScalerOf(context).scale(size) / size;
      return Text(
        text,
        style: style,
        textAlign: textAlign,
        textScaler: needed <= constraints.maxWidth
            ? null
            : TextScaler.linear(0.98 * scale * constraints.maxWidth / needed),
      );
    },
  );
}
