/// Der Lichtkegel an den Füßen der Figur, `screen-map.jsx:787-797` und
/// `:2690-2705` (`cd5b640`, P30).
///
/// ## Was er zeigt
///
/// Die **echte Blickrichtung** des Telefons, flach auf dem Boden der Karte.
/// Bei „Norden oben“ dreht sich die Karte nicht, und ohne Kegel sähe niemand,
/// wohin er schaut. Bei „mitdrehen“ zeigt er nach vorn, weil die Karte die
/// Drehung schon übernimmt.
///
/// ## Wann er fehlt
///
/// Das entscheidet nicht diese Datei, sondern wer die Richtung liefert: ein
/// `null` heißt kein Kegel. Die Quelle sagt es so: „Ohne Kompass kein Kegel:
/// er würde eine Richtung behaupten.“ Der Kartenbildschirm schickt `null`,
/// solange kein Kopfwert kam und sobald der Kompass als tot gilt.
///
/// ## Warum er in Flutter liegt und nicht im WebView
///
/// Derselbe Grund wie beim Pulsring: ein Keil mit Verlauf braucht keine
/// Browser-Engine, und der WebView soll so klein bleiben wie die Figur.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Der Radius des Kegels, `A118 118` und `r="118"` (`screen-map.jsx:791-796`).
const double avatarBeamRadius = 118;

/// Die halbe Breite an der Sehne, `L-50 -107` (`screen-map.jsx:796`).
const double avatarBeamHalfWidth = 50;

/// Wie weit die Sehne vor der Spitze liegt, `-107` (`screen-map.jsx:796`).
///
/// Mit [avatarBeamHalfWidth] ergibt das einen halben Öffnungswinkel von
/// `atan(50/107) ≈ 25°`, also rund 50° gesamt.
const double avatarBeamChordDepth = 107;

/// Wie weit die Spitze über dem Fuß der Figur sitzt, `bottom:18px`
/// (`screen-map.jsx:788`).
const double avatarBeamApexBottomOffset = 18;

/// Die Farbstufen, `#FF7A1A` mit Deckkraft 0,85, 0,4 und 0
/// (`screen-map.jsx:792-794`).
///
/// Umgerechnet nach Byte, kaufmännisch gerundet: `0,85 · 255 = 216,75 → 217 =
/// 0xD9` und `0,4 · 255 = 102 = 0x66`.
const List<Color> avatarBeamColors = <Color>[
  Color(0xD9FF7A1A),
  Color(0x66FF7A1A),
  Color(0x00FF7A1A),
];

/// Die Stützstellen zu [avatarBeamColors] (`screen-map.jsx:792-794`).
const List<double> avatarBeamStops = <double>[0, 0.5, 1];

/// Um wie viel Grad der Kegel auf dem Bildschirm gedreht ist.
///
/// `rel = heading − map.getBearing()` (`screen-map.jsx:2695`). Im Uhrzeigersinn
/// positiv, wie `rotateZ` in CSS und `Matrix4.rotationZ` bei einer y-Achse
/// nach unten. Auf `(-180, 180]` gebracht, damit ein Test eine Zahl lesen kann
/// und keine Umdrehung zu viel.
double avatarBeamTurnDegrees({
  required double headingDegrees,
  required double mapBearingDegrees,
}) {
  final double turn = (headingDegrees - mapBearingDegrees) % 360;
  return turn > 180 ? turn - 360 : turn;
}

/// Die Lage des Kegels: flach auf dem Boden, mit der Kartenneigung gekippt
/// und in die Blickrichtung gedreht.
///
/// `rotateX(pitch) rotateZ(rel)` (`screen-map.jsx:2704`), in dieser
/// Reihenfolge multipliziert: erst dreht der Kegel in der Ebene, dann kippt
/// die Ebene. Ohne Perspektive, wie in der Quelle, die keine `perspective`
/// setzt; die Neigung staucht den Kegel also nur in der Höhe.
Matrix4 avatarBeamTransform({
  required double headingDegrees,
  required double mapBearingDegrees,
  required double pitchDegrees,
}) {
  const double toRadians = math.pi / 180;
  final double turn = avatarBeamTurnDegrees(
    headingDegrees: headingDegrees,
    mapBearingDegrees: mapBearingDegrees,
  );
  return Matrix4.rotationX(pitchDegrees * toRadians)
    ..multiply(Matrix4.rotationZ(turn * toRadians));
}

/// Zeichnet den Kegel um seine Spitze im Ursprung, Öffnung nach oben.
///
/// Der Pfad ist der der Quelle, `M0 0 L-50 -107 A118 118 0 0 1 50 -107 Z`:
/// die Spitze, die linke Ecke, der Bogen im Uhrzeigersinn zur rechten Ecke.
class AvatarBeamPainter extends CustomPainter {
  /// Erzeugt den Zeichner.
  const AvatarBeamPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Path wedge = Path()
      ..moveTo(0, 0)
      ..lineTo(-avatarBeamHalfWidth, -avatarBeamChordDepth)
      ..arcToPoint(
        const Offset(avatarBeamHalfWidth, -avatarBeamChordDepth),
        radius: const Radius.circular(avatarBeamRadius),
      )
      ..close();
    final Paint paint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        avatarBeamRadius,
        avatarBeamColors,
        avatarBeamStops,
      );
    canvas.drawPath(wedge, paint);
  }

  @override
  bool shouldRepaint(AvatarBeamPainter oldDelegate) => false;
}
