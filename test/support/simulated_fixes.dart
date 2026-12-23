/// Nachgestellte Ortungen mit festem Zufall, je Sekunde eine.
///
/// Echte GPS-Fehler springen nicht unabhängig hin und her, sie wandern: der
/// Fehler von jetzt gleicht dem von eben. [memoryInSeconds] ist diese Trägheit
/// (Gauß-Markov), `0` heißt unabhängig und ist der ungünstigste Fall. Die
/// Streuung je Achse folgt aus der gemeldeten Genauigkeit, die auf Android und
/// iOS der Radius um 68 Prozent der Fehler ist.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_position.dart';

/// Eine Ortung samt gemeldeter Genauigkeit.
typedef SimulatedFix = ({MapPosition at, double accuracyInMeters});

/// Wo die nachgestellten Wege beginnen.
const MapPosition simulatedOrigin = MapPosition(
  latitude: 48.1374,
  longitude: 11.5755,
);

/// [north] und [east] Meter neben [simulatedOrigin].
MapPosition offsetPosition({double north = 0, double east = 0}) {
  const double metersPerDegree =
      MapPosition.earthRadiusInMeters * math.pi / 180;
  return MapPosition(
    latitude: simulatedOrigin.latitude + north / metersPerDegree,
    longitude:
        simulatedOrigin.longitude +
        east /
            (metersPerDegree *
                math.cos(simulatedOrigin.latitude * math.pi / 180)),
  );
}

/// [seconds] Ortungen auf dem geraden Weg nach Norden, bei Tempo `0` im
/// Stehen.
List<SimulatedFix> simulatedFixes({
  required int seconds,
  required double accuracyInMeters,
  double metersPerSecond = 0,
  double memoryInSeconds = 0,
  int seed = 7,
}) {
  int state = seed;
  double uniform() => (state = state * 16807 % 2147483647) / 2147483647;
  double normal() =>
      math.sqrt(-2 * math.log(uniform())) * math.cos(2 * math.pi * uniform());

  // Der erste Zug aus einem kleinen Startwert liegt immer nahe null und wäre
  // ein Ausreißer von über vier Streuungen.
  for (int i = 0; i < 5; i++) {
    uniform();
  }
  final double sigma = accuracyInMeters / 1.515;
  final double keep = memoryInSeconds == 0 ? 0 : math.exp(-1 / memoryInSeconds);
  final double fresh = math.sqrt(1 - keep * keep) * sigma;
  double north = sigma * normal();
  double east = sigma * normal();
  return <SimulatedFix>[
    for (int second = 0; second < seconds; second++)
      () {
        north = keep * north + fresh * normal();
        east = keep * east + fresh * normal();
        return (
          at: offsetPosition(
            north: metersPerSecond * second + north,
            east: east,
          ),
          accuracyInMeters: accuracyInMeters,
        );
      }(),
  ];
}

/// Die Länge aller [segments] zusammen.
double lengthInMeters(Iterable<List<MapPosition>> segments) {
  double meters = 0;
  for (final List<MapPosition> segment in segments) {
    for (int i = 1; i < segment.length; i++) {
      meters += segment[i - 1].distanceInMetersTo(segment[i]);
    }
  }
  return meters;
}
