import 'dart:math' as math;

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_order.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Baut Routen für eine Runde (`nv1-rallye.md` 4.2, E-439).
///
/// Ein eigener Generator und nicht der der Schnitzeljagd: Der kennt keine Zeit
/// und kein zweites Team, dafür Schwierigkeit und Themen, die eine Runde nicht
/// hat. Gemeinsam bliebe eine Schleife mit lauter anderen Zahlen.
///
/// Rein und ohne Zufall. Abwechslung kommt aus [RouteWish.shown].
RoundRoutePlanner roundRoutePlanner({
  required Iterable<Fact> facts,
  required List<String> appLanguages,
  required String languageCode,
}) {
  // Einmal sortiert, denn „Andere Route“ fragt oft.
  final List<_Place> all = <_Place>[
    for (final Fact fact in facts) ?_Place.of(fact, appLanguages),
  ];
  return (RouteWish wish) => _plan(all, wish, languageCode);
}

/// Abstände von Station zu Station, in Metern Luftlinie.
abstract final class _Leg {
  static const double min = 100;
  static const double ideal = 200;
  static const double max = 600;
  static const double fallback = 1000;
}

/// So viele Stationen sollen es werden.
int _goalOf(RoundDuration duration) => switch (duration) {
  RoundDuration.thirty => 3,
  RoundDuration.sixty => 6,
  RoundDuration.ninety => 8,
};

/// Ab so vielen Stationen bleibt der Start, wo die Gruppe steht.
const int _enoughHere = 5;

const double _spotSearchMeters = 1500;
const double _spotRadiusMeters = 500;
const double _farthestStartMeters = 5000;

const double _metersPerSecond = 4000 / 3600;
const Duration _timePerStation = Duration(minutes: 4);

/// Taugt [puzzle] für eine Runde? In einer Sprache fehlen darf es trotzdem.
bool isForRounds(FactPuzzle puzzle) =>
    puzzle.versionId != null &&
    puzzle.isFindable &&
    !_notForARound.contains(puzzle.type);

/// „Viktualienmarkt“ statt „Viktualienmarkt, Altstadt, München“. `null`, wenn
/// am Fakt [fact] kein Ort steht.
String? placeNameOf(Fact fact, String languageCode) {
  final String place = (fact.contentFor(languageCode).place ?? '')
      .split(',')
      .first
      .trim();
  return place.isEmpty ? null : place;
}

/// Schätzfragen brauchen eine Auflösung, Fotos eine Jury. Beides kommt mit
/// Stufe 2. Was die App nicht erkennt, lehnt der Server ab.
const Set<String> _notForARound = <String>{
  'estimate',
  'foto-beweis',
  'foto',
  'photo',
  'image',
};

Duration _walkingTime(double airMeters) => Duration(
  seconds: (airMeters * RoundRules.detour / _metersPerSecond).ceil(),
);

RoundRoute? _plan(List<_Place> all, RouteWish wish, String languageCode) {
  final MapPosition here = _position(wish.start);
  final _Place? nearest = _nearestTo(here, all);
  if (nearest == null) {
    return null;
  }
  // Eine Runde liegt in einer Stadt; der Server verlangt es.
  final List<_Place> pool = <_Place>[
    for (final _Place place in all)
      if (place.cityId == nearest.cityId) ?place.without(wish.refused),
  ];

  _Route route = _Route.from(
    here,
    pool,
    wish,
    budget: wish.duration.asDuration,
  );
  _Place? movedTo;
  if (route.stations.length < math.min(_goalOf(wish.duration), _enoughHere)) {
    final _Place? spot = _startNear(here, pool);
    if (spot != null) {
      final _Route there = _routeAt(spot, here, pool, wish);
      if (there.stations.length > route.stations.length) {
        movedTo = spot;
        route = there;
      }
    }
  }
  if (wish.shown.isNotEmpty) {
    // Der Start bleibt, wo er ohne diesen Wunsch läge. Sonst führte „Andere
    // Route“ irgendwann kilometerweit weg.
    final List<_Place> fresh = <_Place>[
      for (final _Place place in pool) ?place.without(wish.shown),
    ];
    route = movedTo == null
        ? _Route.from(here, fresh, wish, budget: wish.duration.asDuration)
        : _routeAt(movedTo, here, fresh, wish);
  }
  if (route.stations.isEmpty) {
    return null;
  }

  final double walk = movedTo == null
      ? 0
      : here.distanceInMetersTo(movedTo.position);
  return RoundRoute(
    cityId: nearest.cityId,
    start: movedTo == null ? wish.start : _point(movedTo.position),
    startName: movedTo?.nameIn(languageCode),
    walkMeters: walk,
    walkTime: _walkingTime(walk),
    lengthMeters: route.airMeters * RoundRules.detour,
    time: route.time + _walkingTime(walk),
    stations: <RouteStation>[
      for (final _Stop stop in route.stations)
        RouteStation(
          puzzleVersionId: stop.puzzle.versionId!,
          point: _point(stop.place.position),
        ),
    ],
  );
}

