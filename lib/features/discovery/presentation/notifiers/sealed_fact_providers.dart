/// Geschichten, die gerade zu bleiben (P170). `discovery` kennt nur das
/// Ergebnis; welche es sind, sagt `lib/app/`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Nach Fakt-Nummer, mit der Nummer des Halts auf der Tour.
final Provider<Map<int, int>> sealedFactsProvider = Provider<Map<int, int>>(
  (ref) => const <int, int>{},
);

/// „Trotzdem lesen“ für eine geschlossene Geschichte.
final Provider<void Function(int factId)> readSealedFactProvider =
    Provider<void Function(int factId)>((ref) => (int factId) {});
