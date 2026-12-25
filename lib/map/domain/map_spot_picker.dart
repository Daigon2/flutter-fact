/// Eine zweite Karte, auf der man mit fester Nadel eine Stelle wählt (P99).
///
/// Sie hat eine eigene, kleine Steuerung und hängt **nicht** an der
/// `MapHostRegistry`. Dort ist Platz für genau eine Karte: meldete sich diese
/// an, verlöre die Hauptkarte darunter Kamera, Ballons und Tipps und bekäme sie
/// beim Schließen nicht zurück, weil ihr `initState` längst vorbei ist.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';

/// Der Weg zur echten Karte.
abstract interface class MapSpotDriver {
  /// Fährt oder springt nach [view]. Fertig, sobald die Fahrt endet, auch wenn
  /// ein Finger sie anhält.
  Future<void> show(MapCameraView view, {required bool animated});

  /// Wie [at] auf der Karte heißt, `null` ohne Auskunft oder sobald
  /// [isCurrent] verneint. Aus dem, was die Karte schon geladen hat, ohne
  /// Anfrage (P107).
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  });
}

/// Wohin die Nadel gerade zeigt.
final class MapSpotPicker {
  /// Beginnt bei [initialView].
  MapSpotPicker(this.initialView) : _view = initialView;

  /// Wo die Karte erscheint.
  final MapCameraView initialView;

  final StreamController<MapCameraView> _settled =
      StreamController<MapCameraView>.broadcast();

  final StreamController<bool> _moving = StreamController<bool>.broadcast();

  final StreamController<void> _drawn = StreamController<void>.broadcast();

  MapSpotDriver? _driver;
  MapCameraView _view;
  bool _isMoving = false;
  MapCameraView? _target;
  MapCameraView? _reported;

  /// Die Kamera unter der Nadel. Während einer Fahrt schon das Ziel, damit
  /// zwei schnelle Tipps auf „nach Norden“ auch zwei Schritte sind.
  MapCameraView get view => _target ?? _view;

  /// Jede Stelle, an der die Karte zur Ruhe kommt. Nicht jede Bewegung: davon
  /// kommen bis zu 60 in der Sekunde, und ein Vorleser käme nicht mit.
  Stream<MapCameraView> get settled => _settled.stream;

  /// Ob sich die Karte gerade bewegt, bei jedem Wechsel. Solange hebt sich der
  /// Ballon (P107).
  Stream<bool> get moving => _moving.stream;

  /// Jedes Mal, wenn die Karte fertig gezeichnet ist. Ihre Kamera steht viel
  /// früher, und bis dahin ist die Fläche einfarbig (P146).
  Stream<void> get drawn => _drawn.stream;

  /// Ob die Karte noch dort steht, wo sie erschien.
  bool get isUntouched => _isSame(view, initialView);

  /// Eine Karte ist da.
  void attach(MapSpotDriver driver) {
    _driver = driver;
    if (!isUntouched) {
      unawaited(driver.show(view, animated: false));
    }
  }

  /// Die Karte ist weg, aber nur, wenn es noch dieselbe war.
  void detach(MapSpotDriver driver) {
    if (identical(_driver, driver)) {
      _driver = null;
    }
  }

  /// Die Karte meldet ihre Kamera.
  void handleMove(MapCameraView view) {
    _view = view;
    _setMoving(true);
  }

  /// Die Karte steht still. Steht sie nicht am Ziel, ist die Fahrt vorbei, auch
  /// wenn ihr Ende nie gemeldet wird: es gilt, was unter der Nadel liegt.
  void handleIdle() {
    _setMoving(false);
    final MapCameraView? target = _target;
    if (target != null && !_isSame(_view, target)) {
      _target = null;
    }
    _report();
  }

  /// Die Karte hat alles gezeichnet, was zu sehen ist.
  void handleDrawn() {
    if (!_drawn.isClosed) {
      _drawn.add(null);
    }
  }

  /// Bringt [target] unter die Nadel.
  Future<void> show(MapCameraView target, {required bool animated}) async {
    final MapSpotDriver? driver = _driver;
    if (driver == null) {
      _view = target;
      _report();
      return;
    }
    _target = target;
    _report();
    try {
      await driver.show(target, animated: animated);
    } finally {
      // Nur das eigene Ziel: eine neuere Fahrt hat inzwischen ein anderes.
      if (identical(_target, target)) {
        _target = null;
        _report();
      }
    }
  }

