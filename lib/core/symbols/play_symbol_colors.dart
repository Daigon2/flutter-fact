import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter/widgets.dart';

/// Die Töne eines Zeichens. Auf dunklem Grund ist der Hauptton [dark], wenn er
/// da ist.
final class _Tones {
  const _Tones(this.main, this.light, {this.third, this.dark});

  final int main;
  final int light;
  final int? third;
  final int? dark;
}

const _Tones _red = _Tones(0xFFE8380D, 0xFFF7A48E);
const _Tones _amber = _Tones(0xFFCB6C00, 0xFFFAC66C);
const _Tones _gold = _Tones(0xFFAD7B00, 0xFFFFD84D);
const _Tones _green = _Tones(0xFF16914A, 0xFF8FDDAE);
const _Tones _teal = _Tones(0xFF0B8E84, 0xFF7FD6CD);
const _Tones _blue = _Tones(0xFF3B82F6, 0xFFA9C9FC);
const _Tones _indigo = _Tones(0xFF6D78F0, 0xFFBCC2FB);
const _Tones _violet = _Tones(0xFF9B5CF0, 0xFFC9A6FA);
const _Tones _pink = _Tones(0xFFE23F8E, 0xFFF7ADD0);
const _Tones _brown = _Tones(0xFF6B573A, 0xFFB9A788, dark: 0xFFD8CDB8);
const _Tones _brownRed = _Tones(0xFF5C4A30, 0xFFF2532A, dark: 0xFFD8CDB8);

const Map<AppSymbol, _Tones> _tones = <AppSymbol, _Tones>{
  AppSymbols.headphones: _brownRed,
  AppSymbols.puzzlePiece: _violet,
  AppSymbols.lightBulb: _gold,
  AppSymbols.route: _brown,
  AppSymbols.pin: _red,
  AppSymbols.compass: _brownRed,
  AppSymbols.eye: _Tones(0xFF5C4A30, 0xFF3B82F6, dark: 0xFFD8CDB8),
  AppSymbols.questionMark: _red,
  AppSymbols.speechBubble: _blue,
  AppSymbols.camera: _pink,
  PlaySymbols.tally: _brownRed,
  PlaySymbols.plaque: _Tones(0xFF6B573A, 0xFFF0E4CB, dark: 0xFF94805C),
  PlaySymbols.abacus: _teal,
  PlaySymbols.magnifier: _violet,
  PlaySymbols.ear: _amber,
  PlaySymbols.tapFinger: _blue,
  PlaySymbols.clockBack: _indigo,
  PlaySymbols.spot: _green,
  PlaySymbols.hill: _Tones(0xFF16914A, 0xFFF5C93C),
  PlaySymbols.mountains: _amber,
  PlaySymbols.summit: _red,
  PlaySymbols.dice: _violet,
  PlaySymbols.star: _gold,
  PlaySymbols.thenAndNow: _Tones(
    0xFF6B573A,
    0xFFE3C08B,
    third: 0xFFA9C9FC,
    dark: 0xFFD8CDB8,
  ),
  PlaySymbols.partyPopper: _Tones(0xFF9B5CF0, 0xFFF5C93C, third: 0xFFE23F8E),
};

/// Die Farben von [symbol] auf dem Grund der App, je Zeichen überall dieselben.
///
/// Nur für die Zeichen aus Rätsel, Jagd und Geschichte (P140, Teil 2). Auf
/// farbigem Grund steht ein Zeichen einfarbig, siehe [SymbolColors.ink].
SymbolColors playSymbolColors(AppSymbol symbol, Brightness brightness) {
  final _Tones? tones = _tones[symbol];
  if (tones == null) {
    throw ArgumentError.value(symbol, 'symbol', 'hat hier keine Farben');
  }
  final int? dark = brightness == Brightness.dark ? tones.dark : null;
  return SymbolColors(
    main: Color(dark ?? tones.main),
    light: Color(tones.light),
    third: tones.third == null ? null : Color(tones.third!),
  );
}
