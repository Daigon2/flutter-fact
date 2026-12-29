/// Die eine Zeile vor einem Halt (`intro_line` in D133).
///
/// Sie wird nicht mit dem Lauf gespeichert: In der Sprache der App kommt sie
/// jedes Mal neu von der Tour.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Welcher Halt welcher Tour.
typedef TourStopKey = ({String curatedId, int factId});

/// `null` ohne Zeile. `lib/app/tours/` setzt die Tourinhalte ein.
final tourStopLineProvider = Provider.autoDispose.family<String?, TourStopKey>(
  (ref, TourStopKey key) => null,
);
