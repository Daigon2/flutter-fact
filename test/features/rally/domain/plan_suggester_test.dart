// Der Vorschlag für die Stationen (R14, T105).
import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/plan_suggester.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plans.dart';

StationFact _fact(
  int id,
  RoundPoint point, {
  String question = 'Was hält der Löwe?',
  bool isArchived = false,
}) => StationFact(
  factId: id,
  place: 'Ort $id',
  point: point,
  isArchived: isArchived,
  puzzles: <StationPuzzle>[StationPuzzle(id: 'p$id', question: question)],
);

/// Eine Innenstadt: verstreut, nicht im Raster, mit festem Zufall.
List<StationFact> _town(int count, double radius, {int seed = 3}) {
  final math.Random random = math.Random(seed);
  return <StationFact>[
    for (int i = 1; i <= count; i++)
      _fact(
        i,
        metersOff(
          (random.nextDouble() * 2 - 1) * radius,
          (random.nextDouble() * 2 - 1) * radius,
        ),
      ),
  ];
}

RallyPlan _plan(
  List<StationFact> facts, {
  RallyAudience audience = RallyAudience.adults,
  PlanDuration duration = PlanDuration.ninety,
  RoundPoint? finish,
  int teams = 4,
}) {
  final RallyPlan wish = planOf(
    const <PlanStation>[],
    audience: audience,
    finish: finish,
    teams: teams,
  ).copyWith(duration: duration);
  return wish.copyWith(stations: suggestStations(wish, facts));
}

StationFact? Function(int) _in(List<StationFact> facts) =>
    (int id) => facts.where((StationFact f) => f.factId == id).firstOrNull;

void main() {
  group('T105', () {
    final List<StationFact> town = _town(260, 1900);
    for (final RallyAudience audience in RallyAudience.values) {
      for (final PlanDuration duration in PlanDuration.values) {
        test('${audience.name}, ${duration.minutes} Minuten', () {
          final RallyPlan plan = _plan(
            town,
            audience: audience,
            duration: duration,
          );
          final PlanRoute route = PlanRoute(plan, _in(town));

          expect(
            plan.stations,
            hasLength(audience.suggestedStations(duration)),
          );
          expect(
            route.time.inMinutes,
            lessThanOrEqualTo((duration.minutes * 1.1).round()),
          );
          // Nicht viel zu kurz: Wer zwei Stunden sagt, will nicht nach einer
          // fertig sein.
          expect(
            route.time.inMinutes,
            greaterThanOrEqualTo((duration.minutes * 0.7).round()),
          );
          final RallyPlanCheck check = RallyPlanCheck(plan, _in(town));
          expect(check.isPlayable, isTrue);
          expect(
            check.issues.map((PlanIssue issue) => issue.kind),
            isNot(
              anyOf(
                contains(PlanIssueKind.tooClose),
                contains(PlanIssueKind.unfairRoutes),
              ),
            ),
          );
        });
      }
    }

    for (final (double away, PlanDuration duration)
        in const <(double, PlanDuration)>[
          (1000, PlanDuration.ninety),
          (3000, PlanDuration.twoAndAHalfHours),
        ]) {
      test('Das Ziel liegt $away m weiter, kein Zickzack', () {
        final RoundPoint finish = metersOff(away, 0);
        final RallyPlan plan = _plan(
          _town(500, 3600),
          duration: duration,
          finish: finish,
        );
        final StationFacts facts = _in(_town(500, 3600));
        expect(
          PlanRoute(plan, facts).time.inMinutes,
          lessThanOrEqualTo((duration.minutes * 1.1).round()),
        );
        // Kein Stück führt weit vom Ziel weg.
        double farthest = 0;
        final List<RoundPoint> path = <RoundPoint>[
          plan.start.point,
          for (final PlanStation station in plan.stations)
            pointOfPlace(station.place, facts)!,
        ];
        double closest = double.infinity;
        for (final RoundPoint at in path) {
          final double left = at.metersTo(finish);
          closest = math.min(closest, left);
          farthest = math.max(farthest, left - closest);
        }
        expect(farthest, lessThan(700));
      });
    }
  });

  test('gleiche Fakten, gleicher Vorschlag', () {
    final List<StationFact> town = _town(200, 1500);
    expect(_plan(town), _plan(town.reversed.toList()));
  });

  test('Mit wenigen Orten wird sie kürzer, unter drei bleibt es dabei', () {
    expect(_plan(_town(5, 400)).stations, hasLength(5));
    expect(_plan(_town(2, 400)).stations, hasLength(2));
    expect(_plan(const <StationFact>[]).stations, isEmpty);
  });

  test('Weit weg liegende Orte kommen nicht dazu', () {
    final List<StationFact> facts = <StationFact>[
      ..._town(4, 400),
      for (int i = 0; i < 20; i++) _fact(100 + i, metersOff(9000 + i * 200, 0)),
    ];
    expect(_plan(facts).stations, hasLength(4));
  });

  test('Archiviertes und Fragen mit Eintritt bleiben draußen', () {
    final List<StationFact> facts = <StationFact>[
      ..._town(6, 500),
      for (int i = 0; i < 6; i++)
        _fact(50 + i, metersOff(60 * i, 250), isArchived: true),
      for (int i = 0; i < 6; i++)
        _fact(
          70 + i,
          metersOff(60 * i, -250),
          question: 'Was steht im Inneren der Krypta?',
        ),
    ];
    final RallyPlan plan = _plan(facts);
    expect(
      plan.stations.map((PlanStation s) => (s.place as FactPlace).factId),
      everyElement(lessThan(50)),
    );
  });

  test('Kein Ort zweimal, und keine zwei am selben Fleck', () {
    final List<StationFact> facts = <StationFact>[
      for (final StationFact fact in _town(60, 900)) ...<StationFact>[
        fact,
        _fact(1000 + fact.factId, fact.point),
      ],
    ];
    final RallyPlan plan = _plan(facts);
    expect(
      RallyPlanCheck(plan, _in(facts)).issues.map((PlanIssue i) => i.kind),
      isNot(contains(PlanIssueKind.tooClose)),
    );
  });

  test('5.000 Orte dauern beim Ziehen am Regler nicht spürbar', () {
    final List<StationFact> facts = _town(5000, 6000);
    final Stopwatch watch = Stopwatch()..start();
    _plan(facts, duration: PlanDuration.threeHours);
    expect(watch.elapsedMilliseconds, lessThan(600));
  });

  group('eine Station dazu', () {
    final List<StationFact> town = _town(80, 900);

    test('an die Stelle mit dem kleinsten Umweg', () {
      final RallyPlan plan = planAlong(ring(400, 4));
      final StationFact between = _fact(7, metersOff(220, -220));
      expect(bestPlaceFor(between.point, plan, _in(town)), 3);
    });

    test('Vorschläge liegen nah am Weg und sind noch nicht dabei', () {
      final RallyPlan plan = _plan(town);
      final List<StationFact> more = additionsFor(plan, _in(town), town);
      final Set<int> used = <int>{
        for (final PlanStation s in plan.stations)
          (s.place as FactPlace).factId,
      };
      expect(more, isNotEmpty);
      expect(
        more.map((StationFact f) => f.factId).toSet().intersection(used),
        isEmpty,
      );
      expect(more.length, lessThanOrEqualTo(12));
    });
  });
}
