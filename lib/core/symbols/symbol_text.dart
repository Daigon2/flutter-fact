import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Wie viel größer als die Schrift ein Zeichen in ihrer Zeile steht.
const double _symbolToText = 1.35;

/// Ein Zeichen mitten in einem Text der Schriftgröße [fontSize].
///
/// `Text.rich` vergrößert es mit der Schrift. Stumm: der Absatz braucht ein
/// eigenes `semanticsLabel`.
InlineSpan symbolSpan(
  AppSymbol symbol, {
  required double fontSize,
  required SymbolColors colors,
}) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: SymbolIcon(symbol, size: fontSize * _symbolToText, colors: colors),
);

/// Die Münze mitten in einem Text der Schriftgröße [fontSize].
InlineSpan coinSpan({required double fontSize}) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Padding(
    // Platz für die Kante unter der Scheibe.
    padding: EdgeInsets.only(bottom: fontSize * 0.1),
    child: AppCoin(size: fontSize * 1.2),
  ),
);

/// Ein Text mit einem Zeichen davor oder dahinter, das mit ihm umbricht und
/// wächst.
///
/// Vorgelesen wird nur [text]. Wie bei `WholeWordText` bricht kein Wort.
class SymbolText extends StatelessWidget {
  /// Erzeugt ihn mit [symbol], einfarbig in der Farbe der Schrift oder in
  /// [colors].
  const SymbolText(
    this.text, {
    required AppSymbol this.symbol,
    required this.style,
    this.colors,
    this.textAlign,
    super.key,
  }) : isAfter = false;

  /// Mit dem Zeichen hinter dem Text, wie dem Pfeil auf einem Knopf.
  const SymbolText.after(
    this.text, {
    required AppSymbol this.symbol,
    required this.style,
    this.colors,
    this.textAlign,
    super.key,
  }) : isAfter = true;

  /// Mit der Münze statt eines Zeichens.
  const SymbolText.coin(
    this.text, {
    required this.style,
    this.textAlign,
    super.key,
  }) : symbol = null,
       colors = null,
       isAfter = false;

  /// Der Text.
  final String text;

  /// Das Zeichen, `null` für die Münze.
  final AppSymbol? symbol;

  /// Ob es hinter dem Text steht.
  final bool isAfter;

  /// Der Stil. Er braucht Größe und Farbe.
  final TextStyle style;

  /// Eigene Farben des Zeichens.
  final SymbolColors? colors;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => KeepWordsWhole(
    child: Text.rich(
      TextSpan(
        children: isAfter
            ? <InlineSpan>[TextSpan(text: '$text '), _symbol]
            : <InlineSpan>[_symbol, TextSpan(text: ' $text')],
      ),
      style: style,
      textAlign: textAlign,
      semanticsLabel: text,
    ),
  );

  InlineSpan get _symbol => switch (symbol) {
    final AppSymbol symbol => symbolSpan(
      symbol,
      fontSize: style.fontSize!,
      colors: colors ?? SymbolColors.ink(style.color!),
    ),
    null => coinSpan(fontSize: style.fontSize!),
  };
}
