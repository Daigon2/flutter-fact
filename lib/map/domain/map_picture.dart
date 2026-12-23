/// Ob ein Ort gerade im Bild der Karte steht, gerechnet ohne das Karten-SDK.
///
/// Das SDK beantwortet dieselbe Frage genauer (`MapHost.projectToScreen`), aber
/// erst einen Umlauf über den Plattformkanal später. Der Karten-Host entscheidet
/// in dem Moment, in dem eine Ortung eintrifft, und dafür reicht diese Rechnung.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

/// Was seitlich noch als Rand gilt, in Stilpixeln: die halbe Figur.
const double pictureMarginSide = 24;

/// Oben liegen Stadt, Coins und Level über der Karte.
const double pictureMarginTop = 110;

/// Unten liegen die Tab-Leiste und die Karte zum Ballon über der Karte.
const double pictureMarginBottom = 170;

/// Ob [position] bei dieser Kamera zwischen den Rändern im Bild steht.
///
/// Lochkamera über der Ebene mit der Brennweite 1,5 Bildhöhen, dasselbe Modell
/// wie in `map_camera_horizon.dart`. Der Punkt, auf den die Kamera schaut, liegt
/// auf [MapViewport.focusYInScreenPixels].
bool isInPicture({
  required MapPosition position,
  required MapCameraView view,
  required MapViewport viewport,
}) {
  final ({double x, double y})? at = picturePointOf(
    position: position,
    view: view,
    viewport: viewport,
  );
  return at != null &&
      at.x >= pictureMarginSide &&
      at.x <= viewport.widthInScreenPixels - pictureMarginSide &&
      at.y >= pictureMarginTop &&
      at.y <= viewport.heightInScreenPixels - pictureMarginBottom;
}

/// Wo [position] bei dieser Kamera im Bild steht, in Stilpixeln, oder `null`
/// hinter der Kamera. Auch außerhalb des Bildes.
({double x, double y})? picturePointOf({
  required MapPosition position,
  required MapCameraView view,
  required MapViewport viewport,
}) {
  // Eine Welt von 512 · 2^zoom Stilpixeln umfasst 360 Längengrad, dieselbe
  // Kachelgröße wie in `map_camera_fit.dart`.
  final double pixelsPerDegree = 512 * math.pow(2, view.zoom) / 360;
  final double latitude = view.center.latitude * math.pi / 180;
  final double degreesEast =
      (position.longitude - view.center.longitude + 540) % 360 - 180;
  final double east = degreesEast * pixelsPerDegree;
  final double north =
      (position.latitude - view.center.latitude) *
      pixelsPerDegree /
      math.cos(latitude);

  final double bearing = view.bearing * math.pi / 180;
  final double right = east * math.cos(bearing) - north * math.sin(bearing);
  final double ahead = east * math.sin(bearing) + north * math.cos(bearing);

  final double pitch = view.pitch * math.pi / 180;
  final double distance = 1.5 * viewport.heightInScreenPixels;
  final double depth = distance + ahead * math.sin(pitch);
  if (depth <= 0) {
    return null;
  }
  return (
    x: viewport.widthInScreenPixels / 2 + right * distance / depth,
    y:
        viewport.focusYInScreenPixels -
        ahead * math.cos(pitch) * distance / depth,
  );
}
