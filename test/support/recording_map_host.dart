/// Eine Karte, die nur aufschreibt, was sie zeigen soll.
library;

import 'dart:async';

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

/// Siehe Bibliothek.
class RecordingMapHost implements MapHost {
  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();
  final StreamController<MapOverlayPointTap> _points =
      StreamController<MapOverlayPointTap>.broadcast();
  final StreamController<MapPosition> _presses =
      StreamController<MapPosition>.broadcast();

  /// Alle Kamerafahrten.
  final List<MapCameraIntent> intents = <MapCameraIntent>[];

  /// Was gerade auf der Karte liegt, nach Kennung.
  final Map<String, MapOverlay> overlays = <String, MapOverlay>{};

  /// Welche Linien gerade gezeichnet sind, nach Kennung.
  final Map<String, MapRouteLine> lines = <String, MapRouteLine>{};

  /// Die Bilder, die eine Ebene benutzen darf.
  final Set<String> images = <String>{};

  @override
  MapCameraView? camera = const MapCameraView(
    center: MapPosition(latitude: 48.1374, longitude: 11.5755),
    zoom: 16,
    bearing: 0,
    pitch: 0,
  );

  @override
  MapViewport? viewport = const MapViewport(
    widthInScreenPixels: 390,
    heightInScreenPixels: 844,
  );

  @override
  bool followsUser = true;

  /// Jemand tippt einen Punkt der Karte an.
  void tap(MapOverlayPointTap tap) => _points.add(tap);

  /// Jemand drückt lange.
  void press(MapPosition position) => _presses.add(position);

  /// Die Kamera steht woanders.
  void look(MapCameraView view) {
    camera = view;
    _cameras.add(view);
  }

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  @override
  Stream<MapOverlayGroupTap> get groupTaps =>
      const Stream<MapOverlayGroupTap>.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => _points.stream;

  @override
  Stream<MapPosition> get longPresses => _presses.stream;

  @override
  void submitIntent(MapCameraIntent intent) => intents.add(intent);

  @override
  void registerOverlayImages(List<MapOverlayImage> images) =>
      this.images.addAll(images.map((MapOverlayImage image) => image.styleId));

  @override
  void setOverlay(MapOverlay overlay) => overlays[overlay.id] = overlay;

  @override
  void removeOverlay(String overlayId) => overlays.remove(overlayId);

  @override
  void setRouteLine(MapRouteLine line) => lines[line.id] = line;

  @override
  void removeRouteLine(String lineId) => lines.remove(lineId);

  @override
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions) =>
      Future<List<MapScreenPoint?>>.value(
        List<MapScreenPoint?>.filled(positions.length, null),
      );
}
