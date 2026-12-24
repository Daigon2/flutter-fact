/// Ein Stück der gekauften Spur ohne Karte, für das Kaufblatt im Kiosk
/// (P121, E-639).
///
/// Auf der Karte zeichnet das Karten-SDK. Hier zeichnet ein Maler dieselben
/// Striche aus [mapWalkTrailStrokes], damit beides nicht auseinanderläuft.
library;

import 'dart:ui' as ui;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/presentation/map_walk_trail.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:flutter/material.dart';

/// Ein geschwungener Weg mit der Spur [style], so groß wie der Platz.
class MapWalkTrailSample extends StatelessWidget {
  /// Erzeugt das Stück.
  const MapWalkTrailSample({required this.style, super.key});

  /// Welche Spur.
  final MapWalkTrailStyle style;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _TrailPainter(
      mapWalkTrailStrokes(
        style,
        FactMapColors.trailOf(Theme.of(context).brightness),
      ),
    ),
  );
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(this.strokes);

  final List<MapLineStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path way = Path()
      ..moveTo(w * 0.12, h * 0.76)
      ..cubicTo(w * 0.36, h * 0.86, w * 0.38, h * 0.24, w * 0.58, h * 0.4)
      ..cubicTo(w * 0.72, h * 0.52, w * 0.74, h * 0.5, w * 0.88, h * 0.22);
    for (final MapLineStroke stroke in strokes) {
      final Paint paint = Paint()
        ..color = Color(stroke.color).withValues(alpha: stroke.opacity)
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (stroke.blur > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, stroke.blur / 2);
      }
      final List<double>? dash = stroke.dash;
      canvas.drawPath(
        dash == null ? way : _dashed(way, dash, stroke.width),
        paint,
      );
    }
  }

  /// Strich und Lücke in Linienbreiten, wie `line-dasharray`. Ein Strich der
  /// Länge 0 wird mit runden Enden ein Punkt.
  static Path _dashed(Path way, List<double> dash, double width) {
    final Path out = Path();
    final double on = dash[0] * width;
    final double step = on + dash[1] * width;
    for (final ui.PathMetric metric in way.computeMetrics()) {
      for (double at = 0; at < metric.length; at += step) {
        out.addPath(
          // Nicht ganz ohne Länge: ob ein leerer Strich seine runden Enden
          // bekommt, ist je Zeichner verschieden.
          metric.extractPath(at, at + (on == 0 ? 0.01 : on)),
          Offset.zero,
        );
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.strokes != strokes;
}
