import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter/material.dart';

/// Ein Zeichen in seinen eigenen Farben, für Karten und Zeilen ohne farbigen
/// Grund (P140). In einer Schriftzeile nimmt man `SymbolText`.
class TonedSymbol extends StatelessWidget {
  /// Erzeugt es.
  const TonedSymbol(this.symbol, {required this.size, this.isDark, super.key});

  /// Welches Zeichen.
  final AppSymbol symbol;

  /// Kantenlänge.
  final double size;

  /// Ob der Grund dunkel ist, ohne Angabe wie das Theme.
  final bool? isDark;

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
          colors: symbolTones(
            symbol,
            isDark: isDark ?? Theme.of(context).brightness == Brightness.dark,
          ),
        );
}

/// Ein Zeichen in Farbe und Größe des [IconTheme], dort wo sonst ein [Icon]
/// steht: in ruhigen Zeilen und Auswahllisten.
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

/// Ein Zeichen auf einer goldenen Fläche, wie beim gesammelten Ballon braun.
const SymbolColors symbolOnGold = SymbolColors(
  main: Color(0xFF5E4300),
  light: Color(0xFFFFF6D6),
  third: Color(0xFFE8380D),
);

/// Die Farben von [symbol] auf hellem oder dunklem Grund.
SymbolColors symbolTones(AppSymbol symbol, {required bool isDark}) {
  if (BookSymbols.levels.contains(symbol)) {
    return isDark ? _levelOnDark : _levelOnLight;
  }
  final (int main, int light, int? third) = _tones[symbol] ?? _wood;
  return SymbolColors(
    main: Color(isDark ? _onDark[main] ?? main : main),
    light: Color(light),
    third: third == null ? null : Color(third),
  );
}

const SymbolColors _levelOnLight = SymbolColors(
  main: Color(0xFF8A5F00),
  light: Color(0xFFF5C93C),
  third: Color(0xFFE8380D),
);
const SymbolColors _levelOnDark = SymbolColors(
  main: Color(0xFFF5C518),
  light: Color(0xFFFFF0B8),
  third: Color(0xFFFF6B3D),
);

/// Haar, Haut und Strohhut der Figur.
const (int, int, int?) _figure = (0xFF4A2F22, 0xFFF4C9A3, 0xFFE3B558);
const (int, int, int?) _red = (0xFFE8380D, 0xFFF7A48E, null);
const (int, int, int?) _blue = (0xFF3B82F6, 0xFFA9C9FC, null);
const (int, int, int?) _gold = (0xFFAD7B00, 0xFFFFD84D, null);
const (int, int, int?) _leather = (0xFFC76A0B, 0xFFF7BC6B, null);
const (int, int, int?) _violet = (0xFF9B5CF0, 0xFFC9A6FA, null);
const (int, int, int?) _amber = (0xFFCB6C00, 0xFFFAC66C, null);
const (int, int, int?) _wood = (0xFF6B573A, 0xFFB9A788, null);

