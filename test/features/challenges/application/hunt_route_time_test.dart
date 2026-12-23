import 'dart:math' as math;

import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_route_generator.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/munich_density.dart';

/// „30 Min.“ muss stimmen (E-521), gemessen an den 50 echten Geschichten
/// Münchens.
///
/// Mit den Abständen des Prototyps dauerte jede einzelne 30-Minuten-Jagd aus
/// der Altstadt länger als 30 Minuten, im Mittel 49.
void main() {
  final List<Fact> facts = munichFacts();

  /// 100 Startpunkte in [radius] Metern um [center], immer dieselben.
  List<MapPosition> starts(MapPosition center, double radius) {
    final math.Random random = math.Random(1);
    return <MapPosition>[
      for (int i = 0; i < 100; i++)
        () {
          final double angle = random.nextDouble() * 2 * math.pi;
          final double away = radius * math.sqrt(random.nextDouble());
          return MapPosition(
            latitude: center.latitude + away * math.cos(angle) / 111195,
            longitude:
                center.longitude +
                away *
                    math.sin(angle) /
                    (111195 * math.cos(center.latitude * math.pi / 180)),
          );
        }(),
    ];
  }

  HuntPlan plan(
    MapPosition start,
    HuntDuration duration,
    PuzzleDifficulty difficulty,
  ) => generateHuntRoute(
    facts: facts,
    difficulty: difficulty,
    duration: duration,
    startNear: start,
  )!;

  for (final HuntDuration duration in HuntDuration.values) {
    for (final PuzzleDifficulty difficulty in PuzzleDifficulty.values) {
      test('${duration.minutes} Minuten, ${difficulty.code}: nie länger, und '
          'in der Altstadt auch nicht viel kürzer', () {
        final List<double> times = <double>[];
        for (final MapPosition start in starts(_marienplatz, 500)) {
          final HuntPlan hunt = plan(start, duration, difficulty);
          times.add(
            huntFirstWalkMinutes(hunt, start) +
                huntMinutesFromFirstStop(hunt.stops),
          );
          expect(times.last, lessThanOrEqualTo(duration.minutes));
          expect(
            hunt.stops.length,
            inInclusiveRange(duration.stopCount - 1, duration.stopCount),
          );
        }
        times.sort();
        expect(times[50], greaterThan(duration.minutes * 0.85));
      });
    }

    test('${duration.minutes} Minuten im ganzen Zentrum: ein langer Weg zur '
        'ersten Station kommt dazu, sonst zählt er mit', () {
      for (final MapPosition start in starts(_marienplatz, 1500)) {
        final HuntPlan hunt = plan(start, duration, PuzzleDifficulty.mittel);
        final double walk = huntFirstWalkMinutes(hunt, start);
        final double counted = walk <= duration.minutes / 3 ? walk : 0;
        expect(
          counted + huntMinutesFromFirstStop(hunt.stops),
          lessThanOrEqualTo(duration.minutes),
        );
      }
    });
  }

  test('aus Pasing steht der Weg zur ersten Station nicht in den 30 '
      'Minuten', () {
    const MapPosition pasing = MapPosition(
      latitude: 48.1499,
      longitude: 11.4614,
    );
    final HuntPlan hunt = plan(
      pasing,
      HuntDuration.thirty,
      PuzzleDifficulty.mittel,
    );
    expect(huntFirstWalkMinutes(hunt, pasing), greaterThan(100));
    expect(huntMinutesFromFirstStop(hunt.stops), lessThanOrEqualTo(30));
  });
}

const MapPosition _marienplatz = MapPosition(
  latitude: 48.1374,
  longitude: 11.5755,
);
