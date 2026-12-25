/// Künstliche Wege durch eine künstliche Stadt, jedes Mal dieselben (P147).
///
/// Der wahre Weg läuft im Sekundentakt, die Ortung alle fünf Sekunden mit einem
/// Fehler, der langsam wandert. Das GPS ist angenommen und nicht gemessen.
library;

import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_event.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_state.dart';

import 'walk_fixtures.dart';

/// Sekunden zwischen zwei Ortungen.
const int _every = 5;

/// Der wahre Weg, eine Stelle je Sekunde. Osten und Norden in Metern.
final class TruePath {
  /// Beginnt bei [east] und 0 Metern Norden. Gleiche Nummer, gleicher Weg.
  TruePath(int seed, {double east = 0}) : _chance = math.Random(seed) {
    _east = east;
  }

  final math.Random _chance;
  double _east = 0;
  double _north = 0;

  /// Osten und Norden je Sekunde.
  final List<WalkOffset> seconds = <WalkOffset>[];

  /// Geht mit [speed] nach ([east], [north]). [stops] ist die Zahl der Halte
  /// je Kilometer, im Schnitt eine halbe Minute.
  void goTo(double east, double north, {double speed = 1.2, double stops = 0}) {
    while (true) {
      final double toEast = east - _east;
      final double toNorth = north - _north;
      final double left = math.sqrt(toEast * toEast + toNorth * toNorth);
      if (left < speed) {
        return;
      }
      _east += toEast / left * speed;
      _north += toNorth / left * speed;
      seconds.add((east: _east, north: _north));
      if (_chance.nextDouble() < stops / 1000 * speed) {
        rest(10 + _chance.nextInt(41));
      }
    }
  }

  /// Bleibt [duration] Sekunden stehen.
  void rest(int duration) => seconds.addAll(
    List<WalkOffset>.filled(duration, (east: _east, north: _north)),
  );

  /// Bummelt [minutes] Minuten durch Häuserblöcke von 70 bis 160 Metern und
  /// bleibt dabei im Umkreis von [within] Metern.
  void stroll({required int minutes, required double within}) {
    final int end = seconds.length + minutes * 60;
    double heading = _chance.nextDouble() * 2 * math.pi;
    while (seconds.length < end) {
      final double turn = _chance.nextDouble();
      if (math.sqrt(_east * _east + _north * _north) > within) {
        heading = math.atan2(-_north, -_east);
      } else if (turn < 0.2) {
        heading += math.pi / 2;
      } else if (turn > 0.8) {
        heading -= math.pi / 2;
      }
      final double block = 70 + 90 * _chance.nextDouble();
      goTo(
        _east + block * math.cos(heading),
        _north + block * math.sin(heading),
        stops: 3,
      );
    }
  }
}

/// Die Ortungen zu [path]. [error] ist die Streuung in Metern, [jumps] die
/// Wahrscheinlichkeit je Ortung, dass sie für ein bis drei Mal wegspringt.
List<WalkFix> measured(
  TruePath path, {
  required double error,
  int seed = 1,
  double jumps = 0,
}) {
  final math.Random chance = math.Random(seed);
  double gauss() =>
      math.sqrt(-2 * math.log(1 - chance.nextDouble())) *
      math.cos(2 * math.pi * chance.nextDouble());
  final double keep = math.exp(-_every / 40);
  final double kick = error * math.sqrt(1 - keep * keep);
  double east = 0, north = 0, jumpEast = 0, jumpNorth = 0;
  int jumping = 0;
  return <WalkFix>[
    for (int t = 0; t < path.seconds.length; t += _every)
      () {
        east = keep * east + kick * gauss();
        north = keep * north + kick * gauss();
        if (jumping > 0) {
          jumping--;
        } else if (chance.nextDouble() < jumps) {
          jumping = chance.nextInt(3);
          final double way = 2 * math.pi * chance.nextDouble();
          final double far = 80 + 60 * chance.nextDouble();
          jumpEast = far * math.cos(way);
          jumpNorth = far * math.sin(way);
        } else {
          jumpEast = 0;
          jumpNorth = 0;
        }
        final WalkOffset real = path.seconds[t];
        return fix(
          t,
          real.east + east + jumpEast,
          north: real.north + north + jumpNorth,
          error: math.max(4, error * 1.3),
        );
      }(),
  ];
}

