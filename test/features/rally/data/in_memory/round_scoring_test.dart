import 'package:fact_app/features/rally/data/in_memory/round_scoring.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fixtures.dart';

/// Dieselbe Tabelle läuft im Vertrag noch einmal durch den Port. Hier zeigt ein
/// Fehler sofort auf die Rechnung.
void main() {
  for (final StationCase c in stationCases) {
    test('T7: ${c.no}, ${c.kind}', () {
      expect(
        stationPoints(
          isRight: c.answers.isNotEmpty && c.answers.last,
          attempt: c.answers.length,
          tookHint: c.takesHint,
        ),
        c.points,
      );
    });
  }

  for (final RoundCase c in roundCases) {
    test('T7: ${c.no}, ${c.title}', () {
      final DateTime start = DateTime.utc(2027, 1, 16, 14);
      const RoundPoint home = RoundPoint(48, 11);
      // Ein Grad Breite sind auf der Kugel mit 6.371 km Radius 111,195 km.
      RoundPoint pointOf(int no) =>
          RoundPoint(48 + no * c.legMeters / 111194.93, 11);

      final List<RoundRank> ranking = rankTeams(
        startPoint: home,
        startedAt: start,
        teams: <TeamRun>[
          for (final (int t, team) in c.teams.indexed)
            TeamRun(
              no: t + 1,
              stations: <StationRun>[
                for (int i = 0; i < c.stationCount; i++)
                  _run(
                    pointOf(
                      (i + t * c.stationCount ~/ c.teams.length) %
                              c.stationCount +
                          1,
                    ),
                    i < team.steps.length ? team.steps[i] : null,
                    start,
                  ),
              ],
            ),
        ],
      );
      expect(ranking, hasLength(c.teams.length));
      for (final (int t, ExpectedRank expected) in c.expected.indexed) {
        final RoundRank row = ranking.singleWhere(
          (RoundRank r) => r.team == t + 1,
        );
        expect(row.points.answers, expected.answers, reason: 'Team ${t + 1}');
        expect(row.points.speed, expected.speed, reason: 'Team ${t + 1}');
        expect(row.rank, expected.rank, reason: 'Team ${t + 1}');
        expect(row.speedRefused, expected.refused, reason: 'Team ${t + 1}');
      }
    });
  }

  for (final EstimateCase c in estimateCases) {
    test('T138: ${c.no}, ${c.title}', () {
      final Map<int, int> points = estimatePoints(c.value, <int, PlanNumber>{
        for (final (int i, PlanNumber? guess) in c.guesses.indexed)
          if (!c.excluded.contains(i + 1)) i + 1: ?guess,
      });
      expect(<int>[
        for (int no = 1; no <= c.guesses.length; no++) points[no] ?? 0,
      ], c.expected);
    });
  }

  for (final (SpeedBonus speed, List<int> expected)
      in <(SpeedBonus, List<int>)>[
        (SpeedBonus.off, <int>[0, 0, 0, 0, 0, 0, 0, 0]),
        (SpeedBonus.low, <int>[50, 30, 20, 10, 10, 10, 10, 10]),
        (SpeedBonus.high, <int>[150, 100, 60, 30, 30, 30, 30, 30]),
      ]) {
    test('S26: acht Teams, Tempo ${speed.name}', () {
      final DateTime start = DateTime.utc(2027, 1, 16, 14);
      final List<RoundRank> ranking = rankTeams(
        startPoint: const RoundPoint(48, 11),
        startedAt: start,
        speed: speed,
        teams: <TeamRun>[
          for (int no = 1; no <= 8; no++)
            TeamRun(
              no: no,
              stations: <StationRun>[
                StationRun(
                  point: const RoundPoint(48, 11),
                  state: StationState.right,
                  points: 100,
                  isReported: false,
                  settledAt: start.add(Duration(minutes: no)),
                ),
              ],
            ),
        ],
      );
      expect(ranking.map((RoundRank r) => r.points.speed), expected);
      expect(ranking.map((RoundRank r) => r.speedRefused).nonNulls, isEmpty);
    });
  }

  test('Schätzfragen zählen in die Summe, und wer früher tippte, liegt bei '
      'Gleichstand vorn', () {
    final DateTime start = DateTime.utc(2027, 1, 16, 14);
    TeamRun team(int no, int minute) => TeamRun(
      no: no,
      estimates: 100,
      stations: <StationRun>[
        StationRun(
          point: const RoundPoint(48, 11),
          state: StationState.guessed,
          points: 0,
          isReported: true,
          settledAt: start.add(Duration(minutes: minute)),
        ),
      ],
    );
    final List<RoundRank> ranking = rankTeams(
      startPoint: const RoundPoint(48, 11),
      startedAt: start,
      teams: <TeamRun>[team(1, 9), team(2, 5)],
    );
    expect(ranking.map((RoundRank r) => r.team), <int>[2, 1]);
    expect(ranking.map((RoundRank r) => r.rank), <int>[1, 2]);
    expect(ranking.first.points.estimates, 100);
    expect(ranking.first.points.answers, 0);
    expect(ranking.first.points.total, 100);
    expect(ranking.first.speedRefused, SpeedRefusal.tooManyReported);
  });

  test('wer nur den Tempo-Bonus hat, liegt bei Gleichstand hinten', () {
    final DateTime start = DateTime.utc(2027, 1, 16, 14);
    StationRun run(StationState state, int points, int minute) => StationRun(
      point: const RoundPoint(48, 11),
      state: state,
      points: points,
      isReported: false,
      settledAt: start.add(Duration(minutes: minute)),
    );
    final List<RoundRank> ranking = rankTeams(
      startPoint: const RoundPoint(48, 11),
      startedAt: start,
      teams: <TeamRun>[
        TeamRun(
          no: 1,
          stations: <StationRun>[
            for (int i = 1; i <= 3; i++) run(StationState.wrong, 0, i),
          ],
        ),
        TeamRun(
          no: 2,
          stations: <StationRun>[
            run(StationState.right, 50, 9),
            for (int i = 1; i <= 2; i++) run(StationState.skipped, 0, 9 + i),
          ],
        ),
      ],
    );
    expect(ranking.map((RoundRank r) => r.points.total), <int>[50, 50]);
    expect(ranking.map((RoundRank r) => r.team), <int>[2, 1]);
    expect(ranking.map((RoundRank r) => r.rank), <int>[1, 2]);
  });
}

StationRun _run(RoundPoint point, TeamStep? step, DateTime start) {
  final StationState state = switch (step?.deed) {
    null => StationState.ahead,
    StationDeed.right || StationDeed.second => StationState.right,
    StationDeed.wrong => StationState.wrong,
    StationDeed.skip => StationState.skipped,
  };
  return StationRun(
    point: point,
    state: state,
    points: switch (step?.deed) {
      StationDeed.right => 100,
      StationDeed.second => 50,
      _ => 0,
    },
    isReported: step?.reported ?? false,
    settledAt: step == null ? null : start.add(step.at),
  );
}
