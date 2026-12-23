import 'dart:async';

import 'package:flutter/material.dart';

/// Zoom und Lage eines Bildes in einem `InteractiveViewer`, auch per Knopf.
///
/// Gemeinsam für „Damals & Heute“ und die Bildrätsel.
final class PictureZoom extends TransformationController {
  /// Erzeugt den Zoom bei einfacher Größe.
  PictureZoom({required TickerProvider vsync}) {
    _run = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 220),
    )..addListener(_follow);
  }

  /// So weit lässt sich hineinzoomen.
  static const double maxScale = 4;

  late final AnimationController _run;
  Animation<Matrix4>? _path;

  /// Die Größe des Feldes, in dem das Bild liegt.
  Size size = Size.zero;

  /// Wie weit gerade hineingezoomt ist, 1 bis [maxScale].
  double get scale => value.getMaxScaleOnAxis();

  void _follow() {
    if (_path case final Animation<Matrix4> path) {
      value = path.value;
    }
  }

  /// Zoomt auf [wanted], der Punkt [around] bleibt, wo er ist. Ohne ihn bleibt
  /// die Mitte.
  void zoomTo(double wanted, {required bool animate, Offset? around}) {
    final double scale = wanted.clamp(1, maxScale);
    final Offset fixed = around ?? size.center(Offset.zero);
    final Offset inPicture = toScene(fixed);
    // Der Rand des Bildes darf nicht ins Feld wandern.
    final double left = (fixed.dx - inPicture.dx * scale).clamp(
      size.width * (1 - scale),
      0,
    );
    final double top = (fixed.dy - inPicture.dy * scale).clamp(
      size.height * (1 - scale),
      0,
    );
    final Matrix4 target = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(left, top, 0);
    if (!animate) {
      _run.stop();
      value = target;
      return;
    }
    _path = Matrix4Tween(
      begin: value,
      end: target,
    ).chain(CurveTween(curve: Curves.easeOut)).animate(_run);
    unawaited(_run.forward(from: 0));
  }

  /// Hält eine laufende Bewegung an, etwa weil ein Finger das Bild greift.
  void stop() => _run.stop();

  /// Zurück auf einfache Größe, ohne Bewegung.
  void reset() {
    _run.stop();
    value = Matrix4.identity();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }
}

/// Ein runder Knopf am oder auf dem Bild, auf jedem Grund lesbar.
class PictureButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PictureButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Das Zeichen.
  final IconData icon;

  /// Was er tut, für Bildschirmleser und als Hinweis.
  final String label;

  /// Der Tipp.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    icon: Icon(icon, size: 22),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      backgroundColor: const Color(0xCC000000),
      foregroundColor: const Color(0xFFFFFFFF),
    ),
  );
}
