import 'dart:math' as math;

import 'package:fact_app/app/rally/round_route_planner.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/city_facts.dart';

/// Die Route der Runde (T54 bis T57). Alles liegt auf einem Meterraster um
/// [home]; die Funktion ist rein und würfelt nicht.
void main() {
  RoundRoute? plan(
    List<Fact> facts, {
    RoundDuration duration = RoundDuration.sixty,
    int teams = 1,
    RoundPoint start = home,
    Set<String> shown = const <String>{},
    Set<String> refused = const <String>{},
  }) =>
      roundRoutePlanner(
        facts: facts,
        appLanguages: const <String>['de', 'en'],
        languageCode: 'de',
      )(
        RouteWish(
          start: start,
          duration: duration,
          teamCount: teams,
          shown: shown,
          refused: refused,
        ),
      );

  group('T54 Länge und Zeit', () {
    for (final (RoundDuration duration, int goal) in <(RoundDuration, int)>[
      (RoundDuration.thirty, 3),
      (RoundDuration.sixty, 6),
      (RoundDuration.ninety, 8),
    ]) {
      for (final int teams in <int>[1, 2]) {
        test('dichte Stadt, ${duration.minutes} min, $teams Team(s): '
            '$goal Stationen', () {
          final RoundRoute route = plan(
            grid(spacing: 130),
            duration: duration,
            teams: teams,
          )!;
          expect(route.stations, hasLength(goal));
          expect(route.isMoved, isFalse);
          expect(route.start, home);
          expect(route.time, lessThanOrEqualTo(duration.asDuration));
          for (int team = 1; team <= teams; team++) {
            expect(
              _time(route, team: team, teams: teams),
              lessThanOrEqualTo(duration.asDuration),
            );
          }
          _expectSpacing(route);
        });
      }

      test('dünne Stadt, ${duration.minutes} min: lieber weniger Stationen '
          'als zu lang', () {
        final RoundRoute? route = plan(
          grid(spacing: 520),
          duration: duration,
          teams: 2,
        );
        if (route == null) {
          // Drei Stationen im Abstand von 520 m sind in 30 min nicht zu
          // schaffen.
          expect(duration, RoundDuration.thirty);
          return;
        }
        expect(route.stations.length, inInclusiveRange(3, goal));
        for (final int team in <int>[1, 2]) {
          expect(
            _time(route, team: team, teams: 2),
            lessThanOrEqualTo(duration.asDuration),
          );
        }
        _expectSpacing(route);
      });
    }

    test('die Länge ist der Fußweg, nicht die Luftlinie', () {
      final RoundRoute route = plan(grid(spacing: 130))!;
      expect(route.lengthMeters, closeTo(_air(route) * 1.3, 0.5));
    });

    test('gleiche Orte ergeben die gleiche Route', () {
      expect(
        plan(grid(spacing: 130))!.puzzleVersionIds,
        plan(grid(spacing: 130))!.puzzleVersionIds,
      );
    });
  });

  group('T55 Andere Route', () {
    test('zeigt andere Stationen, solange es welche gibt', () {
      final List<Fact> facts = grid(spacing: 130, reach: 2);
      final Set<String> shown = <String>{};
      int routes = 0;
      while (true) {
        final RoundRoute? route = plan(
          facts,
          duration: RoundDuration.thirty,
          shown: shown,
        );
        if (route == null) {
          break;
        }
        routes++;
        expect(shown.intersection(route.puzzleVersionIds.toSet()), isEmpty);
        shown.addAll(route.puzzleVersionIds);
      }
      expect(routes, greaterThan(2));
    });

    test('verlegt dafür nicht den Start', () {
      final List<Fact> facts = <Fact>[
        for (int i = 1; i <= 3; i++) place(i, north: i * 150),
        ...grid(spacing: 130, reach: 2, north: 1300, firstId: 100),
      ];
      final RoundRoute first = plan(facts, duration: RoundDuration.thirty)!;
      expect(first.isMoved, isFalse);
      expect(
        plan(
          facts,
          duration: RoundDuration.thirty,
          shown: first.puzzleVersionIds.toSet(),
        ),
        isNull,
      );
    });
  });

  group('T56 zu wenig am Standort', () {
    test('ein dichter Fleck in 1,4 km gewinnt, der Weg zählt mit', () {
      final RoundRoute route = plan(<Fact>[
        place(1, north: 100),
        ...grid(spacing: 130, reach: 2, north: 1500, firstId: 100),
      ])!;
      expect(route.isMoved, isTrue);
      expect(route.startName, 'Ort 107');
      expect(route.walkMeters, closeTo(1370, 2));
      expect(route.walkTime, _walk(route.walkMeters));
      expect(
        _time(route, team: 1, teams: 1) + route.walkTime,
        lessThanOrEqualTo(const Duration(hours: 1)),
      );
      expect(route.time, greaterThan(route.walkTime));
    });

    test('ein Fleck in 2 km geht, wenn die Zeit reicht', () {
      final List<Fact> facts = grid(spacing: 130, reach: 2, north: 2260);
      expect(
        plan(facts, duration: RoundDuration.ninety)!.walkMeters,
        closeTo(2000, 5),
      );
      expect(plan(facts, duration: RoundDuration.thirty), isNull);
    });

    test('ein Fleck in 6 km ist eine Absage', () {
      expect(
        plan(
          grid(spacing: 130, reach: 2, north: 6300),
          duration: RoundDuration.ninety,
        ),
        isNull,
      );
    });

    test('vier Stationen hier, viele nebenan: für 90 min lohnt der Weg', () {
      final List<Fact> facts = <Fact>[
        for (int i = 1; i <= 4; i++) place(i, north: -i * 150),
        ...grid(spacing: 130, reach: 2, north: 1100, firstId: 100),
      ];
      expect(plan(facts, duration: RoundDuration.ninety)!.isMoved, isTrue);
      expect(plan(facts, duration: RoundDuration.thirty)!.isMoved, isFalse);
    });

    test('gar nichts in der Nähe', () {
      expect(plan(const <Fact>[]), isNull);
    });
  });

  group('T57 nur passende Rätsel', () {
    List<Fact> with_(FactPuzzle odd) => <Fact>[
      place(1, north: 150),
      place(2, north: 300),
      place(3, north: 450),
      place(4, north: 600, puzzles: <FactPuzzle>[odd]),
    ];

    for (final (String why, FactPuzzle odd) in <(String, FactPuzzle)>[
      ('nur auf Deutsch', puzzle(4, languages: const <String>['de'])),
      ('Schätzfrage', puzzle(4, type: 'estimate')),
      ('Foto', puzzle(4, type: 'foto-beweis')),
      ('unauffindbar', puzzle(4, findability: FactPuzzle.notFindable)),
      ('ohne Fassung', const FactPuzzle(question: 'Was?', id: 'p4')),
    ]) {
      test('$why bleibt draußen', () {
        expect(
          plan(with_(odd))!.puzzleVersionIds,
          unorderedEquals(<String>['v1', 'v2', 'v3']),
        );
      });
    }

    test('Kompass geht', () {
      expect(
        plan(with_(puzzle(4, type: 'kompass')))!.puzzleVersionIds,
        contains('v4'),
      );
    });

    test('am selben Ort zählt das passende von mehreren', () {
      final RoundRoute route = plan(<Fact>[
        place(1, north: 150),
        place(2, north: 300),
        place(
          3,
          north: 450,
          puzzles: <FactPuzzle>[
            puzzle(31, type: 'foto-beweis'),
            puzzle(32),
          ],
        ),
      ])!;
      expect(route.puzzleVersionIds, contains('v32'));
    });

    test('was der Server nicht nimmt, kommt nicht wieder', () {
      final RoundRoute route = plan(
        grid(spacing: 130),
        refused: const <String>{'v41', 'v42'},
      )!;
      expect(route.puzzleVersionIds, isNot(contains('v41')));
      expect(route.puzzleVersionIds, isNot(contains('v42')));
    });

    test('archivierte Fakten und solche ohne Ort bleiben draußen', () {
      expect(
        plan(<Fact>[
          place(1, north: 150),
          place(2, north: 300),
          place(3, north: 450).copyWith(isArchived: true),
        ]),
        isNull,
      );
    });
  });

  test('alle Stationen liegen in einer Stadt', () {
    final RoundRoute route = plan(<Fact>[
      for (int i = 1; i <= 4; i++) place(i, north: i * 150),
      for (int i = 5; i <= 9; i++) place(i, north: -i * 100, city: 'nachbar'),
    ], duration: RoundDuration.ninety)!;
    expect(route.cityId.value, 'stadt');
    expect(
      route.puzzleVersionIds,
      unorderedEquals(<String>['v1', 'v2', 'v3', 'v4']),
    );
  });
}

MapPosition _at(RoundPoint point) =>
    MapPosition(latitude: point.latitude, longitude: point.longitude);

double _air(RoundRoute route, {int team = 1, int teams = 1}) {
  final int offset = ((team - 1) * route.stations.length / teams).round();
  MapPosition last = _at(route.start);
  double sum = 0;
  for (int i = 0; i < route.stations.length; i++) {
    final MapPosition next = _at(
      route.stations[(i + offset) % route.stations.length].point,
    );
    sum += last.distanceInMetersTo(next);
    last = next;
  }
  return sum;
}

Duration _walk(double air) =>
    Duration(seconds: (air * 1.3 / 4000 * 3600).ceil());

Duration _time(RoundRoute route, {required int team, required int teams}) =>
    _walk(_air(route, team: team, teams: teams)) +
    const Duration(minutes: 4) * route.stations.length;

void _expectSpacing(RoundRoute route) {
  double nearest = double.infinity;
  for (int i = 1; i < route.stations.length; i++) {
    nearest = math.min(
      nearest,
      _at(
        route.stations[i - 1].point,
      ).distanceInMetersTo(_at(route.stations[i].point)),
    );
  }
  expect(nearest, greaterThanOrEqualTo(100));
}
