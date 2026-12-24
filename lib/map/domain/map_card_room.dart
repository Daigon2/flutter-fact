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

/// Breiter wird keine Karte unten, auch nicht auf einem Tablet (P143).
const double mapCardMaxWidth = 520;

/// Schmaler rückt eine Karte nicht zur Seite, dann bleibt sie in der Mitte.
const double mapCardMinWidth = 320;

/// So viel bleibt links von der Bildschirmmitte für die Figur frei: die Hälfte
/// der größten Figur und etwas Luft.
const double mapCardFigureRoom = 84;

/// Wie weit eine Karte links und rechts vom Rand steht (P143, E-728).
///
/// Auf jedem Handy ist das [inset]. Hochkant auf einem Tablet steht sie in der
/// Mitte. Quer ist der Bildschirm so niedrig, dass sie dort auf der Figur läge;
/// dann steht sie links daneben.
({double left, double right}) mapCardSides({
  required double screenWidth,
  required double screenHeight,
  required double inset,
}) {
  if (screenWidth - 2 * inset <= mapCardMaxWidth) {
    return (left: inset, right: inset);
  }
  final double beside = math.min(
    mapCardMaxWidth,
    screenWidth / 2 - mapCardFigureRoom - inset,
  );
  if (screenWidth > screenHeight && beside >= mapCardMinWidth) {
    return (left: inset, right: screenWidth - inset - beside);
  }
  final double side = (screenWidth - mapCardMaxWidth) / 2;
  return (left: side, right: side);
}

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
