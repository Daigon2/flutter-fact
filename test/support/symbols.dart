import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter_test/flutter_test.dart';

/// Findet, wo [symbol] als [SymbolIcon] gezeichnet ist (P140).
Finder findSymbol(AppSymbol symbol) => find.byWidgetPredicate(
  (widget) => widget is SymbolIcon && widget.symbol == symbol,
  description: 'Zeichen ${symbol.name}',
);

/// Findet einen Text, vor dem ein Zeichen oder eine Münze steht. Weitere
/// Zeichen in der Zeile schreibt man als [symbolPlace].
Finder findSymbolText(String text) => find.text('$symbolPlace $text');

/// Findet einen Text, hinter dem ein Zeichen steht, wie der Pfeil am Knopf.
Finder findTextWithSymbolAfter(String text) => find.text('$text $symbolPlace');

/// So steht ein Zeichen im Klartext einer Zeile.
const String symbolPlace = '\uFFFC';
