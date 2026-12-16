/// Wie groß die Figur bei welchem Zoom ist, `screen-map.jsx:751-766`
/// (`mapAvatarScaleAt`, P30).
///
/// ## Die Kurve in einem Satz
///
/// Beim Heimatzoom 17,4 ist die Figur 0,75 ihrer 96 × 132-Box groß, und je
/// Zoomstufe wächst oder schrumpft sie um den Faktor 1,3, nie unter 0,55 und
/// nie über 1,55. Das ist „wie ein echtes Objekt, aber gedämpft“: ein echtes
/// Objekt verdoppelte sich je Stufe.
///
/// Die Quelle kam in fünf Schritten dorthin (feste Größen, dann bis aufs
/// Doppelte ab Zoom 18), nachzulesen in `docs/rebuild/p30-avatar.md`. Wer die
/// Zahlen ändert, ändert ein Ergebnis aus Janeks Auswahl vom 23.10.2026.
///
/// ## Warum der Heimatzoom hier noch einmal steht
///
/// `mapHomeZoom` lebt in `features/discovery/presentation/`, und Regel 18
/// lässt diese Datei dort nicht hinsehen. Ein Test vergleicht beide Zahlen;
/// wer die eine ändert und die andere nicht, bekommt dort einen roten Test
/// statt einer Figur, die beim Start falsch groß ist.
library;

import 'dart:math' as math;

/// Der Zoom, bei dem die Figur [avatarBaseScale] groß ist, `MAP_HOME_ZOOM`
/// (`screen-map.jsx:753`).
const double avatarHomeZoom = 17.4;

/// Die Größe beim Heimatzoom, `MAP_AVATAR_SCALE` (`screen-map.jsx:758`).
///
/// Mit der Box von 96 × 132 sind das 72 × 99 Punkte.
const double avatarBaseScale = 0.75;

/// Der Faktor je Zoomstufe, `MAP_AVATAR_GROWTH` (`screen-map.jsx:759`).
const double avatarGrowthPerZoom = 1.3;

/// Die Untergrenze, `MAP_AVATAR_MIN` (`screen-map.jsx:760`).
///
/// Weit draußen bleibt die Figur auffindbar, statt zum Punkt zu werden.
const double avatarMinScale = 0.55;

/// Die Obergrenze, `MAP_AVATAR_MAX` (`screen-map.jsx:761`).
const double avatarMaxScale = 1.55;

/// Die Größe der Figur bei [zoom], als Anteil ihrer Box.
///
/// **Auf drei Stellen gerundet, wie in der Quelle**, und das hat einen
/// Zweck: der Aufrufer baut nur neu, wenn sich der Wert ändert, und ein
/// Kamerastrom mit 60 Meldungen je Sekunde ändert die vierte Stelle bei fast
/// jeder.
///
/// Ein nicht endlicher Zoom ergibt [avatarBaseScale] (`!isFinite(z)`,
/// `screen-map.jsx:763`). Ohne diese Zeile käme `NaN` heraus, und
/// `Transform.scale` mit `NaN` zeichnet gar nichts.
double avatarScaleAtZoom(double zoom) {
  if (!zoom.isFinite) {
    return avatarBaseScale;
  }
  final double raw =
      avatarBaseScale *
      math.pow(avatarGrowthPerZoom, zoom - avatarHomeZoom).toDouble();
  final double clamped = raw.clamp(avatarMinScale, avatarMaxScale);
  return (clamped * 1000).roundToDouble() / 1000;
}
