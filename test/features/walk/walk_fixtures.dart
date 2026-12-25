/// Orte, Ortungen und Uhrzeiten für die Tests des Spaziergangs.
library;

import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_city_clock.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';

/// Wann der Spaziergang der Tests beginnt: 25.12.2026, 11 Uhr in München.
final DateTime walkStartedAt = DateTime.utc(2026, 12, 25, 10);

/// Die Uhr von München.
const WalkCityClock munich = WalkCityClock(
  standardOffset: Duration(hours: 1),
  hasSummerTime: true,
);

/// [seconds] Sekunden nach [walkStartedAt].
DateTime sec(num seconds) =>
    walkStartedAt.add(Duration(milliseconds: (seconds * 1000).round()));

/// Ein Punkt [east] und [north] Meter neben dem Marienplatz.
WalkPosition spot(double east, [double north = 0]) =>
    _center.movedBy((east: east, north: north));

const WalkPosition _center = WalkPosition(latitude: 48.1375, longitude: 11.575);

/// Eine Ortung [seconds] Sekunden nach dem Anfang.
WalkFix fix(num seconds, double east, {double north = 0, double error = 10}) =>
    WalkFix(
      position: spot(east, north),
      errorInMeters: error,
      measuredAt: sec(seconds),
    );

/// Eine offene Geschichte.
WalkStory story(int id, double east, {double north = 0, double extent = 0}) =>
    WalkStory(id: id, position: spot(east, north), extentInMeters: extent);

/// Geradeaus nach Osten, eine Ortung alle [every] Sekunden, von [from] bis
/// einschließlich [to] Sekunden.
List<WalkFix> straight({
  required num from,
  required num to,
  double startEast = 0,
  double speed = 1.25,
  num every = 5,
}) => <WalkFix>[
  for (num t = from; t <= to; t += every)
    fix(t, startEast + (t - from) * speed),
];

/// Wer auf der Stelle bleibt und dabei [wobble] Meter hin und her springt.
List<WalkFix> resting({
  required num from,
  required num to,
  required double east,
  double wobble = 0,
}) => <WalkFix>[
  for (num t = from; t <= to; t += 5)
    fix(t, east + wobble * math.sin(t.toDouble())),
];
