import 'package:flutter/widgets.dart';

/// Eine große Überschrift, deren längstes Wort immer in die Zeile passt.
///
/// Bei Systemschrift 2.0 auf 320 Pixeln ist „Willkommen“ breiter als die Karte,
/// und Flutter bricht dann mitten im Wort um. Die Schrift wird nur so weit
/// verkleinert, wie das längste Wort es verlangt; sonst gilt die Einstellung
/// des Geräts unverändert.
class CityHeading extends StatelessWidget {
  /// Erzeugt die Überschrift. [style] braucht eine Schriftgröße.
  const CityHeading(this.text, {required this.style, super.key});

  /// Der Text.
  final String text;

  /// Der Textstil bei Schriftskalierung 1.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final TextScaler scaler = MediaQuery.textScalerOf(context);
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final double longestWord = painter.minIntrinsicWidth;
      painter.dispose();
      final double fontSize = style.fontSize!;
      return Text(
        text,
        style: style,
        textScaler: longestWord <= constraints.maxWidth
            ? scaler
            // Ein Hauch weniger, damit Rundung das Wort nicht doch umbricht.
            : TextScaler.linear(
                0.98 *
                    scaler.scale(fontSize) /
                    fontSize *
                    constraints.maxWidth /
                    longestWord,
              ),
      );
    },
  );
}
