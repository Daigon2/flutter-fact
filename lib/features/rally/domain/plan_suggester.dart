/// Der Vorschlag des Planers: gute Stationen für Anlass, Treffpunkt und Dauer
/// (`nv1-rallye-faelle.md` T105).
///
/// Rein und ohne Zufall: Dieselben Antworten ergeben dieselbe Rallye.
library;

import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// So weit liegen zwei vorgeschlagene Stationen mindestens auseinander. Näher
/// erlaubt der Planer nur, was jemand selbst wählt.
const double _apart = 90;

/// So viel länger als gewünscht darf ein Vorschlag sein.
const double _mostTime = 1.1;

/// So viele Richtungen und Längen probiert er aus.
const int _headings = 16;
const List<double> _lengths = <double>[1, 0.85, 0.7, 0.55, 0.4, 0.28, 0.18];

/// Baut die Stationen für [wish], dessen eigene nicht zählen.
///
/// Der Weg folgt einem Kreis durch den Treffpunkt, mit einem anderen Ziel einem
/// Bogen dorthin. Es werden so viele Stationen wie empfohlen, weniger, wenn es
/// in der Nähe nicht genug gibt oder die Zeit nicht reicht.
List<PlanStation> suggestStations(RallyPlan wish, List<StationFact> facts) {
  final _Ground ground = _Ground(wish, facts);
  final int goal = math.min(
    wish.audience.suggestedStations(wish.duration),
    ground.spots.length,
  );
  for (int count = goal; count > 0; count--) {
    final List<_Spot>? route = ground.bestOf(count);
    if (route != null) {
      return <PlanStation>[
        for (final _Spot spot in route) stationAt(spot.fact, spot.puzzleId),
      ];
    }
  }
  return const <PlanStation>[];
}

/// Eine Station an [fact] mit seinem Rätsel [puzzleId].
PlanStation stationAt(StationFact fact, String puzzleId) => PlanStation(
  place: FactPlace(fact.factId),
  question: FactQuestion(puzzleId),
);

/// Das Rätsel, das der Planer an [fact] stellt: das erste, für das niemand
/// Eintritt zahlt. `null`, wenn keins taugt.
String? puzzleFor(StationFact fact) =>
    (fact.choosable.where((StationPuzzle p) => !mayNeedEntry(p)).firstOrNull ??
            fact.choosable.firstOrNull)
        ?.id;

/// Was sich zu [plan] dazunehmen lässt, der kleinste Umweg zuerst.
List<StationFact> additionsFor(
  RallyPlan plan,
  StationFacts facts,
  Iterable<StationFact> candidates, {
  int most = 12,
}) {
  final Set<int> used = <int>{
    for (final PlanStation station in plan.stations)
      if (station.place case FactPlace(:final int factId)) factId,
  };
  final List<RoundPoint> stops = _pathOf(plan, facts);
  final List<(double, StationFact)> fitting = <(double, StationFact)>[
    for (final StationFact fact in candidates)
      if (fact.choosable.isNotEmpty &&
          !used.contains(fact.factId) &&
          stops
              .sublist(1, stops.length - 1)
              .every(
                (RoundPoint at) =>
                    at.metersTo(fact.point) >= PlanRules.tooCloseMeters,
              ))
        (_detour(fact.point, stops).$1, fact),
  ];
  fitting.sort(
    ((double, StationFact) a, (double, StationFact) b) => a.$1 == b.$1
        ? a.$2.factId.compareTo(b.$2.factId)
        : a.$1.compareTo(b.$1),
  );
  return <StationFact>[for (final (_, StationFact f) in fitting.take(most)) f];
}

/// Als wievielte Station (ab 1) [fact] den kleinsten Umweg macht.
int bestPlaceFor(StationFact fact, RallyPlan plan, StationFacts facts) =>
    math.min(
      _detour(fact.point, _pathOf(plan, facts)).$2,
      plan.stations.length + 1,
    );