/// Hauptton, heller Ton und, wo es ihn gibt, der dritte.
const Map<AppSymbol, (int, int, int?)> _tones = <AppSymbol, (int, int, int?)>{
  AppSymbols.headphones: (0xFF5C4A30, 0xFFF2532A, null),
  AppSymbols.puzzlePiece: _violet,
  AppSymbols.lightBulb: _gold,
  AppSymbols.route: _wood,
  AppSymbols.pin: _red,
  AppSymbols.questionMark: _red,
  AppSymbols.camera: (0xFFE23F8E, 0xFFF7ADD0, null),
  AppSymbols.foldedMap: (0xFF0B8E84, 0xFF8FE3D8, null),
  AppSymbols.trophy: (0xFFAD7B00, 0xFFF5C93C, null),
  AppSymbols.medal: (0xFFAD7B00, 0xFFFFD84D, 0xFFF2532A),
  AppSymbols.flame: (0xFFF2532A, 0xFFFFD257, null),
  AppSymbols.shop: (0xFFE8380D, 0xFFF9B5A4, null),
  AppSymbols.city: _blue,
  AppSymbols.speechBubble: _blue,
  AppSymbols.book: _blue,
  AppSymbols.compass: (0xFF6B573A, 0xFFF2532A, null),
  AppSymbols.eye: (0xFF5C4A30, 0xFF3B82F6, null),
  AppSymbols.bookmark: _red,
  AppSymbols.backpack: _leather,
  AppSymbols.suitcase: _leather,
  AppSymbols.shoe: (0xFF16914A, 0xFF8FDDAE, null),
  AppSymbols.team: (0xFF6D78F0, 0xFFBCC2FB, null),
  AppSymbols.sunrise: _amber,
  AppSymbols.owl: (0xFF8A5A2B, 0xFFD9AE82, null),
  BookSymbols.magnifier: (0xFF6B573A, 0xFFA9C9FC, null),
  BookSymbols.globe: (0xFF2F74E0, 0xFFCFE0FD, null),
  BookSymbols.letterSizes: (0xFF5C4A30, 0xFFF2532A, null),
  BookSymbols.nameTag: _red,
  BookSymbols.moon: (0xFF6D78F0, 0xFFF5C93C, null),
  BookSymbols.sun: (0xFFE08A00, 0xFFF5C93C, null),
  BookSymbols.sparkle: _gold,
  BookSymbols.speaker: (0xFF5C4A30, 0xFFF2532A, null),
  BookSymbols.microphone: (0xFFE23F8E, 0xFFF7ADD0, null),
  BookSymbols.speedometer: (0xFF16914A, 0xFFF2532A, null),
  BookSymbols.pencil: _leather,
  BookSymbols.document: _wood,
  BookSymbols.replay: (0xFF9B5CF0, 0xFFC9A6FA, null),
  BookSymbols.calendar: _gold,
  BookSymbols.figureMale: _figure,
  BookSymbols.figureFemale: _figure,
  BookSymbols.star: _gold,
  AppSymbols.target: _red,
  OutingSymbols.position: _blue,
  OutingSymbols.phone: _blue,
  OutingSymbols.clock: (0xFF6D78F0, 0xFFE4E6FD, null),
  OutingSymbols.key: _gold,
  OutingSymbols.hand: _leather,
  OutingSymbols.hourglass: _leather,
  OutingSymbols.offline: (0xFF6B573A, 0xFFF2532A, null),
  OutingSymbols.warning: (0xFFCB6C00, 0xFFFFD257, null),
  OutingSymbols.scales: (0xFF6D78F0, 0xFFBCC2FB, null),
  OutingSymbols.flags: (0xFFE8380D, 0xFFF5B83D, null),
  OutingSymbols.calendarOver: (0xFFE8380D, 0xFFF9CFC3, null),
  PlaySymbols.tally: (0xFF5C4A30, 0xFFF2532A, null),
  PlaySymbols.plaque: (0xFF826C4A, 0xFFF0E4CB, null),
  PlaySymbols.abacus: (0xFF0B8E84, 0xFF7FD6CD, null),
  PlaySymbols.ear: _amber,
  PlaySymbols.tapFinger: _blue,
  PlaySymbols.clockBack: (0xFF6D78F0, 0xFFBCC2FB, null),
  PlaySymbols.spot: (0xFF16914A, 0xFF8FDDAE, null),
  PlaySymbols.hill: (0xFF16914A, 0xFFF5C93C, null),
  PlaySymbols.mountains: _amber,
  PlaySymbols.summit: _red,
  PlaySymbols.dice: _violet,
  PlaySymbols.partyPopper: (0xFF9B5CF0, 0xFFF5C93C, 0xFFE23F8E),
  PlaySymbols.thenAndNow: (0xFF6B573A, 0xFFE3C08B, 0xFFA9C9FC),
};

/// Braun geht auf dunklem Grund unter. Dort wird nur der Hauptton heller.
const Map<int, int> _onDark = <int, int>{
  0xFF5C4A30: 0xFFD8CDB8,
  0xFF6B573A: 0xFFD8CDB8,
  0xFF8A5A2B: 0xFFA8733E,
  0xFF4A2F22: 0xFF7A4A30,
};
