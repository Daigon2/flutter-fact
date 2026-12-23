import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_picture.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

const MapPosition munich = MapPosition(latitude: 48.1351, longitude: 11.582);

/// 400 breit, 900 hoch; der Blickpunkt liegt bei 64 % der Höhe, also 576.
const MapViewport phone = MapViewport(
  widthInScreenPixels: 400,
  heightInScreenPixels: 900,
);

/// Meter je Grad Breite, unabhängig hergeleitet in `map_position_test.dart`.
const double _metersPerDegree = 111194.92664455873;

/// Auf 48,1° sind bei Zoom 16 rund 0,797 Meter ein Stilpixel
/// (40.075.017 m · cos(48,1351°) / (512 · 2^16)).
const double _metersPerPixel = 0.797;

MapPosition movedBy({double up = 0, double right = 0}) => MapPosition(
  latitude: munich.latitude + up * _metersPerPixel / _metersPerDegree,
  longitude:
      munich.longitude + right * _metersPerPixel / (_metersPerDegree * 0.6674),
);

bool visible(MapPosition at, {double bearing = 0, double pitch = 0}) =>
    isInPicture(
      position: at,
      view: MapCameraView(
        center: munich,
        zoom: 16,
        bearing: bearing,
        pitch: pitch,
      ),
      viewport: phone,
    );

void main() {
  test('der Blickpunkt selbst steht im Bild', () {
    expect(visible(munich), isTrue);
    expect(visible(munich, pitch: 58, bearing: 200), isTrue);
  });

  test('seitlich ist nach der halben Breite Schluss', () {
    expect(visible(movedBy(right: 165)), isTrue);
    expect(visible(movedBy(right: 185)), isFalse);
    expect(visible(movedBy(right: -165)), isTrue);
    expect(visible(movedBy(right: -185)), isFalse);
  });

  test('nach unten ist weniger Platz als nach oben', () {
    // Unter dem Blickpunkt liegen 324 Pixel, davon 170 unter Leiste und Karte.
    expect(visible(movedBy(up: -145)), isTrue);
    expect(visible(movedBy(up: -165)), isFalse);
    expect(visible(movedBy(up: 455)), isTrue);
    expect(visible(movedBy(up: 480)), isFalse);
  });

  test('dreht die Karte, dreht die Rechnung mit', () {
    // Blick nach Osten: was im Osten liegt, steht jetzt oben.
    expect(visible(movedBy(right: 400)), isFalse);
    expect(visible(movedBy(right: 400), bearing: 90), isTrue);
    expect(visible(movedBy(right: -400), bearing: 90), isFalse);
  });

  test('geneigt rückt die Ferne zusammen, und hinter der Kamera steht '
      'nichts', () {
    expect(visible(movedBy(up: 900)), isFalse);
    expect(visible(movedBy(up: 900), pitch: 58), isTrue);
    expect(visible(movedBy(up: -3000), pitch: 58), isFalse);
  });
}
