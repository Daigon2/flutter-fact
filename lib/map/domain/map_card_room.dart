/// Wie hoch eine Pille oder Karte unten auf der Karte werden darf (E-613).
///
/// Bei großer Schrift wuchs die Jagd-Pille oben aus dem Bildschirm, und mit ihr
/// verschwanden Text und Knöpfe. Was nicht passt, rollt darin.
library;

import 'dart:math' as math;

/// So weit reichen Stadt und Coins oben, wie beim Ziel eines Weges.
const double mapCardHeaderHeight = 150;

/// So viel von der Karte bleibt darunter frei: man sieht, wo man ist.
const double mapCardFreeStrip = 100;

/// Darunter wäre nicht einmal ein Knopf mit seiner Zeile zu lesen.
const double mapCardSmallestHeight = 160;

/// Die Höchsthöhe auf einem Bildschirm von [screenHeight], wenn die Pille
/// [bottomOffset] über dem unteren Rand beginnt.
double mapCardMaxHeight({
  required double screenHeight,
  required double bottomOffset,
}) => math.max(
  mapCardSmallestHeight,
  screenHeight - bottomOffset - mapCardHeaderHeight - mapCardFreeStrip,
);
