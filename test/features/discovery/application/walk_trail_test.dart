import 'package:fact_app/features/discovery/application/walk_trail.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const MapPosition start = MapPosition(latitude: 48.1374, longitude: 11.5755);

  /// [meters] nördlich von [start]; ein Breitengrad sind rund 111,2 km.
  MapPosition north(double meters) => MapPosition(
    latitude: start.latitude + meters / 111195,
    longitude: start.longitude,
  );

  WalkTrail walk(List<(MapPosition, double)> fixes) {
    WalkTrail trail = WalkTrail.empty;
    for (final (MapPosition at, double accuracy) in fixes) {
      trail = trail.add(at, accuracyInMeters: accuracy);
    }
    return trail;
  }

  test('nur Ortungen bis 30 m Genauigkeit zählen', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 30),
      (north(20), 31),
      (north(40), 12),
    ]);
    expect(trail.segments, <List<MapPosition>>[
      <MapPosition>[start, north(40)],
    ]);
  });

  test('unter 5 m Abstand kommt kein Punkt dazu', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(4.9), 10),
      (north(5.1), 10),
    ]);
    expect(trail.segments.single, <MapPosition>[start, north(5.1)]);
  });

  test('ein Sprung über 200 m beginnt ein neues Teilstück', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(100), 10),
      (north(301), 10),
      (north(400), 10),
    ]);
    expect(trail.segments, <List<MapPosition>>[
      <MapPosition>[start, north(100)],
      <MapPosition>[north(301), north(400)],
    ]);
  });

  test('genau 200 m sind noch kein Sprung', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(200), 10),
    ]);
    expect(trail.segments.single, hasLength(2));
  });

  test('gezeichnet wird nur ein Teilstück mit zwei Punkten', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(500), 10),
    ]);
    expect(trail.segments, hasLength(2));
    expect(trail.drawable, isEmpty);
  });

  test('höchstens 500 Punkte, die ältesten fallen weg', () {
    WalkTrail trail = WalkTrail.empty;
    for (int i = 0; i < 520; i++) {
      trail = trail.add(north(i * 10.0), accuracyInMeters: 5);
    }
    final List<MapPosition> points = trail.segments.expand((s) => s).toList();
    expect(points, hasLength(WalkTrail.maxPoints));
    expect(points.first, north(200));
    expect(points.last, north(5190));
  });

  test('ein leer gelaufenes erstes Teilstück verschwindet', () {
    WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(10), 10),
      (north(1000), 10),
    ]);
    for (int i = 1; i <= 499; i++) {
      trail = trail.add(north(1000 + i * 10.0), accuracyInMeters: 5);
    }
    expect(trail.segments, hasLength(1));
    expect(trail.segments.single, hasLength(WalkTrail.maxPoints));
  });
}