/// Treffpunkt, Stationen, Ziel. Eine verschwundene Station zählt mit dem Ort
/// davor, damit die Nummern stimmen.
List<RoundPoint> _pathOf(RallyPlan plan, StationFacts facts) {
  final List<RoundPoint> path = <RoundPoint>[plan.start.point];
  for (final PlanStation station in plan.stations) {
    path.add(pointOfPlace(station.place, facts) ?? path.last);
  }
  return path..add((plan.finish ?? plan.start).point);
}

/// Der kleinste Umweg über [at], und an welcher Stelle.
(double, int) _detour(RoundPoint at, List<RoundPoint> path) {
  double best = double.infinity;
  int place = 1;
  for (int i = 1; i < path.length; i++) {
    final double more =
        path[i - 1].metersTo(at) +
        at.metersTo(path[i]) -
        path[i - 1].metersTo(path[i]);
    if (more < best) {
      best = more;
      place = i;
    }
  }
  return (best, place);
}

/// Ein Ort in Metern neben dem Treffpunkt.
final class _Spot {
  const _Spot(this.fact, this.puzzleId, this.x, this.y);

  final StationFact fact;
  final String puzzleId;
  final double x;
  final double y;
}

double _between(double ax, double ay, double bx, double by) {
  final double dx = ax - bx;
  final double dy = ay - by;
  return math.sqrt(dx * dx + dy * dy);
}

/// Alles, was um den Treffpunkt in Frage kommt, auf einer flachen Karte.
final class _Ground {
  _Ground(this._wish, List<StationFact> facts) {
    final RoundPoint start = _wish.start.point;
    final double perLongitude = _perDegree * math.cos(start.latitude * _rad);
    (double, double) flat(RoundPoint at) => (
      (at.longitude - start.longitude) * perLongitude,
      (at.latitude - start.latitude) * _perDegree,
    );
    final (double endX, double endY) = flat(
      (_wish.finish ?? _wish.start).point,
    );
    _endX = endX;
    _endY = endY;
    final double reach = _walkFor(1);
    spots = <_Spot>[
      for (final StationFact fact in facts)
        if (flat(fact.point) case (
          final double x,
          final double y,
        ) when _between(x, y, 0, 0) + _between(x, y, _endX, _endY) <= reach)
          if (fact.choosable
                  .where((StationPuzzle p) => !mayNeedEntry(p))
                  .firstOrNull
              case final StationPuzzle puzzle)
            _Spot(fact, puzzle.id, x, y),
    ]..sort((_Spot a, _Spot b) => a.fact.factId.compareTo(b.fact.factId));
  }

  static const double _rad = math.pi / 180;
  static const double _perDegree = 6371000 * _rad;

  final RallyPlan _wish;
  late final List<_Spot> spots;
  late final double _endX;
  late final double _endY;

  double get _most => _wish.duration.minutes * _mostTime;

  int _stay(int count) => count * _wish.audience.minutesPerQuestion;

  /// So viel Luftlinie passt bei [count] Stationen höchstens hinein.
  double _walkFor(int count, {double? minutes}) => math.max(
    0,
    // Eine halbe Minute Luft: Der Weg rundet auf ganze Minuten.
    ((minutes ?? _most) - _stay(count) - 0.5) *
        _wish.audience.kmPerHour *
        1000 /
        60 /
        RoundRules.detour,
  );

  /// Der beste Weg mit genau [count] Stationen, `null`, wenn keiner passt.
  List<_Spot>? bestOf(int count) {
    final double limit = _walkFor(count);
    final double wanted = _walkFor(
      count,
      minutes: _wish.duration.minutes.toDouble(),
    );
    List<_Spot>? best;
    double bestScore = double.infinity;
    for (final double share in _lengths) {
      for (int heading = 0; heading < _headings; heading++) {
        final List<_Spot>? route = _along(
          _ideal(count, wanted * share, heading * 2 * math.pi / _headings),
        );
        if (route == null) {
          continue;
        }
        _untangle(route);
        final double length = _lengthOf(route);
        if (length > limit) {
          continue;
        }
        final double score = _score(route, length, wanted);
        if (score < bestScore) {
          best = route;
          bestScore = score;
        }
      }
    }
    return best;
  }

