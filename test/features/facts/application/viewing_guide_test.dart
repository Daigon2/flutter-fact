import 'dart:math' as math;

import 'package:fact_app/features/facts/application/viewing_guide.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Pfeil zum Standpunkt, V1 bis V11 in
/// `docs/rebuild/nv1-fotos-faelle.md`.
void main() {
  final DateTime now = DateTime.utc(2026, 12, 23, 12);

  Standpoint facing(double bearing) => Standpoint(
    at: const FactCoordinates(latitude: 48, longitude: 11),
    bearing: bearing,
  );

  /// Eine Ortung [meters] südlich des Standpunkts, der liegt also im Norden.
  DevicePosition south(
    double meters, {
    double accuracy = 5,
    double? speed,
    Duration age = Duration.zero,
  }) => DevicePosition(
    latitude: 48 - meters / (MapPosition.earthRadiusInMeters * math.pi / 180),
    longitude: 11,
    accuracyInMeters: accuracy,
    speedInMetersPerSecond: speed,
    measuredAtUtc: now.subtract(age),
  );

  ViewingGuide guide(
    DevicePosition? fix, {
    double? heading = 0,
    double bearing = 90,
    ViewingGuide previous = const GuideNone(),
  }) => viewingGuide(
    previous: previous,
    fix: fix,
    heading: heading,
    standpoint: facing(bearing),
    now: now,
  );

  test('ohne Standpunkt gibt es nichts zu zeigen', () {
    expect(
      viewingGuide(
        previous: const GuideNone(),
        fix: south(0),
        heading: 0,
        standpoint: null,
        now: now,
      ),
      isA<GuideNone>(),
    );
  });

  test('V1: bis 1000 m läuft man, darüber ist es zu weit', () {
    final GuideWalk walk = guide(south(999.9)) as GuideWalk;
    expect(walk.meters, closeTo(999.9, 0.01));
    expect((guide(south(1001)) as GuideFar).meters, closeTo(1001, 0.01));
  });

  test('der Pfeil beim Laufen zeigt zum Standpunkt, nicht zum Bild', () {
    // Der Standpunkt liegt im Norden.
    expect((guide(south(40), heading: 90) as GuideWalk).arrow, closeTo(-90, 1));
    expect((guide(south(40), heading: 350) as GuideWalk).arrow, closeTo(10, 1));
    expect((guide(south(40), heading: null) as GuideWalk).arrow, isNull);
  });

  test('V2: am Standpunkt bis 15 m, verlassen erst ab 25 m', () {
    expect(guide(south(16)), isA<GuideWalk>());
    final ViewingGuide there = guide(south(14.9));
    expect(there, isA<GuideTurn>());
    expect(guide(south(24.9), previous: there), isA<GuideTurn>());
    expect(guide(south(26), previous: there), isA<GuideWalk>());
  });

  test('V3: die Richtung passt bis 15 Grad, verlassen erst ab 20', () {
    expect(guide(south(0), heading: 74), isA<GuideTurn>());
    final ViewingGuide fits = guide(south(0), heading: 75);
    expect(fits, isA<GuideAligned>());
    expect(guide(south(0), heading: 70, previous: fits), isA<GuideAligned>());
    expect(guide(south(0), heading: 69, previous: fits), isA<GuideTurn>());
  });

  test('V4: über Norden hinweg zählt der kurze Weg', () {
    expect(guide(south(0), bearing: 350, heading: 5), isA<GuideAligned>());
    expect(guide(south(0), bearing: 5, heading: 350), isA<GuideAligned>());
  });

  test('V5 und V6: rechts, links, und genau gegenüber immer rechts', () {
    double turn(double bearing, double heading) =>
        (guide(south(0), bearing: bearing, heading: heading) as GuideTurn)
            .degrees!;
    expect(turn(90, 0), 90);
    expect(turn(90, 180), -90);
    expect(turn(0, 180), 180);
    expect(turn(180, 0), 180);
  });

  test('V7: am Standpunkt heißt es ab 0,7 m/s stehen bleiben', () {
    expect(guide(south(0, speed: 0.7)), isA<GuideTurn>());
    expect(guide(south(0, speed: 0.8)), isA<GuideHold>());
    expect(guide(south(0)), isA<GuideTurn>());
  });

  test('wer am Standpunkt ein Stück geht, bleibt bis 25 m dort', () {
    final ViewingGuide hold = guide(south(0, speed: 0.8));
    expect(guide(south(20), previous: hold), isA<GuideTurn>());
  });

  test('V8: unterwegs steht nie „Bleib stehen“', () {
    expect(guide(south(40, speed: 1.4)), isA<GuideWalk>());
  });

  test('V9: bis 30 m Genauigkeit und 60 Sekunden zählt die Ortung', () {
    expect(guide(south(0, accuracy: 30)), isA<GuideTurn>());
    expect(guide(south(0, accuracy: 31)), isA<GuideUnknown>());
    expect(guide(south(0, age: const Duration(seconds: 60))), isA<GuideTurn>());
    expect(
      guide(south(0, age: const Duration(seconds: 61))),
      isA<GuideUnknown>(),
    );
    expect(guide(null), isA<GuideUnknown>());
  });

  test('V10: eine Ortung aus der Zukunft gilt', () {
    expect(guide(south(0, age: const Duration(minutes: -5))), isA<GuideTurn>());
  });

  test('V11: ohne Kompass sagt sie nur, wohin man schaut', () {
    final GuideTurn turn = guide(south(0), heading: null) as GuideTurn;
    expect(turn.degrees, isNull);
  });

  test('acht Himmelsrichtungen, die Grenze liegt bei 22,5 Grad', () {
    expect(
      <double, String>{
        for (final double d in <double>[
          0,
          22.4,
          22.5,
          45,
          90,
          337.4,
          337.5,
          359,
        ])
          d: compassPointOf(d),
      },
      <double, String>{
        0: 'N',
        22.4: 'N',
        22.5: 'NE',
        45: 'NE',
        90: 'E',
        337.4: 'NW',
        337.5: 'N',
        359: 'N',
      },
    );
  });
}
