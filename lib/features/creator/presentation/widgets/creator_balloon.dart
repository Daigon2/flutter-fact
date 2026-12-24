import 'package:fact_app/core/symbols/symbol_painter.dart';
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
      category: category,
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
    required this.category,
    required this.metrics,
    required this.scale,
    required this.rise,
    required this.hasGround,
  });

  final Color color;
  final Color darkColor;
  final FactCategory? category;
  final FactBalloonMetrics metrics;
  final double scale;
  final double rise;
  final bool hasGround;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(scale);
    paintBalloon(
      canvas,
      color: color,
      darkColor: darkColor,
      paintMark: _paintMark,
      metrics: metrics,
      rise: rise / scale,
      hasGround: hasGround,
    );
    canvas.restore();
  }

  void _paintMark(Canvas canvas, Offset center) {
    if (category case final FactCategory category) {
      paintSymbol(
        canvas,
        category.symbol,
        center: center,
        size: metrics.symbolSize,
        colors: SymbolColors.argb(category.symbolArgb),
      );
      return;
    }
    // Das Ausrufezeichen des Logos, in dessen Schrift.
    final TextPainter mark = TextPainter(
      text: TextSpan(
        text: '!',
        style: FactTypography.emphasis.copyWith(
          fontSize: metrics.headDiameter * 0.6545,
          height: 1,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    mark
      ..paint(canvas, center - mark.size.center(Offset.zero))
      ..dispose();
  }

  /// Ein Tipp auf den Ballon gilt der Karte darunter.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_BalloonPainter old) =>
      old.color != color ||
      old.darkColor != darkColor ||
      old.category != category ||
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
