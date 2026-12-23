import 'dart:ui' show Color;

/// Die Farben des Tutorials, `02_Frontend/app/screen-tour.jsx` (Stand
/// `35d734b`) und die Keyframes in `index.html:89-90`, `:137`.
///
/// Feste Werte und keine Theme-Farben: die Quelle zeichnet die Blase in
/// hell und dunkel gleich, cremeweiß auf dunkler Maske.
abstract final class TutorialPalette {
  /// Die Maske um das Loch, `rgba(14, 11, 9, 0.66)` (`:332`).
  static const Color mask = Color.fromRGBO(14, 11, 9, 0.66);

  /// Ring, aktive Punkte und Weiter-Knopf, `#E8380D`.
  static const Color accent = Color(0xFFE8380D);

  /// Der Schatten unter dem Weiter-Knopf, `0 3px 0 #A82508` (`:409`).
  static const Color accentDark = Color(0xFFA82508);

  /// Die Blase, `#FFFDF9` (`:358`).
  static const Color bubble = Color(0xFFFFFDF9);

  /// Die Schrittanzeige, `#B83A2E` (`:372`).
  static const Color stepLabel = Color(0xFFB83A2E);

  /// Der Titel, `#15171A` (`:376`).
  static const Color title = Color(0xFF15171A);

  /// Der Fließtext, `#3A332C` (`:380`).
  static const Color body = Color(0xFF3A332C);

  /// Überspringen, `#7A6F64` (`:399`).
  static const Color skip = Color(0xFF7A6F64);

  /// Inaktiver Punkt, `rgba(21, 23, 26, 0.18)` (`:388`).
  static const Color inactiveDot = Color.fromRGBO(21, 23, 26, 0.18);

  /// Die Blasenschatten, `0 18px 48px rgba(0,0,0,0.35), 0 2px 6px
  /// rgba(0,0,0,0.12)` (`:359`).
  static const Color bubbleShadowFar = Color.fromRGBO(0, 0, 0, 0.35);

  /// Siehe [bubbleShadowFar].
  static const Color bubbleShadowNear = Color.fromRGBO(0, 0, 0, 0.12);

  /// Der Ringschein in Ruhe, `tour-ring-pulse` bei 0 % (`index.html:89`).
  static const Color ringGlowNear = Color.fromRGBO(232, 56, 13, 0.22);

  /// Siehe [ringGlowNear], der weiche Schein.
  static const Color ringGlowFar = Color.fromRGBO(232, 56, 13, 0.35);

  /// Der Ringschein auf dem Höhepunkt, bei 50 %.
  static const Color ringGlowNearPeak = Color.fromRGBO(232, 56, 13, 0.10);

  /// Siehe [ringGlowNearPeak], der weiche Schein.
  static const Color ringGlowFarPeak = Color.fromRGBO(232, 56, 13, 0.55);

  /// Der Muster-Ballon, Kategorie Geschichte (`CAT.hist`, `:62`).
  static const Color demoBalloon = Color(0xFFE8380D);

  /// Siehe [demoBalloon], die dunkle Kante.
  static const Color demoBalloonDark = Color(0xFFA82508);
}