/// [perSquareKilometer] Stellen je Quadratkilometer im Umkreis von [within]
/// Metern, an jeder ein bis drei Geschichten.
List<WalkStory> storiesAround({
  required double perSquareKilometer,
  required double within,
  int seed = 7,
}) {
  final math.Random chance = math.Random(seed);
  final int spots = (perSquareKilometer * math.pi * within * within / 1e6)
      .round();
  int id = 0;
  return <WalkStory>[
    for (int i = 0; i < spots; i++)
      ...() {
        final double away = within * math.sqrt(chance.nextDouble());
        final double way = 2 * math.pi * chance.nextDouble();
        return <WalkStory>[
          for (int n = chance.nextInt(3); n >= 0; n--)
            story(
              ++id,
              away * math.cos(way) + 5 * n,
              north: away * math.sin(way),
            ),
        ];
      }(),
  ];
}

/// Was auf einem Weg herauskam.
final class WalkResult {
  /// Leer.
  WalkResult();

  /// Sekunde, Geschichten, die vorderste zuerst, und ob es vibriert hat.
  final List<({int at, List<int> storyIds, bool vibrates})> notices =
      <({int at, List<int> storyIds, bool vibrates})>[];

  /// Meldungen für Orte, denen jemand nie näher als 50 Meter kam, zwei Minuten
  /// vorher bis zehn Minuten danach.
  int wrong = 0;

  /// Wechsel von einer offenen Geschichte zur anderen, ohne Meldung.
  int switches = 0;

  /// Alle Wechsel, auch durch eine Meldung und nach der Ankunft.
  int changes = 0;

  /// Wie [switches], wenn immer genau die nächste das Ziel wäre.
  int switchesWithoutDamping = 0;

  /// Wie lange der Weg war.
  double hours = 0;

  /// Der Stand am Ende.
  late WalkState state;

  /// [count] je Stunde.
  double perHour(int count) => count / hours;

  /// Alle [results] zusammen, ohne Stand.
  static WalkResult sum(Iterable<WalkResult> results) {
    final WalkResult all = WalkResult();
    for (final WalkResult result in results) {
      all
        ..notices.addAll(result.notices)
        ..wrong += result.wrong
        ..switches += result.switches
        ..changes += result.changes
        ..switchesWithoutDamping += result.switchesWithoutDamping
        ..hours += result.hours;
    }
    return all;
  }
}

/// Geht [path] mit den Regeln. [reload] läuft nach jeder Ortung und darf den
/// Stand austauschen.
WalkResult simulate(
  TruePath path,
  List<WalkFix> fixes,
  List<WalkStory> stories, {
  WalkState Function(int second, WalkState state)? reload,
}) {
  final Map<int, WalkStory> byId = <int, WalkStory>{
    for (final WalkStory story in stories) story.id: story,
  };
  final WalkResult result = WalkResult()..hours = path.seconds.length / 3600;
  WalkState state = WalkState.fresh(
    walkStartedAt,
    munich,
  ).after(WalkStarted(walkStartedAt), munich).state;
  int? nearest;
  for (final WalkFix fix in fixes) {
    final int second = fix.measuredAt.difference(walkStartedAt).inSeconds;
    final int? target = state.targetId;
    final WalkStep step = state.after(WalkLocated(fix, stories), munich);
    state = step.state;
    final int? next = _nearestOpen(fix, stories, state);
    if (target != null && state.targetId != target) {
      result.changes++;
    }
    if (step.notice case final WalkNotice notice) {
      final WalkStory first = byId[notice.storyIds.first]!;
      result.notices.add((
        at: second,
        storyIds: notice.storyIds,
        vibrates: notice.vibrates,
      ));
      if (!_cameBy(path, second, first)) {
        result.wrong++;
      }
    } else if (target != null && !state.day.contains(target)) {
      if (state.targetId != target) {
        result.switches++;
      }
      if (nearest != null && next != nearest) {
        result.switchesWithoutDamping++;
      }
    }
    nearest = next;
    state = reload?.call(second, state) ?? state;
  }
  return result..state = state;
}

/// Die nächste nach der rohen Ortung, so wie ohne Dämpfung und Glättung.
int? _nearestOpen(WalkFix fix, List<WalkStory> stories, WalkState state) {
  WalkStory? nearest;
  for (final WalkStory story in stories) {
    if (!state.day.contains(story.id) &&
        (nearest == null ||
            story.distanceInMetersFrom(fix.position) <
                nearest.distanceInMetersFrom(fix.position))) {
      nearest = story;
    }
  }
  return nearest?.id;
}

bool _cameBy(TruePath path, int second, WalkStory story) {
  final int end = math.min(path.seconds.length, second + 600);
  for (int t = math.max(0, second - 120); t < end; t++) {
    final WalkOffset real = path.seconds[t];
    if (story.distanceInMetersFrom(spot(real.east, real.north)) <= 50) {
      return true;
    }
  }
  return false;
}
