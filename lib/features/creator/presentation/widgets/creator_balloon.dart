import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/balloon_painter.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';

/// Der eigene Ballon (P107): rot mit Ausrufezeichen, solange die Geschichte
/// keine Kategorie hat, sonst in deren Farbe. Derselbe Pinsel wie auf der
/// Karte.
///
/// Reine Zierde: was er bedeutet, steht immer auch als Text da. Darum weder
/// Semantik noch Tippfläche.
class CreatorBalloon extends StatelessWidget {
  /// Erzeugt den Ballon mit einem Kopf von [headSize] Punkten.
  const CreatorBalloon({
    required this.headSize,
    this.category,
    this.isGlowing = true,
    this.hasGround = true,
    this.rise = 0,
    this.paleness = 0,
    super.key,
  });

  /// Durchmesser des Kopfes.
  final double headSize;

  /// Die Kategorie, `null` für das Ausrufezeichen.
  final FactCategory? category;

  /// Mit Schein wie ein Ballon in der Nähe.
  final bool isGlowing;

  /// Ob er einen Schatten auf den Boden wirft.
  final bool hasGround;

  /// Um so viele Punkte steht der Kopf höher. Die Schnur bleibt am Boden.
  final double rise;

  /// 0 in voller Farbe, 1 blass: noch nicht freigegeben.
  final double paleness;

  FactBalloonMetrics get _metrics => isGlowing
      ? const FactBalloonMetrics(emphasis: 1)
      : FactBalloonMetrics.resting;

  double get _scale => headSize / _metrics.headDiameter;

  /// Wie groß die Zeichnung ohne [rise] ist.
  Size get size => _metrics.size * _scale;

  /// Wo der Ballon den Boden berührt, von oben gemessen.
  double get groundY =>
      (_metrics.height - factBalloonGroundShadowHeight / 2) * _scale;

  /// Die Mitte des Kopfes ohne [rise], von oben gemessen.
  double get headY => _metrics.headCenter.dy * _scale;

  _BalloonPainter _painter(FactColors colors) {
    final FactCategory? category = this.category;
    return _BalloonPainter(
      color: category == null ? colors.red : Color(category.colorArgb),
      darkColor: category == null
          ? colors.redDark
          : Color(category.darkColorArgb),
      glyph: category?.emoji ?? '!',
      metrics: _metrics,
      scale: _scale,
      rise: rise,
      hasGround: hasGround,
    );
  }

  // Zur Farbe des Papiers hin, in beiden Modi: entsättigt würde aus Rot Braun,
  // und zum dunklen Blatt hin verschwände er.
  ColorFilter get _pale => ColorFilter.mode(
    FactColors.light.bg.withValues(alpha: 0.55 * paleness),
    BlendMode.srcATop,
  );

  /// Malt ihn ohne Widget, für ein Bild in der Karte.
  void paintOn(Canvas canvas, FactColors colors) {
    canvas.saveLayer(null, Paint()..colorFilter = paleness == 0 ? null : _pale);
    _painter(colors).paint(canvas, size);
    canvas.restore();
  }

  @override
  Widget build(BuildContext context) {
    final Widget drawing = CustomPaint(
      size: size,
      painter: _painter(context.factColors),
    );
    return paleness == 0
        ? drawing
        : ColorFiltered(colorFilter: _pale, child: drawing);
  }
}

class _BalloonPainter extends CustomPainter {
  const _BalloonPainter({
    required this.color,
    required this.darkColor,
    required this.glyph,
    required this.metrics,
    required this.scale,
    required this.rise,
    required this.hasGround,
  });

  final Color color;
  final Color darkColor;
  final String glyph;
  final FactBalloonMetrics metrics;
  final double scale;
  final double rise;
  final bool hasGround;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(scale);
    final bool isMark = glyph == '!';
    paintBalloon(
      canvas,
      color: color,
      darkColor: darkColor,
      glyph: glyph,
      glyphStyle: isMark
          ? FactTypography.emphasis.copyWith(color: const Color(0xFFFFFFFF))
          : const TextStyle(color: Color(0xFF000000)),
      glyphScale: isMark ? 1.7 : 1.3,
      metrics: metrics,
      rise: rise / scale,
      hasGround: hasGround,
    );
    canvas.restore();
  }

  /// Ein Tipp auf den Ballon gilt der Karte darunter.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.color != color ||
      old.darkColor != darkColor ||
      old.glyph != glyph ||
      old.metrics != metrics ||
      old.scale != scale ||
      old.rise != rise ||
      old.hasGround != hasGround;
}

/// Der Ring am Boden: genau diese Stelle ist gemeint.
class CreatorGroundRing extends CustomPainter {
  /// Malt ihn um [center].
  const CreatorGroundRing(this.center);

  /// Die Stelle.
  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect ring = Rect.fromCenter(center: center, width: 30, height: 22);
    canvas
      ..drawOval(
        ring,
        Paint()
          ..color = const Color(0x66000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      )
      ..drawOval(
        ring,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(CreatorGroundRing old) => old.center != center;
}
