/// Das gekaufte Funkeln beim Sammeln (P44d), `mapSparkleBurst`,
/// `screen-map.jsx:969-1009`.
///
/// 18 Teilchen fliegen vom Ballon aus in alle Richtungen, jedes dritte ist
/// ein vierzackiger Stern, die übrigen sind Punkte. Jedes wächst bis 55
/// Prozent seines Wegs auf 1,1 und schrumpft dann auf 0,4, sinkt am Ende 18
/// Pixel und verblasst, in 900 bis 1150 Millisekunden.
///
/// Gezeichnet mit einem Maler statt mit Text: der Stern ist in der Quelle das
/// Zeichen `✦`, das hier eine Schrift bräuchte und für Hilfstechnik nichts
/// bedeutet (`aria-hidden`). Bei „Bewegung reduzieren“ kommt das Funkeln gar
/// nicht, wie in der Quelle (`prefers-reduced-motion`); das entscheidet der
/// Aufrufer, `FactCollectOverlay`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:flutter/material.dart';

/// Wie viele Teilchen fliegen (`N = 18`).
const int mapSparkleCount = 18;

/// Die längste Flugzeit, `900 + 250`.
const Duration mapSparkleDuration = Duration(milliseconds: 1150);

/// Der Anteil der Flugzeit, nach dem jedes Teilchen auf halbem Weg und noch
/// ganz zu sehen ist. Die Vorschau im Kiosk hält hier an (E-639).
const double mapSparkleRest = 0.16;

/// Ein Teilchen: Richtung, Weite, Größe, Dauer und Art, einmal gezogen.
@immutable
final class MapSparkleParticle {
  /// Erzeugt ein Teilchen.
  const MapSparkleParticle({
    required this.index,
    required this.dx,
    required this.dy,
    required this.size,
    required this.duration,
  });

  /// Stelle unter den 18, bestimmt Farbe und Art.
  final int index;

  /// Waagerechter Weg am Ende.
  final double dx;

  /// Senkrechter Weg bei 55 Prozent, nach oben negativ.
  final double dy;

  /// Durchmesser eines Punkts, 4 bis 10 Pixel.
  final double size;

  /// Flugzeit dieses Teilchens.
  final Duration duration;

  /// Jedes dritte ist ein Stern (`i % 3 === 0`).
  bool get isStar => index % 3 == 0;

  /// Farbe aus der Reihe der Quelle.
  Color get color =>
      FactMapColors.sparkle[index % FactMapColors.sparkle.length];
}

/// Zieht die 18 Teilchen mit [nextDouble] (0 bis 1), wie die Quelle.
List<MapSparkleParticle> mapSparkleParticles(double Function() nextDouble) =>
    <MapSparkleParticle>[
      for (int i = 0; i < mapSparkleCount; i++)
        () {
          final double size = 4 + nextDouble() * 6;
          final double angle =
              (math.pi * 2 * i) / mapSparkleCount + nextDouble() * 0.4;
          final double distance = 40 + nextDouble() * 60;
          final int millis = 900 + (nextDouble() * 250).round();
          return MapSparkleParticle(
            index: i,
            dx: math.cos(angle) * distance,
            dy: math.sin(angle) * distance - 20,
            size: size,
            duration: Duration(milliseconds: millis),
          );
        }(),
    ];

/// Lage, Maßstab und Deckkraft eines Teilchens nach [elapsed].
({Offset offset, double scale, double opacity}) mapSparkleFrame(
  MapSparkleParticle particle,
  Duration elapsed,
) {
  final double raw = (elapsed.inMicroseconds / particle.duration.inMicroseconds)
      .clamp(0.0, 1.0);
  // `cubic-bezier(.2,.7,.3,1)` über die ganze Zeitachse.
  final double t = const Cubic(0.2, 0.7, 0.3, 1).transform(raw);
  if (t <= 0.55) {
    final double k = t / 0.55;
    return (
      offset: Offset(particle.dx * 0.7 * k, particle.dy * 0.7 * k),
      scale: 0.3 + (1.1 - 0.3) * k,
      opacity: 1,
    );
  }
  final double k = (t - 0.55) / 0.45;
  return (
    offset: Offset(
      particle.dx * (0.7 + 0.3 * k),
      particle.dy * 0.7 + (particle.dy * 0.3 + 18) * k,
    ),
    scale: 1.1 + (0.4 - 1.1) * k,
    opacity: 1 - k,
  );
}

