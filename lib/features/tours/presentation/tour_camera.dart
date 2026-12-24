/// Die Kamerafahrten des Rundgangs.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_fit.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

const double _paddingSide = 40;

/// Platz für eine Nummer über ihrem Ort.
const double _paddingTop = 44;

/// Luft über dem Blatt, sonst liegt der südlichste Stopp auf seiner Kante.
const double _paddingBottom = 32;
const double _smallest = 80;

/// So viel Karte braucht eine Fahrt mindestens. Ist weniger frei, etwa bei
/// sehr großer Schrift, zählt der Platz neben dem Umschalter mit.
const double _smallestStage = 100;
const double _homeZoom = 17.4;
const Duration _duration = Duration(milliseconds: 700);

/// Der freie Streifen der Karte, in dem etwas zu sehen sein soll.
typedef TourMapStage = ({
  MapViewport viewport,

  /// Bis hierhin liegt oben etwas über der Karte.
  double top,

  /// So hoch ist das Blatt darunter.
  double sheet,

  /// Die Karte springt, statt zu fahren (K7).
  bool isCalm,
});

({double top, double height}) _freeStrip(TourMapStage stage) {
  final double bottom = stage.viewport.heightInScreenPixels - stage.sheet;
  final double top = math.max(0, math.min(stage.top, bottom - _smallestStage));
  return (top: top, height: math.max(1, bottom - top));
}

/// Zeigt alle [points] im freien Streifen, höchstens so nah wie [maxZoom].
MapCameraOneShot tourFitIntent({
  required List<MapPosition> points,
  required TourMapStage stage,
  required double maxZoom,
}) {
  final MapPositionRect rect = MapPositionRect.enclosingOrNull(points)!;
  final ({double top, double height}) free = _freeStrip(stage);
  // Auf einem kleinen Handy geben erst die Ränder nach, dann das Bild.
  final double height = math.max(
    math.min(_smallest, free.height * 0.8),
    free.height - _paddingTop - _paddingBottom,
  );
  final double top =
      free.top +
      (free.height - height) * _paddingTop / (_paddingTop + _paddingBottom);
  return tourSpotIntent(
    at: rect.center,
    zoom: rectFitZoom(
      rect: rect,
      viewport: MapViewport(
        widthInScreenPixels: math.max(
          _smallest,
          stage.viewport.widthInScreenPixels - 2 * _paddingSide,
        ),
        heightInScreenPixels: height,
      ),
      maxZoom: maxZoom,
    ),
    y: top + height / 2,
    stage: stage,
  );
}

/// Bringt [at] auf die Höhe [y] der Karte, sonst in die Mitte des freien
/// Streifens.
MapCameraOneShot tourSpotIntent({
  required MapPosition at,
  required double zoom,
  required TourMapStage stage,
  double? y,
}) {
  final MapViewport viewport = stage.viewport;
  final ({double top, double height}) free = _freeStrip(stage);
  final double wantedY = y ?? free.top + free.height / 2;
  // Stilpixel nach Breitengrad, Norden liegt oben: eine Welt von 512 · 2^zoom
  // Pixeln umfasst 360 Grad.
  final double degreesPerPixel =
      360 * math.cos(at.latitude * math.pi / 180) / (512 * math.pow(2, zoom));
  return MapCameraOneShot(
    change: MapCameraChange(
      center: MapPosition(
        latitude:
            at.latitude +
            (wantedY - viewport.focusYInScreenPixels) * degreesPerPixel,
        longitude: at.longitude,
      ),
      zoom: zoom,
      bearing: 0,
      pitch: 0,
    ),
    motion: _motion(isCalm: stage.isCalm),
    origin: MapCameraIntentOrigin.tours,
    freesCamera: true,
    // Der Ausschnitt ist für eine flache Karte gerechnet.
    keepsPitch: true,
  );
}

/// Ohne Standort bleibt die Karte, wo sie ist, und neigt sich wieder selbst.
MapCameraOneShot tourLeaveIntent() => MapCameraOneShot(
  change: const MapCameraChange(),
  motion: _motion(isCalm: false),
  origin: MapCameraIntentOrigin.tours,
);

/// Zurück zum eigenen Standort, die Karte folgt wieder.
MapCameraOneShot tourHomeIntent(MapPosition user, {required bool isCalm}) =>
    MapCameraOneShot(
      change: MapCameraChange(center: user, zoom: _homeZoom, bearing: 0),
      motion: _motion(isCalm: isCalm),
      origin: MapCameraIntentOrigin.tours,
      resumesFollow: true,
    );

MapCameraMotion _motion({required bool isCalm}) =>
    isCalm ? const MapCameraImmediate() : const MapCameraAnimated(_duration);

/// Die 90 % von [points], die der Mitte am nächsten liegen. Eine einzelne weit
/// entfernte Geschichte soll die Stadt nicht verkleinern (G2).
List<MapPosition> tourCityFrame(List<MapPosition> points) {
  if (points.isEmpty) {
    return points;
  }
  double middle(double Function(MapPosition at) of) {
    final List<double> sorted = points.map(of).toList()..sort();
    return sorted[sorted.length ~/ 2];
  }

  // Der Median je Achse: Den verschiebt ein Ausreißer nicht.
  final MapPosition center = MapPosition(
    latitude: middle((MapPosition at) => at.latitude),
    longitude: middle((MapPosition at) => at.longitude),
  );
  final List<(double, MapPosition)> byDistance =
      <(double, MapPosition)>[
        for (final MapPosition at in points)
          (center.distanceInMetersTo(at), at),
      ]..sort(
        ((double, MapPosition) a, (double, MapPosition) b) =>
            a.$1.compareTo(b.$1),
      );
  return <MapPosition>[
    for (final (_, MapPosition at) in byDistance.take(
      (points.length * 0.9).ceil(),
    ))
      at,
  ];
}

/// Vier Punkte, [meters] von [at] entfernt, eine Himmelsrichtung je Punkt.
List<MapPosition> tourAround(MapPosition at, double meters) {
  final double north = meters / MapPosition.earthRadiusInMeters * 180 / math.pi;
  final double east = north / math.cos(at.latitude * math.pi / 180);
  return <MapPosition>[
    MapPosition(latitude: at.latitude + north, longitude: at.longitude),
    MapPosition(latitude: at.latitude - north, longitude: at.longitude),
    MapPosition(latitude: at.latitude, longitude: at.longitude + east),
    MapPosition(latitude: at.latitude, longitude: at.longitude - east),
  ];
}
