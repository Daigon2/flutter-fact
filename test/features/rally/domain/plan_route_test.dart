import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import '../support/plans.dart';

StationFact? _noFacts(int factId) => null;

PlanRoute _route(RallyPlan plan) => PlanRoute(plan, _noFacts);

/// `route_cases.json` ist mit `rally-engine.js` des Prototyps gerechnet.
void main() {
  for (final RouteCase c in routeCases) {
    final PlanRoute route = _route(
      planAlong(
        <RoundPoint>[
          for (final (num east, num north) in c.stations)
            metersOff(east, north),
        ],
        finish: switch (c.finish) {
          (final num east, final num north) => metersOff(east, north),
          null => null,
        },
      ),
    );

    test('T100: ${c.no}, ${c.title}', () {
      expect(c.teams.keys, <int>[2, 3, 4, 5, 6, 7, 8]);
      for (final MapEntry<int, ExpectedFairness>(
            key: int teams,
            value: ExpectedFairness expected,
          )
          in c.teams.entries) {
        final RouteFairness fairness = route.fairness(teams);
        expect(fairness.metersOfTeams, expected.meters, reason: '$teams Teams');
        expect(
          fairness.ratio,
          closeTo(expected.ratio, 0.00006),
          reason: '$teams Teams',
        );
        expect(fairness.isFair, expected.isFair, reason: '$teams Teams');
      }
      expect(route.unfairTeamCounts, <int>[
        for (final MapEntry<int, ExpectedFairness>(:int key, :value)
            in c.teams.entries)
          if (!value.isFair) key,
      ]);
    });

    test('${c.no}: Länge und Dauer wie im Prototyp', () {
      expect(route.meters, c.meters);
      expect(route.time, Duration(minutes: c.minutes));
    });
  }

  test('T100: genau 1,25 ist fair', () {
    final PlanRoute route = _route(planAlong(line(200, 100, 3)));
    expect(route.fairness(2).ratio, PlanRules.fairRatio);
    expect(route.fairness(2).isFair, isTrue);
  });

  group('T177: das Zeitlimit gilt dem langsamsten Team bis zur letzten '
      'Station', () {
    test('der Rückweg zählt nicht', () {
      final PlanRoute route = _route(planAlong(ring(350, 8)));
      expect(route.time, const Duration(minutes: 82));
      expect(route.playingTime(4), const Duration(minutes: 75));
    });

    test('ein Team, das in der Mitte beginnt, läuft weiter', () {
      final PlanRoute route = _route(planAlong(line(200, 300, 6)));
      expect(route.time, const Duration(minutes: 90));
      expect(route.playingTime(2), const Duration(minutes: 98));
    });
  });

  test('Tempo und Aufenthalt hängen an der Zielgruppe', () {
    Duration time(RallyAudience audience) =>
        _route(planAlong(line(1000, 0, 1), audience: audience)).time;
    // 2.600 m hin und zurück.
    expect(time(RallyAudience.adults), const Duration(minutes: 39 + 4));
    expect(time(RallyAudience.bachelorParty), const Duration(minutes: 45 + 4));
    expect(time(RallyAudience.school), const Duration(minutes: 45 + 4));
    expect(time(RallyAudience.kids), const Duration(minutes: 52 + 5));
  });

  test('ohne Frage bleibt man nur zwei Minuten', () {
    final PlanRoute route = _route(
      planOf(<PlanStation>[
        ownStation(metersOff(0, 1000), question: null, text: 'Schaut hoch.'),
      ]),
    );
    expect(route.time, const Duration(minutes: 39 + 2));
  });

  test('ohne Stationen ist der Weg null', () {
    final PlanRoute route = _route(planOf(const <PlanStation>[]));
    expect(route.meters, 0);
    expect(route.time, Duration.zero);
    expect(route.playingTime(4), Duration.zero);
    expect(route.unfairTeamCounts, isEmpty);
  });

  test('ein Fakt zählt dort, wo er liegt, ein verschwundener gar nicht', () {
    final RallyPlan plan = planOf(<PlanStation>[
      const PlanStation(place: FactPlace(1)),
      const PlanStation(place: FactPlace(2)),
    ]);
    final PlanRoute route = PlanRoute(
      plan,
      (int id) => id == 1
          ? StationFact(
              factId: 1,
              place: 'Dom',
              point: metersOff(0, 1000),
              puzzles: const <StationPuzzle>[],
            )
          : null,
    );
    expect(route.meters, 2600);
    expect(route.time, const Duration(minutes: 39 + 2));
  });
}
