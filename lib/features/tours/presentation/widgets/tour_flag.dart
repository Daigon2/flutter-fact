/// Die Startfahne. Gezeichnet, weil die Karte sie als Bild braucht und ein
/// Emoji auf jedem Gerät anders aussieht.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Die Farbe von Startpunkt und gewähltem Stopp.
const Color tourInk = Color(0xFF1A1208);

/// Die Farbe eines erreichten Stopps.
const Color tourDoneGreen = Color(0xFF007A6B);

/// Die Farbe eines ausgelassenen Stopps.
const Color tourSkippedGray = Color(0xFF6B6259);

/// Malt einen Punkt mit weißem Rand und einem Dreieck darunter, dessen Spitze
/// auf dem Ort steht. [size] ist die Breite.
void paintTourPin(
  Canvas canvas, {
  required double size,
  required Color color,
  required void Function(Canvas canvas, Offset center, double radius) content,
}) {
  final double radius = size / 2;
  final Offset center = Offset(radius, radius);
  final Path shape = Path()
    ..addOval(Rect.fromCircle(center: center, radius: radius))
    // In der Richtung des Kreises, sonst heben sich beide dort auf, wo sie
    // sich decken.
    ..moveTo(radius + size * 0.18, size * 0.93)
    ..lineTo(radius, tourPinHeight(size))
    ..lineTo(radius - size * 0.18, size * 0.93)
    ..close();
  canvas
    ..drawPath(shape, Paint()..color = Colors.white)
    ..drawCircle(center, radius - 3, Paint()..color = color);
  content(canvas, center, radius - 3);
}

/// Wie hoch ein Punkt der Breite [size] mit seiner Spitze ist.
double tourPinHeight(double size) => size * 1.16;

/// Malt die Fahne in einen Kreis.
void paintTourFlagSign(Canvas canvas, Offset center, double radius) {
  final double unit = radius / 12;
  final Offset pole = center + Offset(-4.5 * unit, -7 * unit);
  canvas.drawLine(
    pole,
    pole + Offset(0, 14 * unit),
    Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8 * unit
      ..strokeCap = StrokeCap.round,
  );
  // Ein Zielfähnchen aus neun Feldern.
  final double field = 3.2 * unit;
  for (int row = 0; row < 3; row++) {
    for (int column = 0; column < 3; column++) {
      canvas.drawRect(
        Rect.fromLTWH(
          pole.dx + unit + column * field,
          pole.dy + row * field,
          field,
          field,
        ),
        Paint()
          ..color = (row + column).isEven
              ? Colors.white
              : const Color(0x55FFFFFF),
      );
    }
  }
}

/// Die Fahne als Widget.
class TourFlag extends StatelessWidget {
  /// Erzeugt sie.
  const TourFlag({required this.size, super.key});

  /// Die Breite.
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, math.max(size, tourPinHeight(size))),
    painter: _FlagPainter(size),
  );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.size);

  final double size;

  @override
  void paint(Canvas canvas, Size _) => paintTourPin(
    canvas,
    size: size,
    color: tourInk,
    content: paintTourFlagSign,
  );

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) => oldDelegate.size != size;
}
