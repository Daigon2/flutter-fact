/// Die Fakt-Kategorien als Ballonstile.
///
/// Zeichen und Farben kommen aus [FactCategory], der einen Tabelle für Karte,
/// Akte und Reisebuch (P48). Hier wird nur aus der Zahl eine `Color`, weil
/// `application` kein Flutter kennt.
///
/// ## Warum das hier liegt und nicht in `lib/map/`
///
/// Weil `lib/map/` nicht wissen darf, was eine Fakt-Kategorie ist (Regel 18).
/// Der Karten-Host bekommt fertige Bilder und eine Stil-Kennung als
/// Zeichenkette; welche es gibt, entscheidet dieses Feature.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Zeichen und Farben einer Kategorie.
@immutable
final class FactCategoryStyle {
  /// Erzeugt einen Kategoriestil.
  const FactCategoryStyle({
    required this.key,
    required this.symbol,
    required this.symbolColors,
    required this.color,
    required this.darkColor,
  });

  /// Der kurze Schlüssel der Kategorie, etwa `hist`.
  ///
  /// Das ist [FactCategory.id], bei einer fremden Kennung `unknown`.
  final String key;

  /// Das Zeichen im Kopf des Ballons.
  final AppSymbol symbol;

  /// Die Farben des Zeichens auf [color].
  final SymbolColors symbolColors;

  /// Die Kategoriefarbe: Kopf, Stiel und Bodenschatten.
  final Color color;

  /// Die dunkle Schwester, `dk` in der Quelle.
  ///
  /// Sie zeichnet den harten Schatten unter dem Kopf
  /// (`box-shadow: 0 2px 0 {dk}`, `screen-map.jsx:1848`) und sonst nichts.
  final Color darkColor;

  @override
  bool operator ==(Object other) =>
      other is FactCategoryStyle &&
      other.key == key &&
      other.symbol == symbol &&
      other.symbolColors == symbolColors &&
      other.color == color &&
      other.darkColor == darkColor;

  @override
  int get hashCode => Object.hash(key, symbol, symbolColors, color, darkColor);

  @override
  String toString() => 'FactCategoryStyle($key)';
}

/// Der Stil für eine Kategorie, die diese App-Version nicht kennt.
///
/// Grau und nicht rot wie in der PWA (`screen-map.jsx:260`), siehe
/// [FactCategory.unknown]. Der Fakt bleibt auf der Karte, und `fact_overlay.dart`
/// meldet ihn.
final FactCategoryStyle unknownFactCategoryStyle =
    factCategoryStylesByKey[FactCategory.unknown.id]!;

/// Alle Stile, in der Reihenfolge von [FactCategory], der graue zuletzt.
///
/// Eine Liste und keine Map, damit die Reihenfolge festliegt: die Bildfabrik
/// läuft darüber.
final List<FactCategoryStyle> factCategoryStyles =
    List<FactCategoryStyle>.unmodifiable(<FactCategoryStyle>[
      for (final FactCategory category in FactCategory.values)
        FactCategoryStyle(
          key: category.id,
          symbol: category.symbol,
          symbolColors: SymbolColors.argb(category.symbolArgb),
          color: Color(category.colorArgb),
          darkColor: Color(category.darkColorArgb),
        ),
    ]);

/// Die Kategoriestile nach ihrem Schlüssel.
final Map<String, FactCategoryStyle> factCategoryStylesByKey =
    Map<String, FactCategoryStyle>.unmodifiable(<String, FactCategoryStyle>{
      for (final FactCategoryStyle style in factCategoryStyles)
        style.key: style,
    });