_Route _routeAt(
  _Place spot,
  MapPosition here,
  List<_Place> pool,
  RouteWish wish,
) => _Route.from(
  spot.position,
  pool,
  wish,
  budget:
      wish.duration.asDuration -
      _walkingTime(here.distanceInMetersTo(spot.position)),
);

/// Der dichteste Fleck in der Nähe, sonst die nächste Station.
_Place? _startNear(MapPosition here, List<_Place> pool) {
  _Place? best;
  int bestNeighbours = 0;
  double bestDistance = 0;
  final List<_Place> around = <_Place>[
    for (final _Place place in pool)
      if (here.distanceInMetersTo(place.position) <=
          _spotSearchMeters + _spotRadiusMeters)
        place,
  ];
  for (final _Place place in around) {
    final double distance = here.distanceInMetersTo(place.position);
    if (distance > _spotSearchMeters) {
      continue;
    }
    final int neighbours = around
        .where(
          (_Place other) =>
              place.position.distanceInMetersTo(other.position) <=
              _spotRadiusMeters,
        )
        .length;
    if (best == null ||
        neighbours > bestNeighbours ||
        (neighbours == bestNeighbours && distance < bestDistance)) {
      best = place;
      bestNeighbours = neighbours;
      bestDistance = distance;
    }
  }
  if (best != null) {
    return best;
  }
  final _Place? nearest = _nearestTo(here, pool);
  return nearest != null &&
          here.distanceInMetersTo(nearest.position) <= _farthestStartMeters
      ? nearest
      : null;
}

_Place? _nearestTo(MapPosition here, List<_Place> places) {
  _Place? nearest;
  double shortest = double.infinity;
  for (final _Place place in places) {
    final double distance = here.distanceInMetersTo(place.position);
    if (distance < shortest) {
      nearest = place;
      shortest = distance;
    }
  }
  return nearest;
}

MapPosition _position(RoundPoint point) =>
    MapPosition(latitude: point.latitude, longitude: point.longitude);

RoundPoint _point(MapPosition position) =>
    RoundPoint(position.latitude, position.longitude);

/// Ein Fakt mit den Rätseln, die für eine Runde taugen.
final class _Place {
  const _Place(this.fact, this.cityId, this.position, this.puzzles);

  static _Place? of(Fact fact, List<String> appLanguages) {
    final CityId? cityId = fact.city?.id;
    final coordinates = fact.coordinates;
    if (cityId == null || coordinates == null || fact.isArchived) {
      return null;
    }
    final List<FactPuzzle> puzzles = <FactPuzzle>[
      for (final FactPuzzle puzzle in fact.puzzles)
        if (isForRounds(puzzle) && appLanguages.every(puzzle.isAvailableIn))
          puzzle,
    ];
    return puzzles.isEmpty
        ? null
        : _Place(
            fact,
            cityId,
            MapPosition(
              latitude: coordinates.latitude,
              longitude: coordinates.longitude,
            ),
            puzzles,
          );
  }

  final Fact fact;
  final CityId cityId;
  final MapPosition position;
  final List<FactPuzzle> puzzles;

