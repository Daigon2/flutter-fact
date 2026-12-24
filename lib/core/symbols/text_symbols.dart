/// Haken, Pfeil und Herz, die neben Schrift stehen (E-841).
///
/// Die Schriften der App haben sie nicht. Als Text sprang eine Schrift des
/// Geräts ein, und das Zeichen sah überall anders aus. Bauart und Stil wie in
/// `app_symbols.dart`, hier aber einfarbig.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';

/// Die Zeichen, benannt nach dem Motiv.
abstract final class TextSymbols {
  /// Richtig, erledigt oder gewählt.
  static const AppSymbol check = AppSymbol('check', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M4.5 12.8L9.6 17.8L19.5 6.8', 3),
  ]);

  /// Falsch.
  static const AppSymbol cross = AppSymbol('cross', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5.5 5.5L18.5 18.5M18.5 5.5L5.5 18.5', 3),
  ]);

  /// Weiter, hinter der Beschriftung eines Knopfs.
  static const AppSymbol arrow = AppSymbol('arrow', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M4 12H19.5M13 5.5L19.5 12L13 18.5', 2.8),
  ]);

  /// Aufklappen.
  static const AppSymbol chevronDown = AppSymbol('chevronDown', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5 8.8L12 15.8L19 8.8', 3),
  ]);

  /// Einklappen.
  static const AppSymbol chevronUp = AppSymbol('chevronUp', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5 15.2L12 8.2L19 15.2', 3),
  ]);

  /// Eine gemerkte Stadt.
  static const AppSymbol heart = AppSymbol('heart', <SymbolPart>[
    SymbolPart(SymbolTone.main, _heart),
    SymbolPart.line(SymbolTone.main, _heart, 2.2),
  ]);

  /// Eine Stadt, die man merken kann.
  static const AppSymbol heartOutline = AppSymbol('heartOutline', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, _heart, 2.2),
  ]);

  static const String _heart =
      'M12 19.8C6 15.6 3.4 12.3 3.4 9A4.6 4.6 0 0 1 12 6.9A4.6 4.6 0 0 1 20.6 9C20.6 12.3 18 15.6 12 19.8Z';

  /// Alle, für Tests und Übersichten.
  static const List<AppSymbol> all = <AppSymbol>[
    check,
    cross,
    arrow,
    chevronDown,
    chevronUp,
    heart,
    heartOutline,
  ];
}
