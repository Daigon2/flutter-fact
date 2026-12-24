/// Wege und Zeiten eines Plans. Reine Schätzung, der Server rechnet nichts
/// davon.
library;

import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_order.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Wo eine Station liegt, `null`, wenn ihr Fakt verschwunden ist.
RoundPoint? pointOfPlace(PlanPlace place, StationFacts facts) =>
    switch (place) {
      FactPlace(:final int factId) => facts(factId)?.point,
      OwnPlace(:final RoundPoint point) => point,
    };

/// Der Weg eines Plans. Eine Station, deren Fakt verschwunden ist, fehlt darin.
final class PlanRoute {
  /// Liest die Orte aus [plan].
  PlanRoute(this._plan, StationFacts facts)
    : _stops = <({RoundPoint point, bool asks})>[
        for (final PlanStation station in _plan.stations)
          if (pointOfPlace(station.place, facts) case final RoundPoint point)
            (point: point, asks: station.question != null),
      ];

  final RallyPlan _plan;
  final List<({RoundPoint point, bool asks})> _stops;

  RoundPoint get _start => _plan.start.point;
  RoundPoint get _end => (_plan.finish ?? _plan.start).point;

  /// Fußweg vom Start über alle Stationen zum Ziel, in ganzen Metern.
  int get meters => _stops.isEmpty
      ? 0
      : _walk(<RoundPoint>[
          _start,
          for (final ({RoundPoint point, bool asks}) stop in _stops) stop.point,
          _end,
        ]);

  /// Wie lange die Gruppe unterwegs ist, bis zum Ziel. Das zeigt der Editor.
  Duration get time => _walkingTime(meters) + _stay;

  /// Wann das langsamste von [teamCount] Teams seine letzte Station hinter sich
  /// hat. Danach läuft die Uhr der Runde nicht mehr, der Weg zum Ziel zählt
  /// also nicht. Damit vergleicht man ein Zeitlimit (E-741).
  Duration playingTime(int teamCount) {
    int longest = 0;
    for (int team = 1; team <= teamCount; team++) {
      longest = math.max(
        longest,
        _walk(<RoundPoint>[_start, ..._orderOf(team, teamCount)]),
      );
    }
    return _walkingTime(longest) + _stay;
  }

  /// Wie gerecht die Wege für [teamCount] Teams sind.
  RouteFairness fairness(int teamCount) {
    final List<double> loops = <double>[];
    final List<double> accesses = <double>[];
    final List<int> meters = <int>[];
    for (int team = 1; team <= teamCount; team++) {
      final List<RoundPoint> order = _orderOf(team, teamCount);
      final double loop = airMetersAlong(order) * RoundRules.detour;
      final double access = order.isEmpty
          ? 0
          : (_start.metersTo(order.first) + order.last.metersTo(_end)) *
                RoundRules.detour;
      loops.add(loop);
      accesses.add(access);
      meters.add((loop + access).round());
    }
    // Bei einer Schleife laufen alle fast dasselbe, der Unterschied steckt im
    // Weg hin und zurück. Er zählt deshalb höchstens eine mittlere Etappe
    // länger als beim Team mit dem kürzesten.
    final int legs = teamCount * math.max(0, _stops.length - 1);
    final double averageLeg = legs == 0
        ? 0
        : loops.fold<double>(0, (double sum, double loop) => sum + loop) / legs;
    final double most = accesses.reduce(math.min) + averageLeg;
    final List<int> compared = <int>[
      for (final (int i, double loop) in loops.indexed)
        (loop + math.min(accesses[i], most)).round(),
    ];
    final int longest = compared.reduce(math.max);
    final int shortest = compared.reduce(math.min);
    return RouteFairness(
      metersOfTeams: meters,
      ratio: longest == 0
          ? 1
          : shortest == 0
          ? double.infinity
          : longest / shortest,
    );
  }

  /// Für welche Zahlen von Teams die Wege ungleich sind.
  List<int> get unfairTeamCounts => <int>[
    if (_stops.isNotEmpty)
      for (int n = PlanRules.minTeams; n <= PlanRules.maxTeams; n++)
        if (!fairness(n).isFair) n,
  ];

  List<RoundPoint> _orderOf(int team, int teamCount) => <RoundPoint>[
    for (final int i in stationOrder(
      team: team,
      teamCount: teamCount,
      stationCount: _stops.length,
    ))
      _stops[i].point,
  ];

  static int _walk(List<RoundPoint> points) =>
      (airMetersAlong(points) * RoundRules.detour).round();

  Duration _walkingTime(int meters) => Duration(
    minutes: (meters * 60 / 1000 / _plan.audience.kmPerHour).round(),
  );

  Duration get _stay => Duration(
    minutes: _stops.fold(
      0,
      (int sum, ({RoundPoint point, bool asks}) stop) =>
          sum +
          (stop.asks
              ? _plan.audience.minutesPerQuestion
              : PlanRules.minutesWithoutQuestion),
    ),
  );
}

/// Was [PlanRoute.fairness] herausfindet.
final class RouteFairness {
  /// Erzeugt den Befund.
  const RouteFairness({required this.metersOfTeams, required this.ratio});

  /// Der ganze Fußweg je Team, Team 1 zuerst.
  final List<int> metersOfTeams;

  /// Längster durch kürzester Weg, der Weg hin und zurück gedeckelt.
  final double ratio;

  /// Laufen alle etwa gleich weit?
  bool get isFair => ratio <= PlanRules.fairRatio;
}
