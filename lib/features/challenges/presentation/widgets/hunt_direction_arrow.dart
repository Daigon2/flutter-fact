import 'dart:math' as math;

import 'package:fact_app/features/challenges/domain/hunt_arrow.dart';
import 'package:flutter/material.dart';

/// Der weiße Pfeil zur nächsten Station, in acht Richtungen wie `↑ ↗ → …` im
/// Prototyp (`screen-map.jsx:1735`).
///
/// Gezeichnet und nicht geschrieben: „↗“ malt manches Gerät als blaues
/// Bildchen (P123, Punkt 19).
class HuntDirectionArrow extends StatelessWidget {
  /// Erzeugt den Pfeil in Richtung [bearingDegrees].
  const HuntDirectionArrow({required this.bearingDegrees, super.key});

  /// Die Peilung zur Station, 0 ist Norden.
  final double bearingDegrees;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: huntArrowIndexFor(bearingDegrees) * math.pi / 4,
    child: CustomPaint(
      size: Size.square(MediaQuery.textScalerOf(context).scale(16)),
      painter: const _ArrowPainter(),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.width / 16;
    canvas.drawPath(
      Path()
        ..moveTo(8 * unit, 15 * unit)
        ..lineTo(8 * unit, 1.5 * unit)
        ..moveTo(2.5 * unit, 7 * unit)
        ..lineTo(8 * unit, 1.5 * unit)
        ..lineTo(13.5 * unit, 7 * unit),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => false;
}
