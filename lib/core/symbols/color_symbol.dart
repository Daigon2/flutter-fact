/// Zeichen mit Farbe: bunt auf Karten und Hinweisen, einfarbig in Listen.
library;

import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter/material.dart';

/// Ein Zeichen in seinen eigenen Farben, als Blickfang auf einer Fläche.
///
/// Stumm und fest in der Größe wie [SymbolIcon].
class ColorSymbol extends StatelessWidget {
  /// Erzeugt es.
  const ColorSymbol(
    this.symbol, {
    required this.size,
    this.isOnDark,
    super.key,
  });

  /// Welches Zeichen.
  final AppSymbol symbol;

  /// Kantenlänge.
  final double size;

  /// Ob der Grund dunkel ist. Ohne Angabe entscheidet das Farbschema.
  final bool? isOnDark;

  @override
  Widget build(BuildContext context) => symbol == AppSymbols.coin
      // Die Münze ist überall dieselbe. Ihre Kante braucht unten Platz.
      ? SizedBox.square(
          dimension: size,
          child: Center(child: AppCoin(size: size * 0.86)),
        )
      : SymbolIcon(
          symbol,
          size: size,
          colors: symbolColorsOf(
            symbol,
            isOnDark:
                isOnDark ?? Theme.of(context).brightness == Brightness.dark,
          ),
        );
}

/// Ein Zeichen in Farbe und Größe des [IconTheme], dort wo sonst ein [Icon]
/// steht: in Zeilen und Auswahllisten.
class InkSymbol extends StatelessWidget {
  /// Erzeugt es.
  const InkSymbol(this.symbol, {this.size, this.color, super.key});

  /// Welches Zeichen.
  final AppSymbol symbol;

  /// Kantenlänge, sonst die des [IconTheme].
  final double? size;

  /// Die Farbe, sonst die des [IconTheme].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final IconThemeData theme = IconTheme.of(context);
    return SymbolIcon(
      symbol,
      size: size ?? theme.size!,
      colors: SymbolColors.ink(color ?? theme.color!),
    );
  }
}

/// Die Farben aus `docs/rebuild/p140-symbole.md`. Was dort fehlt, ist braun.
SymbolColors symbolColorsOf(AppSymbol symbol, {required bool isOnDark}) {
  final (int main, int light) = switch (symbol) {
    AppSymbols.team || PlaySymbols.scales => (0xFF6D78F0, 0xFFBCC2FB),
    AppSymbols.pin => (0xFFE8380D, 0xFFF7B3A2),
    AppSymbols.target => (0xFFE8380D, 0xFFF7A48E),
    AppSymbols.shoe => (0xFF16914A, 0xFF8FDDAE),
    AppSymbols.foldedMap => (0xFF0A9A86, 0xFF8ADFD2),
    AppSymbols.backpack ||
    PlaySymbols.hand ||
    PlaySymbols.hourglass => (0xFFC76A0B, 0xFFF7BC6B),
    PlaySymbols.star || PlaySymbols.key => (0xFFB98400, 0xFFFFD84D),
    PlaySymbols.warning => (0xFFD67200, 0xFFFFD257),
    PlaySymbols.position || PlaySymbols.phone => (0xFF3B82F6, 0xFFA9C9FC),
    PlaySymbols.flags => (0xFFE8380D, 0xFFF5B83D),
    PlaySymbols.calendar => (0xFFE8380D, 0xFFF9C9BB),
    PlaySymbols.calendarOver => (0xFF8A7656, 0xFFE9DDC6),
    PlaySymbols.dice => (0xFF9B5CF0, 0xFFE3D1FD),
    AppSymbols.compass || PlaySymbols.offline => (_brown(isOnDark), 0xFFF2532A),
    AppSymbols.eye => (_brown(isOnDark), 0xFF3B82F6),
    PlaySymbols.magnifier => (_brown(isOnDark), 0xFFA9C9FC),
    _ => (_brown(isOnDark), 0xFFB9A788),
  };
  return SymbolColors(main: Color(main), light: Color(light));
}

int _brown(bool isOnDark) => isOnDark ? 0xFFD8CDB8 : 0xFF6B573A;
