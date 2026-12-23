/// Der Ballon dreht sich beim Einsammeln und wird golden (P123).
///
/// `balloonCollectSpin 0.7s cubic-bezier(.34,1.56,.64,1)`,
/// `screen-map.jsx:3890` und `index.html:76`. Die Quelle dreht den Kopf des
/// Ballons auf der Karte. Hier ist der gesammelte Ballon ein Bild in der Karte
/// selbst und kann sich nicht bewegen; der goldene Kopf dreht sich deshalb
/// darüber und verschwindet, wenn er wieder genau auf dem Bild liegt.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:flutter/material.dart';

/// Wie lange der Kopf sich dreht.
const Duration factCollectSpinDuration = Duration(milliseconds: 700);

const Cubic _curve = Cubic(0.34, 1.56, 0.64, 1);

/// Die fünf Stationen: Zeitpunkt, Größe, Winkel in Grad.
const List<({double at, double scale, double degrees})> _stops =
    <({double at, double scale, double degrees})>[
      (at: 0, scale: 1, degrees: 0),
      (at: 0.25, scale: 1.55, degrees: 120),
      (at: 0.6, scale: 1.25, degrees: 300),
      (at: 0.85, scale: 0.9, degrees: 360),
      (at: 1, scale: 1, degrees: 360),
    ];

/// Größe und Winkel des Kopfs nach [elapsed]. Die Kurve gilt je Abschnitt, wie
/// in CSS.
({double scale, double degrees}) factCollectSpinAt(Duration elapsed) {
  final double at =
      (elapsed.inMicroseconds / factCollectSpinDuration.inMicroseconds).clamp(
        0.0,
        1.0,
      );
  for (int i = 1; i < _stops.length; i++) {
    final from = _stops[i - 1];
    final to = _stops[i];
    if (at <= to.at) {
      final double t = _curve.transform(
        ((at - from.at) / (to.at - from.at)).clamp(0.0, 1.0),
      );
      return (
        scale: from.scale + (to.scale - from.scale) * t,
        degrees: from.degrees + (to.degrees - from.degrees) * t,
      );
    }
  }
  return (scale: 1, degrees: 360);
}

/// Der drehende goldene Kopf über dem gesammelten Fakt.
///
/// Bei „Bewegung reduzieren“ zeichnet er nichts, auf der Karte steht dann nur
/// der goldene Ballon.
class FactCollectSpin extends StatefulWidget {
  /// Erzeugt ihn mit der Spitze des Ballons bei [origin].
  const FactCollectSpin({
    required this.origin,
    required this.style,
    required this.mapScale,
    super.key,
  });

  /// Wo der Fakt auf dem Bildschirm liegt, in logischen Pixeln.
  final Offset origin;

  /// Farbe und Zeichen der Kategorie.
  final FactCategoryStyle style;

  /// Wie groß die Ballons beim Zoom der Karte sind.
  final double mapScale;

  @override
  State<FactCollectSpin> createState() => _FactCollectSpinState();
}

class _FactCollectSpinState extends State<FactCollectSpin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: factCollectSpinDuration,
    );
    unawaited(_controller.forward());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) =>
            _controller.isCompleted
            ? const SizedBox.shrink()
            : CustomPaint(
                size: Size.infinite,
                painter: _SpinPainter(
                  origin: widget.origin,
                  style: widget.style,
                  mapScale: widget.mapScale,
                  frame: factCollectSpinAt(
                    factCollectSpinDuration * _controller.value,
                  ),
                ),
              ),
      ),
    );
  }
}

class _SpinPainter extends CustomPainter {
  const _SpinPainter({
    required this.origin,
    required this.style,
    required this.mapScale,
    required this.frame,
  });

  final Offset origin;
  final FactCategoryStyle style;
  final double mapScale;
  final ({double scale, double degrees}) frame;

  @override
  void paint(Canvas canvas, Size size) {
    const FactBalloonMetrics metrics = FactBalloonMetrics.resting;
    final Offset head = balloonHeadCenter(metrics, 0);
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(mapScale)
      ..translate(-metrics.size.width / 2, -metrics.size.height)
      ..translate(head.dx, head.dy)
      ..scale(frame.scale)
      ..rotate(frame.degrees * math.pi / 180)
      ..translate(-head.dx, -head.dy);
    paintCollectedBalloonHead(canvas, style, metrics, head);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpinPainter old) =>
      old.frame != frame ||
      old.origin != origin ||
      old.mapScale != mapScale ||
      old.style != style;
}
