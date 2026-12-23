/// Zwischen Finger und Stelle im Bild umrechnen (F5).
library;

import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:flutter/widgets.dart';

/// Wo ein ganzes Bild mit dem Seitenverhältnis [aspect] in [area] liegt.
Rect pictureFrame(Size area, double aspect) => Alignment.center.inscribe(
  applyBoxFit(BoxFit.contain, Size(aspect, 1), area).destination,
  Offset.zero & area,
);

/// Die Stelle unter [finger], `null` neben dem Bild.
///
/// [frame] ist die Lage des Bildes ohne Zoom, [zoom] was der Betrachter daraus
/// gemacht hat.
ImagePoint? pointUnder(
  Offset finger, {
  required Rect frame,
  required Matrix4 zoom,
}) {
  final Offset spot = MatrixUtils.transformPoint(
    Matrix4.inverted(zoom),
    finger,
  );
  // Rechenreste dürfen die äußerste Ecke nicht aus dem Bild schieben.
  if (!frame.inflate(0.001).contains(spot)) {
    return null;
  }
  int share(double part) =>
      (part * ImagePoint.max).round().clamp(0, ImagePoint.max);
  return ImagePoint(
    share((spot.dx - frame.left) / frame.width),
    share((spot.dy - frame.top) / frame.height),
  );
}

/// Wo [point] gerade auf dem Bildschirm liegt.
Offset placeOf(
  ImagePoint point, {
  required Rect frame,
  required Matrix4 zoom,
}) => MatrixUtils.transformPoint(
  zoom,
  Offset(
    frame.left + frame.width * point.x / ImagePoint.max,
    frame.top + frame.height * point.y / ImagePoint.max,
  ),
);
