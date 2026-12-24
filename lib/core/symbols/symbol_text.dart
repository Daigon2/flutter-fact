import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Ein Text mit einem Zeichen davor, das in seiner ersten Zeile mitläuft
/// (P140).
///
/// Das Zeichen wächst mit der Schrift und bleibt stumm. Bei sehr großer Schrift
/// kostet es nur in der ersten Zeile Platz, nicht in jeder.
class SymbolText extends StatelessWidget {
  /// Erzeugt ihn. Ohne [colors] ist das Zeichen einfarbig in der Schriftfarbe.
  const SymbolText(
    this.symbol,
    this.text, {
    required this.style,
    this.colors,
    this.trailing,
    this.textAlign,
    super.key,
  });

  /// Das Zeichen.
  final AppSymbol symbol;

  /// Der Text, ohne Zeichen.
  final String text;

  /// Sein Stil.
  final TextStyle style;

  /// Die Farben des Zeichens.
  final SymbolColors? colors;

  /// Was nach dem Text in der Zeile steht, etwa eine Münze.
  final Widget? trailing;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
    final double fontSize = drawn.fontSize ?? 14;
    // Der Absatz vergrößert ein `WidgetSpan` selbst (E-370).
    return KeepWordsWhole(
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(right: fontSize * 0.45),
                child: SymbolIcon(
                  symbol,
                  size: fontSize * 1.4,
                  colors:
                      colors ??
                      SymbolColors.ink(drawn.color ?? const Color(0xFF000000)),
                ),
              ),
            ),
            TextSpan(text: text),
            if (trailing case final Widget trailing)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: EdgeInsets.only(left: fontSize * 0.35),
                  child: trailing,
                ),
              ),
          ],
        ),
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}
