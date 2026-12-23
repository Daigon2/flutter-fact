/// Die Kamerafahrten des Rundgangs.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_fit.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

const double _paddingTop = 130;
const double _paddingSide = 40;

/// Luft über dem Blatt, sonst liegt der südlichste Stopp auf seiner Kante.
const double _paddingBottom = 32;
const double _routeMaxZoom = 16.5;
const double _stopZoom = 17;
const double _homeZoom = 17.4;
const Duration _duration = Duration(milliseconds: 700);

MapCameraMotion _motion({required bool isCalm}) =>
    isCalm ? const MapCameraImmediate() : const MapCameraAnimated(_duration);

/// Zeigt alle [points] über einem Blatt der Höhe [sheetHeight]. Mit [isCalm]
/// springt die Karte (K7).
MapCameraOneShot tourRouteIntent({
  required List<MapPosition> points,
  required MapViewport viewport,
  required double sheetHeight,
  required bool isCalm,
}) {
  final MapPositionRect rect = MapPositionRect.enclosingOrNull(points)!;
  final double width = math.max(
    80,
    viewport.widthInScreenPixels - 2 * _paddingSide,
  );
  final double height = math.max(
    80,
    viewport.heightInScreenPixels - _paddingTop - sheetHeight - _paddingBottom,
  );
  return _over(
    rect.center,
    zoom: rectFitZoom(
      rect: rect,
      viewport: MapViewport(
        widthInScreenPixels: width,
        heightInScreenPixels: height,
      ),
      maxZoom: _routeMaxZoom,
    ),
    viewport: viewport,
    sheetHeight: sheetHeight + _paddingBottom,
    isCalm: isCalm,
  );
}

/// Zeigt einen Stopp in der freien Fläche über dem Blatt.
MapCameraOneShot tourStopIntent({
  required MapPosition stop,
  required MapViewport viewport,
  required double sheetHeight,
  required bool isCalm,
}) => _over(
  stop,
  zoom: _stopZoom,
  viewport: viewport,
  sheetHeight: sheetHeight,
  isCalm: isCalm,
);

/// Zurück zum eigenen Standort, die Karte folgt wieder.
MapCameraOneShot tourHomeIntent(MapPosition user, {required bool isCalm}) =>
    MapCameraOneShot(
      change: MapCameraChange(center: user, zoom: _homeZoom, bearing: 0),
      motion: _motion(isCalm: isCalm),
      origin: MapCameraIntentOrigin.tours,
      resumesFollow: true,
    );

MapCameraOneShot _over(
  MapPosition middle, {
  required double zoom,
  required MapViewport viewport,
  required double sheetHeight,
  required bool isCalm,
}) {
  final double free = viewport.heightInScreenPixels - _paddingTop - sheetHeight;
  final double wantedY = _paddingTop + math.max(80, free) / 2;
  // Stilpixel nach Breitengrad, Norden liegt oben: eine Welt von 512 · 2^zoom
  // Pixeln umfasst 360 Grad.
  final double degreesPerPixel =
      360 *
      math.cos(middle.latitude * math.pi / 180) /
      (512 * math.pow(2, zoom));
  return MapCameraOneShot(
    change: MapCameraChange(
      center: MapPosition(
        latitude:
            middle.latitude +
            (wantedY - viewport.focusYInScreenPixels) * degreesPerPixel,
        longitude: middle.longitude,
      ),
      zoom: zoom,
      bearing: 0,
      pitch: 0,
    ),
    motion: _motion(isCalm: isCalm),
    origin: MapCameraIntentOrigin.tours,
    freesCamera: true,
  );
}