  /// Wo die Stationen am liebsten lägen, wenn der Weg [length] lang wird.
  List<(double, double)> _ideal(int count, double length, double heading) {
    final double direct = _between(0, 0, _endX, _endY);
    if (direct < _apart) {
      // Ein Kreis, der durch den Treffpunkt geht.
      final double radius = length / 2 / math.pi;
      final double middleX = radius * math.cos(heading);
      final double middleY = radius * math.sin(heading);
      return <(double, double)>[
        for (int i = 1; i <= count; i++)
          (
            middleX -
                radius * math.cos(heading + i * 2 * math.pi / (count + 1)),
            middleY -
                radius * math.sin(heading + i * 2 * math.pi / (count + 1)),
          ),
      ];
    }
    // Ein Bogen zur Seite, so weit, wie die Länge es hergibt.
    final double extra = math.max(0, length - direct);
    final double bow = math.cos(heading) * math.sqrt(extra * direct) / 2;
    return <(double, double)>[
      for (int i = 1; i <= count; i++)
        if (i / (count + 1) case final double t)
          (
            _endX * t - _endY / direct * bow * math.sin(math.pi * t),
            _endY * t + _endX / direct * bow * math.sin(math.pi * t),
          ),
    ];
  }

  /// Zu jedem Wunschort den nächsten freien.
  List<_Spot>? _along(List<(double, double)> ideal) {
    final List<_Spot> route = <_Spot>[];
    for (final (double x, double y) in ideal) {
      _Spot? nearest;
      double shortest = double.infinity;
      for (final _Spot spot in spots) {
        final double away = _between(x, y, spot.x, spot.y);
        if (away < shortest &&
            route.every(
              (_Spot other) =>
                  _between(other.x, other.y, spot.x, spot.y) >= _apart,
            )) {
          nearest = spot;
          shortest = away;
        }
      }
      if (nearest == null) {
        return null;
      }
      route.add(nearest);
    }
    return route;
  }

  (double, double) _at(List<_Spot> route, int i) => i < 0
      ? (0, 0)
      : i >= route.length
      ? (_endX, _endY)
      : (route[i].x, route[i].y);

  double _leg(List<_Spot> route, int from, int to) {
    final (double ax, double ay) = _at(route, from);
    final (double bx, double by) = _at(route, to);
    return _between(ax, ay, bx, by);
  }

  double _lengthOf(List<_Spot> route) {
    double sum = 0;
    for (int i = -1; i < route.length; i++) {
      sum += _leg(route, i, i + 1);
    }
    return sum;
  }

  /// Dreht Stücke um, bis kein Umdrehen den Weg mehr verkürzt. Danach kreuzt
  /// er sich nicht.
  void _untangle(List<_Spot> route) {
    bool isShorter = true;
    while (isShorter) {
      isShorter = false;
      for (int i = 0; i < route.length - 1; i++) {
        for (int j = i + 1; j < route.length; j++) {
          final double before = _leg(route, i - 1, i) + _leg(route, j, j + 1);
          final double after = _leg(route, i - 1, j) + _leg(route, i, j + 1);
          if (after < before - 0.01) {
            route.setRange(i, j + 1, route.sublist(i, j + 1).reversed.toList());
            isShorter = true;
          }
        }
      }
    }
  }

  /// Kleiner ist besser: nah an der gewünschten Zeit, gleichmäßige Wege von
  /// Station zu Station und faire Wege für alle Teams.
  double _score(List<_Spot> route, double length, double wanted) {
    double longest = 0;
    for (int i = 0; i < route.length - 1; i++) {
      longest = math.max(longest, _leg(route, i, i + 1));
    }
    final double average = length / (route.length + 1);
    final bool isFair = PlanRoute(
      _wish.copyWith(
        stations: <PlanStation>[
          for (final _Spot spot in route)
            PlanStation(place: OwnPlace(spot.fact.point)),
        ],
      ),
      (_) => null,
    ).fairness(_wish.settings.teamCount).isFair;
    return (length - wanted).abs() / math.max(1, wanted) +
        longest / math.max(1, average) * 0.15 +
        (isFair ? 0 : 1);
  }
}
