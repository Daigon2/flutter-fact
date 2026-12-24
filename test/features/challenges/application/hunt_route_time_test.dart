import 'dart:math' as math;

import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_route_generator.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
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

  group('schon Gesammeltes (P121, E-557)', () {
    HuntPlan huntWith(Set<FactId> known, {MapPosition start = _marienplatz}) =>
        generateHuntRoute(
          facts: facts,
          difficulty: PuzzleDifficulty.mittel,
          duration: HuntDuration.thirty,
          startNear: start,
          known: known,
        )!;

    int knownStops(HuntPlan hunt, Set<FactId> known) =>
        hunt.stops.where((HuntStop s) => known.contains(s.fact.id)).length;

    test('wer noch eine Jagd startet, bekommt eine andere', () {
      for (final MapPosition start in starts(_marienplatz, 500)) {
        final Set<FactId> known = <FactId>{
          for (final HuntStop stop in huntWith(
            const <FactId>{},
            start: start,
          ).stops)
            stop.fact.id,
        };
        final HuntPlan again = huntWith(known, start: start);
        expect(knownStops(again, known), lessThanOrEqualTo(1));
      }
    });

    test('sie dauert dafür nie länger und hat höchstens eine Station '
        'weniger', () {
      final math.Random random = math.Random(7);
      for (final MapPosition start in starts(_marienplatz, 1000)) {
        final Set<FactId> known = <FactId>{
          for (final Fact fact in facts)
            if (random.nextDouble() < 0.6) fact.id,
        };
        final HuntPlan plain = huntWith(const <FactId>{}, start: start);
        final HuntPlan hunt = huntWith(known, start: start);
        expect(hunt.stops.length, greaterThanOrEqualTo(plain.stops.length - 1));
        expect(
          hunt.stops.length - knownStops(hunt, known),
          greaterThanOrEqualTo(plain.stops.length - knownStops(plain, known)),
        );
        final double walk = huntFirstWalkMinutes(hunt, start);
        expect(
          (isFirstWalkWithin(walk, HuntDuration.thirty) ? walk : 0) +
              huntMinutesFromFirstStop(hunt.stops),
          lessThanOrEqualTo(30),
        );
      }
    });

    test('ist alles gesammelt, gibt es dieselbe Jagd wie sonst', () {
      final Set<FactId> all = <FactId>{for (final Fact f in facts) f.id};
      expect(
        huntWith(all).stops.map((HuntStop s) => s.fact.id),
        huntWith(const <FactId>{}).stops.map((HuntStop s) => s.fact.id),
      );
    });

    test('für etwas Neues am anderen Ende der Stadt geht niemand los', () {
      final MapPosition start = _marienplatz;
      final List<Fact> byDistance = <Fact>[...facts]
        ..sort((Fact a, Fact b) => _away(a, start).compareTo(_away(b, start)));
      final Set<FactId> known = <FactId>{
        for (final Fact fact in byDistance.take(facts.length - 1)) fact.id,
      };
      expect(
        huntFirstWalkMinutes(huntWith(known), start),
        lessThanOrEqualTo(HuntDuration.thirty.minutes / 3),
      );
    });
  });

  group('„Zufällige Route“ (P121, E-633)', () {
    HuntPlan drawn(
      int seed, {
      MapPosition start = _marienplatz,
      HuntDuration duration = HuntDuration.thirty,
      PuzzleDifficulty difficulty = PuzzleDifficulty.mittel,
      Set<FactId> known = const <FactId>{},
    }) => generateHuntRoute(
      facts: facts,
      difficulty: difficulty,
      duration: duration,
      startNear: start,
      known: known,
      random: math.Random(seed),
    )!;

    String route(HuntPlan hunt) =>
        hunt.stops.map((HuntStop s) => s.fact.id.value).join(' ');

    for (final HuntDuration duration in HuntDuration.values) {
      for (final PuzzleDifficulty difficulty in PuzzleDifficulty.values) {
        test('${duration.minutes} Minuten, ${difficulty.code}: vom '
            'Marienplatz aus immer wieder eine andere', () {
          final Set<String> routes = <String>{
            for (int seed = 0; seed < 20; seed++)
              route(drawn(seed, duration: duration, difficulty: difficulty)),
          };
          expect(routes.length, greaterThanOrEqualTo(5));
        });
      }
    }

    test('auch die erste Station wechselt, ohne weiten Weg dorthin', () {
      final Set<FactId> first = <FactId>{};
      for (int seed = 0; seed < 20; seed++) {
        final HuntPlan hunt = drawn(seed);
        first.add(hunt.stops.first.fact.id);
        expect(
          _marienplatz.distanceInMetersTo(hunt.stops.first.position),
          lessThanOrEqualTo(huntFirstStopNearInMeters),
        );
      }
      expect(first.length, greaterThanOrEqualTo(3));
    });

    test('derselbe Zufall gibt dieselbe Jagd', () {
      expect(route(drawn(3)), route(drawn(3)));
    });

    test('sie ist nie schlechter als die feste: gleich viele Stationen, '
        'gleich viel Neues, nie länger als gewählt', () {
      final math.Random random = math.Random(5);
      for (final HuntDuration duration in HuntDuration.values) {
        for (final MapPosition start in starts(_marienplatz, 1500)) {
          final Set<FactId> known = <FactId>{
            for (final Fact fact in facts)
              if (random.nextDouble() < 0.4) fact.id,
          };
          final HuntPlan fixed = generateHuntRoute(
            facts: facts,
            difficulty: PuzzleDifficulty.mittel,
            duration: duration,
            startNear: start,
            known: known,
          )!;
          final HuntPlan hunt = drawn(
            random.nextInt(1000),
            start: start,
            duration: duration,
            known: known,
          );
          int fresh(HuntPlan plan) => plan.stops
              .where((HuntStop s) => !known.contains(s.fact.id))
              .length;
          expect(hunt.stops.length, greaterThanOrEqualTo(fixed.stops.length));
          expect(fresh(hunt), greaterThanOrEqualTo(fresh(fixed)));
          final double walk = huntFirstWalkMinutes(hunt, start);
          final double counted = isFirstWalkWithin(walk, duration) ? walk : 0;
          expect(
            counted + huntMinutesFromFirstStop(hunt.stops),
            lessThanOrEqualTo(duration.minutes),
          );
          if (!isHuntShorterThanAsked(fixed, start)) {
            expect(isHuntShorterThanAsked(hunt, start), isFalse);
          }
        }
      }
    });

    test('liegt die Stadt weit weg, bleibt die nächste Station die erste', () {
      const MapPosition pasing = MapPosition(
        latitude: 48.1499,
        longitude: 11.4614,
      );
      final HuntPlan fixed = plan(
        pasing,
        HuntDuration.thirty,
        PuzzleDifficulty.mittel,
      );
      for (int seed = 0; seed < 10; seed++) {
        expect(
          drawn(seed, start: pasing).stops.first.fact.id,
          fixed.stops.first.fact.id,
        );
      }
    });
  });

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

double _away(Fact fact, MapPosition from) => from.distanceInMetersTo(
  MapPosition(
    latitude: fact.coordinates!.latitude,
    longitude: fact.coordinates!.longitude,
  ),
);

const MapPosition _marienplatz = MapPosition(
  latitude: 48.1374,
  longitude: 11.5755,
);
