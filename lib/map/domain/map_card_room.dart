/// Wo eine Pille oder Karte unten auf der Karte sitzt (E-754) und wie hoch sie
/// werden darf (E-613).
///
/// Bei großer Schrift wuchs die Jagd-Pille oben aus dem Bildschirm, und mit ihr
/// verschwanden Text und Knöpfe. Was nicht passt, rollt darin.
library;

import 'dart:math' as math;

/// Der Abstand zwischen einer Karte und der Tab-Leiste.
const double mapCardGap = 12;

/// Wie weit über dem unteren Bildschirmrand eine Karte beginnt.
///
/// [barHeight] ist das untere `MediaQuery`-Padding. Im Kartenreiter ist das
/// schon die Höhe der Tab-Leiste mit Systemrand und Mini-Player
/// (`Scaffold.extendBody` in `AppShell`). Der Prototyp kennt dort nur den
/// Systemrand und zählt deshalb 70 für die Leiste dazu.
double mapCardBottom(double barHeight) => barHeight + mapCardGap;

/// So weit reichen Stadt und Coins oben, wie beim Ziel eines Weges.
const double mapCardHeaderHeight = 150;

/// So viel von der Karte bleibt darunter frei: man sieht, wo man ist.
const double mapCardFreeStrip = 100;

/// So viel bleibt direkt über der Karte für den Kartennachweis frei.
const double mapCardCreditRoom = 52;

/// Darunter wäre nicht einmal ein Knopf mit seiner Zeile zu lesen.
const double mapCardSmallestHeight = 160;

/// Die Höchsthöhe auf einem Bildschirm von [screenHeight], [barHeight] wie in
/// [mapCardBottom].
double mapCardMaxHeight({
  required double screenHeight,
  required double barHeight,
}) => math.max(
  mapCardSmallestHeight,
  screenHeight -
      mapCardBottom(barHeight) -
      mapCardHeaderHeight -
      mapCardFreeStrip -
      mapCardCreditRoom,
);