  /// Derselbe Ort ohne diese Fassungen, `null`, wenn dann keine bleibt.
  _Place? without(Set<String> versionIds) {
    if (versionIds.isEmpty) {
      return this;
    }
    final List<FactPuzzle> left = <FactPuzzle>[
      for (final FactPuzzle puzzle in puzzles)
        if (!versionIds.contains(puzzle.versionId)) puzzle,
    ];
    return left.isEmpty ? null : _Place(fact, cityId, position, left);
  }

  /// Der Name des Orts, sonst der Titel.
  String? nameIn(String languageCode) =>
      placeNameOf(fact, languageCode) ?? fact.contentFor(languageCode).title;
}

typedef _Stop = ({_Place place, FactPuzzle puzzle});

/// Stationen von einem Startpunkt aus.
final class _Route {
  const _Route(this.stations, this.airMeters, this.time);

  /// So viele Stationen, wie in [budget] passen, sonst [none].
  factory _Route.from(
    MapPosition start,
    List<_Place> pool,
    RouteWish wish, {
    required Duration budget,
  }) {
    int goal = _goalOf(wish.duration);
    while (goal >= RoundRules.minStations) {
      final List<_Stop> stations = _pick(start, pool, goal);
      if (stations.length < RoundRules.minStations) {
        return none;
      }
      final Iterable<double> lengths = <double>[
        for (int team = 1; team <= wish.teamCount; team++)
          airMetersAlong(<RoundPoint>[
            _point(start),
            for (final int i in stationOrder(
              team: team,
              teamCount: wish.teamCount,
              stationCount: stations.length,
            ))
              _point(stations[i].place.position),
          ]),
      ];
      final Duration time =
          _walkingTime(lengths.reduce(math.max)) +
          _timePerStation * stations.length;
      if (time <= budget) {
        return _Route(stations, lengths.first, time);
      }
      goal = stations.length - 1;
    }
    return none;
  }

  static const _Route none = _Route(<_Stop>[], 0, Duration.zero);

  final List<_Stop> stations;

  /// Luftlinie vom Start über alle Stationen, Reihenfolge von Team 1.
  final double airMeters;

  final Duration time;
}

List<_Stop> _pick(MapPosition start, List<_Place> pool, int count) {
  final List<_Stop> stops = <_Stop>[];
  final Set<_Place> used = <_Place>{};
  while (stops.length < count) {
    final MapPosition last = stops.isEmpty ? start : stops.last.place.position;
    final Set<String?> usedTypes = <String?>{
      for (final _Stop stop in stops) stop.puzzle.type,
    };
    _Place? best;
    double bestScore = double.negativeInfinity;
    for (final double reach in <double>[_Leg.max, _Leg.fallback]) {
      for (final _Place place in pool) {
        final double leg = last.distanceInMetersTo(place.position);
        if (leg > reach ||
            used.contains(place) ||
            // Zwei Stationen am selben Fleck öffneten sich zugleich.
            stops.any(
              (_Stop stop) =>
                  stop.place.position.distanceInMetersTo(place.position) <
                  _Leg.min,
            )) {
          continue;
        }
        final double score = stops.isEmpty
            ? -leg
            : _score(
                leg,
                fromStart: start.distanceInMetersTo(place.position),
                hasFreshType: place.puzzles.any(
                  (FactPuzzle puzzle) => !usedTypes.contains(puzzle.type),
                ),
              );
        if (score > bestScore) {
          best = place;
          bestScore = score;
        }
      }
      if (best != null) {
        break;
      }
    }
    if (best == null) {
      break;
    }
    used.add(best);
    stops.add((
      place: best,
      puzzle: best.puzzles.firstWhere(
        (FactPuzzle puzzle) => !usedTypes.contains(puzzle.type),
        orElse: () => best!.puzzles.first,
      ),
    ));
  }
  return stops;
}

/// Am liebsten 200 m weiter, eine neue Art Rätsel, und nicht immer weiter weg:
/// Das zweite Team beginnt in der Mitte und läuft vom Ende zurück an den
/// Anfang.
double _score(
  double leg, {
  required double fromStart,
  required bool hasFreshType,
}) {
  final double off = (leg - _Leg.ideal) / 100;
  return math.exp(-0.5 * off * off) +
      (hasFreshType ? 0.3 : 0) -
      fromStart / 2000;
}
