/// Der gemeinsame Pinsel für Rahmen und fertiges Foto (P127, F6).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fact_app/services/photos/photo_crop.dart';

/// Zeichnet den Ausschnitt [crop] von [picture] auf eine Fläche von [size].
/// [picture] darf kleiner sein als das Bild, in dessen Maßen [crop] rechnet.
///
/// Dieselbe Funktion zeichnet den Rahmen beim Zuschneiden und das fertige Bild.
/// Was jemand sieht, ist damit auch das, was hinausgeht.
void paintPhotoCrop(
  ui.Canvas canvas,
  ui.Size size,
  ui.Image picture,
  PhotoCrop crop,
) {
  final double scale = size.width / crop.width;
  canvas
    ..save()
    ..clipRect(ui.Offset.zero & size)
    // Durchsichtiges würde im JPEG schwarz.
    ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
    ..scale(scale)
    ..translate(-crop.left, -crop.top)
    ..translate(crop.turnedWidth / 2, crop.turnedHeight / 2)
    ..rotate(crop.turns * math.pi / 2)
    ..translate(-crop.pictureWidth / 2, -crop.pictureHeight / 2)
    ..drawImageRect(
      picture,
      ui.Rect.fromLTWH(
        0,
        0,
        picture.width.toDouble(),
        picture.height.toDouble(),
      ),
      ui.Rect.fromLTWH(
        0,
        0,
        crop.pictureWidth.toDouble(),
        crop.pictureHeight.toDouble(),
      ),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    )
    ..restore();
}
