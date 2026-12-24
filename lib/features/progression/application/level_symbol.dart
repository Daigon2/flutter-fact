/// Das Zeichen einer Stufe (P140): aus einem Zelt wird nach und nach eine Burg.
///
/// Nicht in `domain/level.dart`, weil eine Domäne `core` nicht kennen darf.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';

/// Das Zeichen zu [level], 1 bis 10.
AppSymbol levelSymbolFor(int level) => BookSymbols.levels[level - 1];