  /// Wie die Stelle unter der Nadel heißt, `null` ohne Karte, ohne Auskunft
  /// oder wenn die Karte inzwischen woanders steht (P107).
  Future<MapSpotName?> nameHere(String languageCode) async {
    final MapCameraView asked = view;
    bool isCurrent() => !_settled.isClosed && _isSame(view, asked);
    final MapSpotName? name = await _driver?.nameAt(
      asked.center,
      languageCode: languageCode,
      isCurrent: isCurrent,
    );
    return isCurrent() ? name : null;
  }

  /// Schließt die Ströme.
  void dispose() {
    _driver = null;
    unawaited(_drawn.close());
    unawaited(_moving.close());
    unawaited(_settled.close());
  }

  void _setMoving(bool value) {
    if (_isMoving != value && !_moving.isClosed) {
      _isMoving = value;
      _moving.add(value);
    }
  }

  void _report() {
    final MapCameraView now = view;
    final MapCameraView? reported = _reported;
    if (_settled.isClosed || (reported != null && _isSame(now, reported))) {
      return;
    }
    _reported = now;
    _settled.add(now);
  }

  /// Gleich bis auf den Rundungsrest, den die Karte beim Umrechnen lässt.
  static bool _isSame(MapCameraView a, MapCameraView b) =>
      a.center.distanceInMetersTo(b.center) < 0.5 &&
      (a.zoom - b.zoom).abs() < 0.01;
}

/// Die vier Richtungen der Tasten. Norden ist immer oben, die Karte dreht sich
/// hier nicht.
enum MapSpotDirection {
  /// Nach oben.
  north,

  /// Nach rechts.
  east,

  /// Nach unten.
  south,

  /// Nach links.
  west,
}

/// Die größte Zoomstufe, wie auf der Hauptkarte.
const double mapSpotMaxZoom = 20;

/// Weiter als hier endet die Kugel auf der Karte.
const double _maxLatitude = 85;

/// Wie viele Bildpunkte ein Schritt höchstens misst.
const double _stepInScreenPixels = 100;

/// Wie weit ein Tipp auf eine Richtungstaste führt: höchstens hundert
/// Bildpunkte, abgerundet auf 1, 2 oder 5 mal eine Zehnerpotenz.
double mapSpotStepInMeters(MapCameraView view) {
  // Web-Mercator mit Kacheln von 512 Punkten, wie MapLibre rechnet.
  final double metersPerPixel =
      2 *
      math.pi *
      6378137 *
      math.cos(view.center.latitude * math.pi / 180) /
      (512 * math.pow(2, view.zoom));
  final double most = metersPerPixel * _stepInScreenPixels;
  final double power = math
      .pow(10, (math.log(most) / math.ln10).floor())
      .toDouble();
  final double leading = most / power;
  return power *
      (leading >= 5
          ? 5
          : leading >= 2
          ? 2
          : 1);
}

/// [view], einen Schritt in [direction] weiter.
MapCameraView mapSpotStepped(MapCameraView view, MapSpotDirection direction) {
  final double degrees =
      mapSpotStepInMeters(view) /
      MapPosition.earthRadiusInMeters *
      180 /
      math.pi;
  final MapPosition from = view.center;
  final double eastward =
      degrees / math.cos(from.latitude * math.pi / 180).abs();
  return _at(view, switch (direction) {
    MapSpotDirection.north => MapPosition(
      latitude: math.min(from.latitude + degrees, _maxLatitude),
      longitude: from.longitude,
    ),
    MapSpotDirection.south => MapPosition(
      latitude: math.max(from.latitude - degrees, -_maxLatitude),
      longitude: from.longitude,
    ),
    MapSpotDirection.east => MapPosition(
      latitude: from.latitude,
      longitude: _wrapped(from.longitude + eastward),
    ),
    MapSpotDirection.west => MapPosition(
      latitude: from.latitude,
      longitude: _wrapped(from.longitude - eastward),
    ),
  }, view.zoom);
}

/// [view], um [steps] Zoomstufen näher, bei negativen weiter weg.
MapCameraView mapSpotZoomed(MapCameraView view, double steps) =>
    _at(view, view.center, (view.zoom + steps).clamp(0, mapSpotMaxZoom));

double _wrapped(double longitude) => (longitude + 180) % 360 - 180;

MapCameraView _at(MapCameraView view, MapPosition center, double zoom) =>
    MapCameraView(
      center: center,
      zoom: zoom,
      bearing: view.bearing,
      pitch: view.pitch,
    );
