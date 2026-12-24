import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// In welcher Reihenfolge [team] die Stationen besucht, als Stellen ab 0.
///
/// Alle laufen dieselbe Schleife, jedes Team beginnt woanders. [team] zählt ab
/// 1. So verteilt der Server beim Start, und wer Wege vorher schätzt, muss
/// dieselbe Reihenfolge nehmen.
List<int> stationOrder({
  required int team,
  required int teamCount,
  required int stationCount,
}) {
  final int offset = ((team - 1) * stationCount / teamCount).round();
  return <int>[
    for (int i = 0; i < stationCount; i++) (offset + i) % stationCount,
  ];
}

/// Luftlinie über [points] der Reihe nach, in Metern.
double airMetersAlong(Iterable<RoundPoint> points) {
  double meters = 0;
  RoundPoint? last;
  for (final RoundPoint point in points) {
    meters += last?.metersTo(point) ?? 0;
    last = point;
  }
  return meters;
}
