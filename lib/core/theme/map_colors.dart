import 'package:flutter/material.dart';

/// Farben, die über und auf der Karte liegen (P65).
///
/// Eigene Klasse und nicht Felder in `FactColors`: diese Werte stehen in der
/// Quelle inline an den Kartenebenen von `screen-map.jsx` und nicht in
/// `styles.css`, und sie unterscheiden hell und dunkel nach `mapDark`, nicht
/// nach einem CSS-Token. Wer sie in `FactColors` legte, hätte dort Tokens
/// ohne `var()`-Quelle, genau das, was der Kopf von `colors.dart` ausschließt.
///
/// Welche Fassung gilt, entscheidet allein das Theme der App, wie bei der
/// Kartenpalette selbst (`factMapStyleAssetFor`).
@immutable
final class FactMapColors {
  /// Erzeugt eine Fassung.
  const FactMapColors({
    required this.sky,
    required this.vignetteEdge,
    required this.vignetteRadiusX,
    required this.vignetteRadiusY,
  });

  /// Die Fassung zu [brightness].
  static FactMapColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Heller Himmel, „PoGo-Horizont“ (`screen-map.jsx:5004-5009`).
  static const FactMapColors light = FactMapColors(
    sky: <Color>[
      // rgba(168,214,242,0.95), 0,95 · 255 = 242,25
      Color(0xF2A8D6F2),
      // rgba(196,228,248,0.55), 140,25
      Color(0x8CC4E4F8),
      // rgba(214,236,250,0.15), 38,25
      Color(0x26D6ECFA),
      // transparent, mit der Farbe des letzten Halts, damit kein Grau
      // dazwischen gemischt wird
      Color(0x00D6ECFA),
    ],
    // rgba(150,178,150,0.22), 56,1 (`:5014`)
    vignetteEdge: Color(0x3896B296),
    vignetteRadiusX: 0.70,
    vignetteRadiusY: 0.55,
  );

  /// Dunkler Himmel (`screen-map.jsx:5006`).
  static const FactMapColors dark = FactMapColors(
    sky: <Color>[
      // rgba(12,28,58,0.92), 234,6
      Color(0xEB0C1C3A),
      // rgba(24,54,95,0.65), 165,75
      Color(0xA618365F),
      // rgba(18,44,80,0.18), 45,9
      Color(0x2E122C50),
      Color(0x00122C50),
    ],
    // rgba(4,6,12,0.6), 153 (`:5013`)
    vignetteEdge: Color(0x9904060C),
    vignetteRadiusX: 0.65,
    vignetteRadiusY: 0.50,
  );

  /// Haltepunkte des Himmels, `0% 18% 40% 58%`, in beiden Fassungen gleich.
  static const List<double> skyStops = <double>[0, 0.18, 0.40, 0.58];

  /// Mittelpunkt der Vignette, `at 50% 52%`.
  static const Alignment vignetteCenter = Alignment(0, 0.04);

  /// Die vier Farben des Himmels von oben nach unten, zu [skyStops].
  final List<Color> sky;

  /// Die Farbe am Rand der Vignette; die Mitte ist durchsichtig.
  final Color vignetteEdge;

  /// Halbachse der Vignette quer, als Anteil der Breite (`ellipse 70% …`).
  final double vignetteRadiusX;

  /// Halbachse der Vignette hoch, als Anteil der Höhe (`ellipse … 55%`).
  final double vignetteRadiusY;

  /// Die Kugel einer Stadt: `radial-gradient(circle at 35% 30%, #F39C0E 0%,
  /// #E8380D 55%, #6B1A0A 100%)` (`screen-map.jsx:3100`). In beiden Themes
  /// gleich, wie in der Quelle.
  ///
  /// Der Lichtpunkt ist dunkler als in der Quelle (P68, E-197, J65): die
  /// weiße Zahl reicht in ihn hinein, und auf `#F39C0E` misst Weiß 2,2 : 1,
  /// unter 3 : 1 für große Schrift. In Schritten von 5 Prozent zu Schwarz
  /// gemischt besteht die Zahl ab 15 Prozent: `#CF850C`.
  static const List<Color> cityOrbGradient = <Color>[
    Color(0xFFCF850C),
    Color(0xFFE8380D),
    Color(0xFF6B1A0A),
  ];

  /// Haltepunkte zu [cityOrbGradient].
  static const List<double> cityOrbStops = <double>[0, 0.55, 1];

