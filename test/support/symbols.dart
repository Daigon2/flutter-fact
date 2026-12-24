import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Findet, wo [symbol] als [SymbolIcon] gezeichnet ist (P140).
Finder findSymbol(AppSymbol symbol) => find.byWidgetPredicate(
  (widget) => widget is SymbolIcon && widget.symbol == symbol,
  description: 'Zeichen ${symbol.name}',
);

/// Findet den Text mit Zeichen davor. `find.text` sieht ihn nicht, weil das
/// Zeichen mit im Absatz steht.
Finder findSymbolText(String text) => find.byWidgetPredicate(
  (widget) => widget is SymbolText && widget.text == text,
  description: 'Zeichen und Text „$text“',
);