/// Das Funkeln an der Bildschirmlage [origin].
class MapSparkleBurst extends StatefulWidget {
  /// Erzeugt das Funkeln.
  const MapSparkleBurst({
    required this.origin,
    this.nextDouble,
    this.startAt = 0,
    this.stopAt = 1,
    super.key,
  });

  /// Wo der Ballon liegt, in logischen Pixeln.
  final Offset origin;

  /// Zufallsquelle, `null` heißt `math.Random().nextDouble`.
  final double Function()? nextDouble;

  /// Bei welchem Anteil der Flugzeit es beginnt.
  final double startAt;

  /// Bei welchem Anteil es stehen bleibt; 1 heißt, es verfliegt.
  final double stopAt;

  @override
  State<MapSparkleBurst> createState() => _MapSparkleBurstState();
}

class _MapSparkleBurstState extends State<MapSparkleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<MapSparkleParticle> _particles;

  @override
  void initState() {
    super.initState();
    _particles = mapSparkleParticles(
      widget.nextDouble ?? math.Random().nextDouble,
    );
    _controller = AnimationController(
      value: widget.startAt,
      duration: mapSparkleDuration,
      vsync: this,
    );
    // Dieselbe Begründung wie in `FactCollectBurst`: nichts abzuwarten.
    unawaited(_controller.animateTo(widget.stopAt));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) => CustomPaint(
          size: Size.infinite,
          painter: _SparklePainter(
            origin: widget.origin,
            particles: _particles,
            elapsed: mapSparkleDuration * _controller.value,
          ),
        ),
      ),
    ),
  );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter({
    required this.origin,
    required this.particles,
    required this.elapsed,
  });

  final Offset origin;
  final List<MapSparkleParticle> particles;
  final Duration elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    for (final MapSparkleParticle particle in particles) {
      final frame = mapSparkleFrame(particle, elapsed);
      if (frame.opacity <= 0) {
        continue;
      }
      final Offset center = origin + frame.offset;
      final Paint glow = Paint()
        ..color = FactMapColors.sparkleGlow.withValues(
          alpha: FactMapColors.sparkleGlow.a * frame.opacity,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      final Paint fill = Paint()
        ..color = particle.color.withValues(alpha: frame.opacity);
      if (particle.isStar) {
        // `font-size: size * 2.2`, der Stern füllt rund 0,8 davon.
        final double radius = particle.size * 2.2 * 0.4 * frame.scale;
        final Path star = _star(center, radius);
        canvas
          ..drawPath(star, glow)
          ..drawPath(star, fill);
      } else {
        final double radius = particle.size / 2 * frame.scale;
        canvas
          ..drawCircle(center, radius * 1.6, glow)
          ..drawCircle(center, radius, fill);
      }
    }
  }

  /// Vier Zacken mit eingezogenen Flanken, die Form von `✦`.
  static Path _star(Offset c, double r) {
    final double inner = r * 0.28;
    final Path path = Path()..moveTo(c.dx, c.dy - r);
    for (int i = 1; i <= 8; i++) {
      final double angle = -math.pi / 2 + i * math.pi / 4;
      final double radius = i.isOdd ? inner : r;
      path.lineTo(
        c.dx + math.cos(angle) * radius,
        c.dy + math.sin(angle) * radius,
      );
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_SparklePainter old) =>
      old.elapsed != elapsed || old.origin != origin;
}