  /// Rand der Kugel, `rgba(255,255,255,0.95)`.
  static const Color cityOrbBorder = Color(0xF2FFFFFF);

  /// Schatten der Kugel, `rgba(0,0,0,0.28)`.
  static const Color cityOrbShadow = Color(0x47000000);

  /// Die Zahl auf der Kugel, `#FFF`.
  static const Color cityOrbCount = Color(0xFFFFFFFF);

  /// Grund des Namensschilds, `rgba(20,8,6,0.88)`.
  static const Color cityOrbLabelBackground = Color(0xE0140806);

  /// Schrift des Namensschilds, `#FDF5E8`.
  static const Color cityOrbLabelText = Color(0xFFFDF5E8);

  /// Schatten des Namensschilds, `rgba(0,0,0,0.35)`.
  static const Color cityOrbLabelShadow = Color(0x59000000);

  /// Der äußere Ring am Ziel-Ballon, `#E8380D` (`screen-map.jsx:4964`).
  static const Color targetRingOuter = Color(0xFFE8380D);

  /// Der innere Ring am Ziel-Ballon, `#fff`.
  static const Color targetRingInner = Color(0xFFFFFFFF);

  /// Der Schlagschatten unter beiden Ringen, `rgba(0,0,0,0.45)`.
  static const Color targetRingShadow = Color(0x73000000);

  /// Die Farben der gekauften Spur zu [brightness] (P44d).
  static FactTrailColors trailOf(Brightness brightness) =>
      brightness == Brightness.dark
      ? FactTrailColors.dark
      : FactTrailColors.light;

  /// Die Teilchen des Funkelns beim Sammeln (P44d), `mapSparkleBurst`,
  /// `screen-map.jsx:983`. In beiden Themes gleich, wie in der Quelle.
  static const List<Color> sparkle = <Color>[
    Color(0xFFF5C518),
    Color(0xFFFFF4C2),
    Color(0xFFE8380D),
    Color(0xFFFFFFFF),
    Color(0xFFD4A017),
  ];

  /// Der Schein um jedes Teilchen, `rgba(245,197,24,0.9)`.
  static const Color sparkleGlow = Color(0xE6F5C518);
}

/// Farben der gekauften Spur auf der Karte (P44d), `screen-map.jsx:2818-2842`.
///
/// Die Deckkraft steht im Alphakanal; der Karten-Host gibt sie als
/// `line-opacity` weiter. Die Quelle zieht die Farben nach dem Theme nach
/// (`mapTrailSync` mit `mapDark`), hier wählt sie das Theme der App wie beim
/// Kartenstil.
@immutable
final class FactTrailColors {
  /// Erzeugt eine Fassung.
  const FactTrailColors({
    required this.footprint,
    required this.footprintHalo,
    required this.goldGlow,
    required this.gold,
    required this.goldCore,
  });

  /// Hell: Punkte in `#E8380D` mit weißem Saum zu 0,7, Gold mit Schein zu
  /// 0,5.
  static const FactTrailColors light = FactTrailColors(
    footprint: Color(0xF2E8380D),
    footprintHalo: Color(0xB3FFFFFF),
    goldGlow: Color(0x80D4A017),
    gold: Color(0xF2D4A017),
    goldCore: Color(0xF2FFF4C2),
  );

  /// Dunkel: Punkte in `#FF6A3D` mit fast schwarzem Saum zu 0,55, Gold
  /// heller (`#F0C030`) mit kräftigerem Schein zu 0,75.
  static const FactTrailColors dark = FactTrailColors(
    footprint: Color(0xF2FF6A3D),
    footprintHalo: Color(0x8C0E1116),
    goldGlow: Color(0xBFD4A017),
    gold: Color(0xF2F0C030),
    goldCore: Color(0xF2FFF4C2),
  );

  /// Die Punkte der Fußspur, Deckkraft 0,95.
  final Color footprint;

  /// Der Saum unter den Punkten, damit sie auf Grün und nachts lesbar
  /// bleiben.
  final Color footprintHalo;

  /// Der breite, unscharfe Schein der goldenen Spur.
  final Color goldGlow;

  /// Die goldene Linie, Deckkraft 0,95.
  final Color gold;

  /// Der helle Kern der goldenen Linie, Deckkraft 0,95.
  final Color goldCore;
}
