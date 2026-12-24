import 'dart:async';

import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_palette.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';

/// Die Kurve der Quelle für Spot und Blase, `cubic-bezier(.2,.8,.2,1)`.
const Cubic tutorialEase = Cubic(0.2, 0.8, 0.2, 1);

/// Wie lange der Spot zum nächsten Ziel gleitet, `.45s` (`screen-tour.jsx:317`).
const Duration tutorialSpotGlide = Duration(milliseconds: 450);

/// Eine Pulsperiode des Rings, `tour-ring-pulse 1.8s` (`:340`).
const Duration tutorialRingPulse = Duration(milliseconds: 1800);

/// Verdunkler mit Loch, Ring und gegebenenfalls Muster-Ballon.
///
/// In der Quelle ist das Loch das Element selbst und die Maske sein
/// riesiger Schatten (`box-shadow: 0 0 0 200vmax`, `:332`). Hier malt ein
/// `CustomPainter` die Maske mit einem ausgesparten abgerundeten Rechteck;
/// das Ergebnis ist dasselbe, aber ohne einen Schatten von 200 Bildschirmen.
///
/// Ohne [spot] liegt die Maske vollflächig, und es gibt keinen Ring
/// (`s.none`, `:338`).
class TutorialSpotlight extends StatelessWidget {
  /// Erzeugt den Verdunkler.
  const TutorialSpotlight({
    required this.spot,
    required this.demoBalloon,
    required this.reduceMotion,
    super.key,
  });

  /// Kennung des Rings, für Tests.
  static const Key ringKey = Key('tour-ring');

  /// Kennung des Muster-Ballons, für Tests.
  static const Key demoBalloonKey = Key('tour-demo-balloon');

  /// Das Loch, oder `null`.
  final TutorialSpot? spot;

  /// Ob im Loch ein Muster-Ballon liegt.
  final bool demoBalloon;

  /// „Bewegung reduzieren“: kein Gleiten, kein Pulsieren.
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final TutorialSpot? target = spot;
    if (target == null) {
      return const IgnorePointer(
        child: ColoredBox(color: TutorialPalette.mask),
      );
    }
    return IgnorePointer(
      child: TweenAnimationBuilder<Rect?>(
        tween: RectTween(end: target.rect),
        duration: reduceMotion ? Duration.zero : tutorialSpotGlide,
        curve: tutorialEase,
        builder: (BuildContext context, Rect? rect, Widget? _) {
          final Rect hole = rect ?? target.rect;
          final double radius = hole.shortestSide / 2;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(painter: _MaskPainter(hole, radius)),
              if (demoBalloon)
                Positioned.fromRect(
                  rect: hole,
                  child: const _DemoBalloon(
                    key: TutorialSpotlight.demoBalloonKey,
                  ),
                ),
              Positioned.fromRect(
                // `inset: -3` (`:339`), also 3 Punkte außerhalb des Lochs.
                rect: hole.inflate(3),
                // Ein `BoxShadow` füllt in Flutter auch das Innere der Form,
                // `box-shadow` im Browser nicht. Ohne den Ausschnitt wäre das
                // Loch rot (E-111).
                child: ClipPath(
                  clipper: _OutsideHoleClipper(radius),
                  child: _Ring(
                    key: TutorialSpotlight.ringKey,
                    radius: radius + 3,
                    reduceMotion: reduceMotion,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MaskPainter extends CustomPainter {
  const _MaskPainter(this.hole, this.radius);

  final Rect hole;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(radius)));
    canvas.drawPath(path, Paint()..color = TutorialPalette.mask);
  }

  @override
  bool shouldRepaint(_MaskPainter oldDelegate) =>
      oldDelegate.hole != hole || oldDelegate.radius != radius;
}

/// Alles außer dem Loch, mit Platz für den Schein nach außen.
class _OutsideHoleClipper extends CustomClipper<Path> {
  const _OutsideHoleClipper(this.holeRadius);

  final double holeRadius;

  /// Mehr als der weiteste Schein (26 Unschärfe).
  static const double _glow = 80;

  @override
  Path getClip(Size size) {
    final Rect ring = Offset.zero & size;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(ring.inflate(_glow))
      // Der Ring liegt 3 Punkte außerhalb des Lochs.
      ..addRRect(
        RRect.fromRectAndRadius(ring.deflate(3), Radius.circular(holeRadius)),
      );
  }

  @override
  bool shouldReclip(_OutsideHoleClipper oldClipper) =>
      oldClipper.holeRadius != holeRadius;
}

/// Der pulsierende Ring, `tour-ring-pulse` (`index.html:89`).
class _Ring extends StatefulWidget {
  const _Ring({required this.radius, required this.reduceMotion, super.key});

  final double radius;
  final bool reduceMotion;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    duration: tutorialRingPulse ~/ 2,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Ring oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      _sync();
    }
  }

  void _sync() {
    if (widget.reduceMotion) {
      _pulse
        ..stop()
        ..value = 0;
    } else {
      unawaited(_pulse.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (BuildContext context, Widget? _) {
        final double t = Curves.easeInOut.transform(_pulse.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: TutorialPalette.accent, width: 2.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Color.lerp(
                  TutorialPalette.ringGlowNear,
                  TutorialPalette.ringGlowNearPeak,
                  t,
                )!,
                spreadRadius: 3 + 4 * t,
              ),
              BoxShadow(
                color: Color.lerp(
                  TutorialPalette.ringGlowFar,
                  TutorialPalette.ringGlowFarPeak,
                  t,
                )!,
                blurRadius: 18 + 8 * t,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Der Muster-Ballon im Loch, `TutorialDemoBalloon` (`screen-tour.jsx:60-82`).
///
/// Ein heller Grund, darauf Kopf, Schnur und Bodenschatten in der Farbe der
/// Kategorie Geschichte. Ohne das Schweben der Quelle (`authFloat`): der
/// Spot misst ohnehin alle 120 ms nach, und ein schwebender Ballon in einem
/// stehenden Kreis ist eine zweite Bewegung ohne Aussage.
class _DemoBalloon extends StatelessWidget {
  const _DemoBalloon({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: Alignment(0, -0.1),
          colors: <Color>[Color(0x8CFFFFFF), Color(0x26FFFFFF)],
          stops: <double>[0, 0.7],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Color(FactCategory.hist.colorArgb),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x59FFFFFF), width: 2),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(FactCategory.hist.darkColorArgb),
                    offset: const Offset(0, 2),
                  ),
                  const BoxShadow(
                    color: Color(0x73000000),
                    offset: Offset(0, 3),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: SymbolIcon(
                FactCategory.hist.symbol,
                size: 34 * symbolInBalloon,
                colors: SymbolColors.argb(FactCategory.hist.symbolArgb),
              ),
            ),
            Container(
              width: 2,
              height: 34,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xCCE8380D), Color(0x11E8380D)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
