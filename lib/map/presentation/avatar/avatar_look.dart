/// Die Maße und Farben des Nutzermarkers,
/// `02_Frontend/app/screen-map.jsx:784-809` (`createUserMarkerEl`, Stand
/// `e24d67d`).
///
/// ## Alle Maße sind die der Box, nicht die auf dem Bildschirm
///
/// Seit P30 skaliert der ganze Marker mit dem Zoom (`avatar_scale.dart`),
/// Kegel, Ring und Figur gemeinsam um den Fuß, wie die Quelle die
/// `.arrow-shell` mit CSS `scale` streckt. Die Zahlen hier sind die
/// ungestreckte Box; beim Heimatzoom (Faktor 0,75) steht die Figur mit 72 ×
/// 99 Punkten auf der Karte, fast genau die 72 × 100 von vor P30.
///
/// ## Der Ring passt in die Figur
///
/// Bis P30 war die Figur 72 × 100 und der Ring ragte 12 Punkte über den
/// Kopf. Seit `29882d3` ist die Box 96 × 132, und der Ring endet `6 + 118 =
/// 124` Punkte über dem Fuß, also unter dem Kopf der Box. Der Kasten ist
/// damit so breit wie der Ring und so hoch wie die Figur.
///
/// ## Wo der Marker die Koordinate berührt
///
/// Am **Fuß der Figur**, nicht in der Mitte. Die Quelle setzt
/// `anchor: 'bottom'`, und das ist die einzige Wahl, die stimmt: eine Figur
/// steht auf einem Punkt, sie schwebt nicht darüber.
library;

import 'package:flutter/painting.dart';

/// Die Breite der Figurenbox (`screen-map.jsx:806`, seit `29882d3`).
const double avatarFigureWidth = 96;

/// Die Höhe der Figurenbox (`screen-map.jsx:806`, seit `29882d3`).
const double avatarFigureHeight = 132;

/// Der Durchmesser des Pulsrings (`screen-map.jsx:800`).
const double avatarPulseDiameter = 118;

/// Wie weit der Ring über dem Fuß der Figur sitzt, `bottom: 6px`
/// (`screen-map.jsx:799`).
const double avatarPulseBottomOffset = 6;

/// Die Breite des ganzen Markers.
///
/// Der Ring ist das breitere der beiden, also bestimmt er.
const double avatarMarkerWidth = avatarPulseDiameter;

/// Die Höhe des ganzen Markers.
///
/// Die Figur, weil der Ring unter ihrem Kopf endet (`6 + 118 = 124 < 132`).
/// Ein Test hält die Ungleichung fest: ein `Stack` clippt lautlos, und ein
/// größerer Ring würde oben abgeschnitten, ohne dass Flutter etwas meldet.
const double avatarMarkerHeight = avatarFigureHeight;

/// Die Farbstufen des Pulsrings (`screen-map.jsx:802`).
///
/// `rgba(232,56,13,0.55)`, `rgba(232,56,13,0.20)`, `rgba(232,56,13,0)`.
/// Umgerechnet nach Byte, kaufmännisch gerundet: `0.55 * 255 = 140,25 → 140 =
/// 0x8C` und `0.20 * 255 = 51 = 0x33`.
const List<Color> avatarPulseColors = <Color>[
  Color(0x8CE8380D),
  Color(0x33E8380D),
  Color(0x00E8380D),
];

/// Die Stützstellen zu [avatarPulseColors] (`screen-map.jsx:673`).
const List<double> avatarPulseStops = <double>[0, 0.38, 0.7];

/// Die Dauer eines Pulsschlags, `2.2s` (`screen-map.jsx:676`).
const Duration avatarPulseDuration = Duration(milliseconds: 2200);

/// Die Skalierung am Anfang eines Pulsschlags (`screen-map.jsx:678`,
/// `@keyframes userPulseRing`).
const double avatarPulseScaleFrom = 0.55;

/// Die Skalierung am Ende.
const double avatarPulseScaleTo = 1.55;

/// Die Deckkraft am Anfang.
const double avatarPulseOpacityFrom = 0.9;

/// Die Deckkraft am Ende.
///
/// Null, der Ring verschwindet also, statt zu springen.
const double avatarPulseOpacityTo = 0;
