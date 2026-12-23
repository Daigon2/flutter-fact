import 'package:fact_app/features/discovery/application/walk_trail.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/simulated_fixes.dart';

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

  test('erst 25 m sind ein Schritt, vorher ist nichts zu sehen (E-430)', () {
    final WalkTrail standing = walk(<(MapPosition, double)>[
      (start, 8),
      (north(12), 8),
      (north(24), 8),
    ]);
    expect(standing.segments.single, <MapPosition>[start]);
    expect(standing.drawable, isEmpty);

    final WalkTrail walking = standing.add(north(26), accuracyInMeters: 8);
    expect(walking.drawable.single, <MapPosition>[
      start,
      north(12),
      north(24),
      north(26),
    ]);
  });

  test('die Punkte dazwischen bleiben, Ecken werden nicht abgeschnitten', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 5),
      for (double meters = 1.2; meters < 60; meters += 1.2) (north(meters), 5),
    ]);
    final List<MapPosition> line = trail.drawable.single;
    for (int i = 1; i < line.length; i++) {
      expect(line[i - 1].distanceInMetersTo(line[i]), lessThan(8));
    }
  });

  test('eine Hausecke bleibt eine Ecke', () {
    final MapPosition corner = offsetPosition(north: 42);
    final WalkTrail trail = walk(<(MapPosition, double)>[
      for (double m = 0; m <= 42; m += 1.2) (offsetPosition(north: m), 5),
      for (double m = 0; m <= 60; m += 1.2)
        (offsetPosition(north: 42, east: m), 5),
    ]);
    final Iterable<double> toCorner = trail.drawable.single.map(
      corner.distanceInMetersTo,
    );
    expect(toCorner.reduce((double a, double b) => a < b ? a : b), lessThan(5));
  });

  test('die Linie reicht im Gehen bis fünf Meter an die Figur', () {
    WalkTrail trail = WalkTrail.empty;
    for (double meters = 0; meters < 300; meters += 1.2) {
      trail = trail.add(north(meters), accuracyInMeters: 20);
      // Bei 20 m Genauigkeit ist der erste Schritt 60 m lang.
      if (meters > 62) {
        expect(
          trail.drawable.last.last.distanceInMetersTo(north(meters)),
          lessThan(WalkTrail.minStepInMeters),
        );
      }
    }
  });

  test('im Stehen wächst die Spur kaum (E-430)', () {
    // Je eine Stunde im Stehen nach 200 m Weg, im Mittel über acht Läufe. Vor
    // P125 kamen in der Straße (10 m genau) rund 2.200 m dazu, in der Altstadt
    // (15 m genau) 3.600 m.
    for (final (double accuracy, double memory) in <(double, double)>[
      (5, 30),
      (10, 45),
      (15, 15),
      (15, 60),
    ]) {
      double grown = 0;
      for (int seed = 1; seed <= 8; seed++) {
        WalkTrail trail = WalkTrail.empty;
        for (double meters = 0; meters <= 200; meters += 1.2) {
          trail = trail.add(north(meters), accuracyInMeters: 5);
        }
        final double walked = lengthInMeters(trail.drawable);
        for (final SimulatedFix fix in simulatedFixes(
          seconds: 3600,
          accuracyInMeters: accuracy,
          memoryInSeconds: memory,
          seed: seed * 7919,
        )) {
          trail = trail.add(
            MapPosition(
              latitude: fix.at.latitude + 200 / 111195,
              longitude: fix.at.longitude,
            ),
            accuracyInMeters: accuracy,
          );
        }
        grown += lengthInMeters(trail.drawable) - walked;
        // Der echte Weg steht noch da und ist nicht herausgefallen.
        expect(trail.drawable.first.first, start);
      }
      expect(
        grown / 8,
        lessThan(1000),
        reason: 'Genauigkeit $accuracy, Trägheit $memory',
      );
    }
  });

  test('ein Sprung über 200 m beginnt ein neues Teilstück', () {
    final WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(100), 10),
      (north(301), 10),
      (north(400), 10),
    ]);
    expect(trail.drawable, <List<MapPosition>>[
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
      trail = trail.add(north(i * 30.0), accuracyInMeters: 5);
    }
    final List<MapPosition> points = trail.segments.expand((s) => s).toList();
    expect(points, hasLength(WalkTrail.maxPoints));
    expect(points.first, north(600));
    expect(points.last, north(15570));
  });

  test('ein leer gelaufenes erstes Teilstück verschwindet', () {
    WalkTrail trail = walk(<(MapPosition, double)>[
      (start, 10),
      (north(30), 10),
      (north(1000), 10),
    ]);
    for (int i = 1; i <= 499; i++) {
      trail = trail.add(north(1000 + i * 30.0), accuracyInMeters: 5);
    }
    expect(trail.segments, hasLength(1));
    expect(trail.segments.single, hasLength(WalkTrail.maxPoints));
  });
}
