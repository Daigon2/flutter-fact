import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter_test/flutter_test.dart';

/// Findet, wo [symbol] als [SymbolIcon] gezeichnet ist (P140).
Finder findSymbol(AppSymbol symbol) => find.byWidgetPredicate(
  (widget) => widget is SymbolIcon && widget.symbol == symbol,
  description: 'Zeichen ${symbol.name}',
);
