/// Himmelsverlauf und Vignette über der Karte (P65,
/// `screen-map.jsx:5001-5017`).
///
/// Zwei Flächen der Quelle, hier ein Zeichner: oben ein dunstiger Himmel, der
/// bei 58 % der Höhe ausläuft, und eine elliptische Vignette, die die Ränder
/// abdunkelt und die Mitte frei lässt. Beide ohne Zeigerereignisse
/// (`pointerEvents:'none'`), hier ein [IgnorePointer].
///
/// ## Wo sie im Stapel liegt, und die eine Abweichung
///
/// In der Quelle liegen beide auf `zIndex:1` über dem Kartencontainer, also
/// **über allen Ballons**, denn die DOM-Marker hängen im Container auf 0.
/// Hier liegt die Fläche unmittelbar über der Kartenfläche und unter den
/// Flutter-Überlagerungen. Die Ballons im Kartenbild liegen damit wie in der
/// Quelle darunter, die lebenden Ballons in den 150 Metern und die Figur
/// darüber. Ein naher Ballon am oberen Rand steht also klar statt im Dunst;
/// Figur, Karte unten und Pillen gehören in der Quelle ohnehin über die
/// Fläche (`zIndex` 45 bis 90).
///
/// Keine Bewegung, also nichts für „Bewegung reduzieren“.
library;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:flutter/material.dart';

/// Himmel und Vignette, über die ganze Fläche.
class MapAtmosphere extends StatelessWidget {
  /// Erzeugt die Fläche.
  const MapAtmosphere({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: MapAtmospherePainter(
          FactMapColors.of(Theme.of(context).brightness),
        ),
      ),
    ),
  );
}

/// Das Rechteck, in dem die Ellipse der Vignette liegt.
///
/// `radial-gradient(ellipse 70% 55% at 50% 52%, …)`: die Halbachsen sind
/// Anteile von Breite und Höhe, der Mittelpunkt liegt bei 52 % der Höhe. Der
/// letzte Farbhalt sitzt auf dem Rand der Ellipse, außerhalb gilt seine Farbe
/// weiter.
Rect mapVignetteOval(Size size, FactMapColors colors) => Rect.fromCenter(
  center: FactMapColors.vignetteCenter.alongSize(size),
  width: 2 * colors.vignetteRadiusX * size.width,
  height: 2 * colors.vignetteRadiusY * size.height,
);

/// Malt Himmel und Vignette in der Reihenfolge der Quelle: erst den Himmel,
/// dann die Vignette darüber (`:5003` vor `:5011`).
@immutable
class MapAtmospherePainter extends CustomPainter {
  /// Erzeugt den Zeichner für eine Fassung.
  const MapAtmospherePainter(this.colors);

  /// Die Farben, hell oder dunkel.
  final FactMapColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.sky,
          stops: FactMapColors.skyStops,
        ).createShader(area),
    );

    // Eine Ellipse als Kreis mit gestauchter Höhe: Flutters Radialverlauf
    // ist kreisrund, also wird die Leinwand um den Mittelpunkt gestreckt.
    final Rect oval = mapVignetteOval(size, colors);
    final double radius = oval.width / 2;
    final double stretch = oval.height / oval.width;
    canvas
      ..save()
      ..translate(oval.center.dx, oval.center.dy)
      ..scale(1, stretch);
    final Rect stretched = Rect.fromLTRB(
      -oval.center.dx,
      -oval.center.dy / stretch,
      size.width - oval.center.dx,
      (size.height - oval.center.dy) / stretch,
    );
    canvas
      ..drawRect(
        stretched,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              colors.vignetteEdge.withAlpha(0),
              colors.vignetteEdge,
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(MapAtmospherePainter oldDelegate) =>
      oldDelegate.colors != colors;
}
