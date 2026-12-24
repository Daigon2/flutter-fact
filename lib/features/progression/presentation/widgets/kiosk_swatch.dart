import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/material.dart';

/// Die kleine Vorschau einer Ware, `screen-profil.jsx:550-594`.
///
/// Sie zeigt die Ware selbst (P140): Kleidung in ihrer Farbe, den Einband als
/// Buch, den Rahmen um die Figur. „Standard“ zeigt das Zeichen des Platzes.
class KioskSwatch extends StatelessWidget {
  /// Erzeugt sie.
  const KioskSwatch({
    required this.slot,
    required this.look,
    required this.figure,
    super.key,
  });

  /// Der Platz.
  final String slot;

  /// Das Aussehen der Ware, `null` für „Standard“.
  final KioskLook? look;

  /// Der Kopf der gewählten Figur, für den Profilrahmen.
  final AppSymbol figure;

  static const double _size = 44;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: _size,
      child: switch ((slot, look)) {
        ('cover', KioskLook(:final Color from, :final Color to)) => Center(
          child: KioskBookCover(from: from, to: to, height: _size),
        ),
        ('frame', KioskLook(:final Color from, :final Color to)) => KioskFrame(
          from: from,
          to: to,
          figure: figure,
          size: _size,
        ),
        (_, KioskLook(:final String glyph)) => _disc(
          context.factColors.surface3,
          Text(
            glyph,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 20),
          ),
        ),
        _ => _symbol(context.factColors),
      },
    ),
  );

  Widget _symbol(FactColors colors) {
    final AppSymbol symbol = kioskSymbolOf(slot, look);
    final Color? color = look?.color;
    if (look != null && color == null) {
      return _disc(colors.surface3, TonedSymbol(symbol, size: 28));
    }
    return _disc(
      color == null ? colors.surface3 : kioskGroundOf(color),
      SymbolIcon(
        symbol,
        size: 28,
        colors: color == null
            ? SymbolColors.ink(colors.ink3Text)
            : kioskColorsOf(color, look?.color2),
      ),
    );
  }

  static Widget _disc(Color ground, Widget child) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(color: ground, shape: BoxShape.circle),
    child: child,
  );
}

/// Der Grund unter einer Ware der Farbe [color]: hell getönt, unter einer
/// hellen Ware dunkel.
Color kioskGroundOf(Color color) => _isPale(color)
    ? Color.lerp(color, const Color(0xFF2A2018), 0.78)!
    : Color.lerp(color, const Color(0xFFFFFFFF), 0.8)!;

/// Die Farben eines Zeichens, das eine Ware der Farbe [color] zeigt, mit
/// ihrer zweiten Farbe [second] (Schal).
SymbolColors kioskColorsOf(Color color, Color? second) => SymbolColors(
  main: color,
  light:
      second ??
      (_isPale(color)
          ? Color.lerp(color, const Color(0xFF2A2018), 0.4)!
          : Color.lerp(color, const Color(0xFFFFFFFF), 0.5)!),
);

bool _isPale(Color color) => color.computeLuminance() > 0.35;

/// Ein Einband mit Rücken und Rahmenlinie.
///
/// Ein fast schwarzer verschwände im Dunkeln und bekommt dort eine helle
/// Kante (E-877).
class KioskBookCover extends StatelessWidget {
  /// Erzeugt ihn, [height] hoch.
  const KioskBookCover({
    required this.from,
    required this.to,
    required this.height,
    super.key,
  });

  /// Anfang des Verlaufs.
  final Color from;

  /// Ende des Verlaufs.
  final Color to;

  /// Die Höhe.
  final double height;

  @override
  Widget build(BuildContext context) {
    final Color line = _isPale(from)
        ? const Color(0x8C5C4A30)
        : const Color(0x99F6DD84);
    final BorderRadius corners = BorderRadius.horizontal(
      left: Radius.circular(height * 0.04),
      right: Radius.circular(height * 0.09),
    );
    final bool needsEdge =
        Theme.of(context).brightness == Brightness.dark &&
        from.computeLuminance() < 0.05;
    return Container(
      width: height * 0.73,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: corners,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[from, to],
        ),
      ),
      foregroundDecoration: needsEdge
          ? BoxDecoration(
              borderRadius: corners,
              border: Border.all(color: const Color(0x59FFFFFF)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(width: height * 0.09, color: const Color(0x33000000)),
          Expanded(
            child: Container(
              margin: EdgeInsets.all(height * 0.08),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height * 0.04),
                border: Border.all(color: line),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ein Profilrahmen mit dem Kopf der Figur darin.
class KioskFrame extends StatelessWidget {
  /// Erzeugt ihn mit der Kantenlänge [size].
  const KioskFrame({
    required this.from,
    required this.to,
    required this.figure,
    required this.size,
    super.key,
  });

  /// Anfang des Verlaufs.
  final Color from;

  /// Ende des Verlaufs.
  final Color to;

  /// Der Kopf der Figur.
  final AppSymbol figure;

  /// Die Kantenlänge.
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.08),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(colors: <Color>[from, to]),
    ),
    child: Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF1B2230),
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: TonedSymbol(figure, size: size * 0.62, isDark: true),
    ),
  );
}

/// Das Zeichen von „Standard“ und allem ohne eigene Zeichnung.
AppSymbol kioskSymbolOf(String slot, KioskLook? look) =>
    look?.symbol ??
    switch (look?.model) {
      'beanie' => BookSymbols.beanie,
      'sunhat' => BookSymbols.sunHat,
      'tracht' => BookSymbols.featherHat,
      'laurel' => BookSymbols.laurel,
      'skipper' => BookSymbols.captainHat,
      'tricorn' => BookSymbols.tricorn,
      _ => kioskSlotSymbol(slot),
    };
