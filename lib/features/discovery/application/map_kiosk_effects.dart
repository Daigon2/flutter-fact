/// Was das Konto für die Karte gekauft und angezogen hat (P44d): die Spur
/// hinter der Figur und das Funkeln beim Sammeln.
///
/// Nähte und nicht ein Import aus `progression`: Kiosk-Teile, ihre Schlüssel
/// und ihr Aussehen gehören dort in die Darstellung, und die darf `discovery`
/// nicht sehen (Regel 8). `bootstrap.dart` setzt beide Werte aus den
/// angezogenen Teilen, übersetzt in `lib/app/kiosk/kiosk_effects_composition.dart`,
/// wie die Kleidung der Figur seit P44c. Ohne Override (Tests, Gäste ohne
/// Auswahl) gibt es weder Spur noch Funkeln.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Welche Spur auf der Karte liegt, `trail_dots` und `trail_gold` in
/// `kiosk.jsx:58-59`.
enum MapWalkTrailStyle {
  /// Fußspur: runde Punkte mit hellem Saum.
  footprints,

  /// Goldene Spur: Schein, Linie und heller Kern.
  gold,
}

/// Die angezogene Spur, `null` ohne.
final mapWalkTrailStyleProvider = Provider<MapWalkTrailStyle?>((ref) => null);

/// Ob beim Sammeln Funken sprühen (`sparkle_collect`).
final mapCollectSparkleProvider = Provider<bool>((ref) => false);
