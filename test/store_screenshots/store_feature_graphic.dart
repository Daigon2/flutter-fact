/// Die Feature-Grafik für Google Play, 1024 x 500 Pixel (P87).
///
/// Sie besteht nur aus Teilen der App: denselben Ballons, die auf der Karte
/// stehen, und dem Satz vom Startbildschirm (`splash.pitch`). Das App-Icon
/// fehlt absichtlich, Google zeigt es direkt daneben.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:flutter/material.dart';

/// Breite und Höhe in Pixeln, von Google vorgeschrieben.
const Size storeFeatureGraphicSize = Size(1024, 500);

/// Zeichnet die Grafik links oben, ein Punkt der Grafik je Gerätepixel.
class StoreFeatureGraphic extends StatelessWidget {
  /// Erzeugt die Grafik in [language].
  const StoreFeatureGraphic({required this.language, super.key});

  /// Die Sprache des Satzes.
  final AppLanguage language;

  /// Kategorie, Fußpunkt und Größe je Ballon. Die Mitte bleibt frei, weil
  /// Google die Ränder je nach Gerät beschneidet und mittig Text steht.
  static const List<(String, Offset, double)> _balloons =
      <(String, Offset, double)>[
        ('hist', Offset(176, 440), 4.2),
        ('nat', Offset(276, 236), 2.4),
        ('kirche', Offset(82, 236), 2.4),
        ('myth', Offset(848, 440), 4.2),
        ('arch', Offset(748, 236), 2.4),
        ('geo', Offset(942, 236), 2.4),
      ];

  @override
  Widget build(BuildContext context) {
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: storeFeatureGraphicSize / pixelRatio,
          child: FittedBox(
            child: SizedBox.fromSize(
              size: storeFeatureGraphicSize,
              child: ColoredBox(
                color: const Color(0xFFF5C518),
                child: Stack(
                  children: <Widget>[
                    const Positioned.fill(
                      child: CustomPaint(painter: _BalloonPainter(_balloons)),
                    ),
                    Center(
                      child: SizedBox(
                        width: 400,
                        child: Text(
                          AppStrings.of(language).text('splash.pitch'),
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: FactTypography.displayTitle.copyWith(
                            fontSize: 42,
                            height: 1.15,
                            color: const Color(0xFF13100E),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BalloonPainter extends CustomPainter {
  const _BalloonPainter(this.balloons);

  final List<(String, Offset, double)> balloons;

  @override
  void paint(Canvas canvas, Size size) {
    const FactBalloonMetrics metrics = FactBalloonMetrics.resting;
    for (final (String key, Offset foot, double scale) in balloons) {
      canvas
        ..save()
        ..translate(foot.dx, foot.dy)
        ..scale(scale)
        ..translate(-metrics.anchor.dx, -metrics.anchor.dy);
      paintFactBalloon(canvas, factCategoryStylesByKey[key]!, metrics: metrics);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BalloonPainter oldDelegate) => false;
}
