import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:flutter/widgets.dart';

/// Ein Bild aus dem Bundle über einem Farbverlauf, `url(…) center/cover,
/// linear-gradient(140deg, …)` im Prototyp (`daily-story.jsx:124`).
///
/// Ohne Bild, oder wenn es sich nicht lesen lässt, bleibt der Verlauf stehen.
class PictureOverGradient extends StatelessWidget {
  /// Erzeugt die Fläche.
  const PictureOverGradient({
    required this.start,
    required this.end,
    this.asset,
    super.key,
  });

  /// Anfang des Verlaufs, oben links.
  final Color start;

  /// Ende des Verlaufs, unten rechts.
  final Color end;

  /// Der Pfad im Bundle, `null` ohne Bild.
  final String? asset;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final ends = cssLinearGradientEnds(
        angleDegrees: 140,
        box: constraints.biggest.isFinite ? constraints.biggest : Size.zero,
      );
      final String? path = asset;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: ends.begin,
            end: ends.end,
            colors: <Color>[start, end],
          ),
        ),
        child: SizedBox.expand(
          child: path == null
              ? null
              : Image.asset(
                  path,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
        ),
      );
    },
  );
}
