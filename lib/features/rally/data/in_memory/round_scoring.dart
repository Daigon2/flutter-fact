/// Wie der Server Punkte rechnet (`nv1-rallye-faelle.md` 1.5).
///
/// Liegt bei der Attrappe und nicht in `domain`, damit keine Seite daran kommt
/// (Regel 17): Die App zeigt Punkte, sie rechnet sie nicht. Die zweite Fassung
/// steht in der Datenbank, `scoring_cases.json` hält beide zusammen.
library;

import 'dart:math';

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_order.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Tempo-Bonus je Platz. Dahinter bekommt jeder den letzten Wert (S26). Der
/// Schnellstart hat immer den niedrigen.
List<int> _bonusOf(SpeedBonus speed) => switch (speed) {
  SpeedBonus.off => const <int>[],
  SpeedBonus.low => const <int>[50, 30, 20, 10],
  SpeedBonus.high => const <int>[150, 100, 60, 30],
};

/// Was die Nähe zum echten Wert bringt, je Platz. Dahinter immer der letzte:
/// Wer tippt, bekommt mehr, als wer auslässt (S22).
const List<int> _estimateBonus = <int>[100, 70, 50, 30];

/// Schneller geht niemand zu Fuß über die ganze Runde.
const double _maxPaceKmh = 8;

/// So viele Stationen darf man auslassen, ohne den Bonus zu verlieren.
const int _freeSkips = 1;

/// Punkte einer beantworteten Station: 25 % weniger mit Hinweis, die Hälfte im
/// zweiten Versuch, kaufmännisch gerundet.
int stationPoints({
  required bool isRight,
  required int attempt,
  required bool tookHint,
}) {
  if (!isRight) {
    return 0;
  }
  final int percent = (tookHint ? 75 : 100) * (attempt == 2 ? 50 : 100);
  return (RoundRules.fullPoints * percent + 5000) ~/ 10000;
}

/// Punkte einer Schätzfrage je Teamnummer. [guesses] hat nur Teams in der
/// Wertung. Wer gleich weit weg liegt, teilt sich den Platz, und der nächste
/// fällt aus (S21).
Map<int, int> estimatePoints(PlanNumber value, Map<int, PlanNumber> guesses) {
  int offBy(PlanNumber guess) => (guess.thousandths - value.thousandths).abs();
  return <int, int>{
    for (final MapEntry<int, PlanNumber>(key: int team, value: PlanNumber guess)
        in guesses.entries)
      team:
          _estimateBonus[min(
            _estimateBonus.length - 1,
            guesses.values
                .where((PlanNumber other) => offBy(other) < offBy(guess))
                .length,
          )],
  };
}

/// Eine Station, wie ein Team sie hinter sich hat.
final class StationRun {
  /// Erzeugt eine Station.
  const StationRun({
    required this.point,
    required this.state,
    required this.points,
    required this.isReported,
    required this.settledAt,
    this.wasAnswered = false,
    this.isOwn = false,
  });

  /// Wo sie liegt.
  final RoundPoint point;

  /// Wie sie ausging.
  final StationState state;

  /// Was sie einbrachte.
  final int points;

  /// War die Ankunft nur gemeldet?
  final bool isReported;

  /// Wann sie erledigt war.
  final DateTime? settledAt;

  /// War sie beantwortet, bevor die Leitung sie schloss?
  final bool wasAnswered;

  /// Hat die Leitung die Frage selbst geschrieben? Dann zählt sie nicht für die
  /// Coins, sonst schriebe man sich leichte Fragen.
  final bool isOwn;

  /// Von der Leitung geschlossen. Für Punkte, Bonus und Weg gibt es sie nicht.
  bool get isClosed => state == StationState.closed;

  /// Beantwortet, also erledigt und nicht ausgelassen.
  bool get isAnswered =>
      state == StationState.right ||
      state == StationState.wrong ||
      state == StationState.guessed;

  /// War das Team dort? Auch an einer Station ohne Frage.
  bool get wasReached => isAnswered || state == StationState.visited;

  /// Brachte sie etwas ein? Eine Schätzung immer.
  bool get _scored => points > 0 || state == StationState.guessed;
}

/// Mehr als die Hälfte davon nur gemeldet?
bool _mostlyReported(Iterable<StationRun> reached) =>
    reached.where((StationRun s) => s.isReported).length * 2 > reached.length;

/// Eine Mannschaft mit ihren Stationen in ihrer Reihenfolge.
final class TeamRun {
  /// Erzeugt ein Team.
  const TeamRun({
    required this.no,
    required this.stations,
    this.isExcluded = false,
    this.adjustments = const <PointsAdjustment>[],
    this.estimates = 0,
  });

  /// Die Nummer.
  final int no;

  /// Die Stationen.
  final List<StationRun> stations;

  /// Spielt es außer Wertung?
  final bool isExcluded;

  /// Was die Leitung gegeben und abgezogen hat.
  final List<PointsAdjustment> adjustments;

  /// Punkte aus Schätzfragen.
  final int estimates;

  Iterable<StationRun> get _forReward => stations.where(
    (StationRun s) => !s.isOwn && (s.isAnswered || s.wasAnswered),
  );

  /// Wie viele FACT-Rätsel beantwortet sind, auch danach geschlossene. Daran
  /// hängen Coins.
  int get answered => _forReward.length;

  /// War das Team an mehr als der Hälfte davon nur nach eigener Angabe?
  bool get isMostlyReported => _mostlyReported(_forReward);

  int get _adjusted =>
      adjustments.fold(0, (int sum, PointsAdjustment a) => sum + a.points);

  Iterable<StationRun> get _counting =>
      stations.where((StationRun s) => !s.isClosed);

  int get _points =>
      stations.fold(0, (int sum, StationRun s) => sum + s.points);

  /// Die letzte Station, die Punkte brachte. Weiterspielen schadet so nie.
  DateTime? get _lastScoredAt =>
      _latest(stations.where((StationRun s) => s._scored));

  DateTime? _finishedAt() =>
      _counting.every((StationRun s) => s.state.isSettled)
      ? _latest(_counting)
      : null;

  static DateTime? _latest(Iterable<StationRun> stations) => stations
      .map((StationRun s) => s.settledAt)
      .nonNulls
      .fold<DateTime?>(
        null,
        (DateTime? a, DateTime b) => a == null || b.isAfter(a) ? b : a,
      );
}

/// Die Rangliste, bester zuerst. Mit einem Team ohne Platz und ohne Bonus. Teams
/// außer Wertung stehen am Schluss, die anderen rücken auf (S24b).
///
/// Mit [isWalked] `false` öffnen sich die Fragen überall. Dann sagt weder eine
/// gemeldete Ankunft noch das Gehtempo etwas aus.
List<RoundRank> rankTeams({
  required RoundPoint startPoint,
  required DateTime startedAt,
  required List<TeamRun> teams,
  SpeedBonus speed = SpeedBonus.low,
  bool isWalked = true,
}) {
  // Der Bonus gilt dem schnelleren Team. Allein gibt es keins.
  final Map<int, SpeedRefusal?> refused = <int, SpeedRefusal?>{
    if (teams.length > 1 && speed != SpeedBonus.off)
      for (final TeamRun team in teams)
        if (!team.isExcluded)
          team.no: _refusal(startPoint, startedAt, team, isWalked: isWalked),
  };
  final Map<int, int> bonus = _speed(_bonusOf(speed), <TeamRun>[
    for (final TeamRun team in teams)
      if (refused.containsKey(team.no) && refused[team.no] == null) team,
  ]);
  RankPoints pointsOf(TeamRun team) => RankPoints(
    answers: team._points,
    speed: bonus[team.no] ?? 0,
    estimates: team.estimates,
    adjustment: team._adjusted,
  );
  int total(TeamRun team) => pointsOf(team).total;

  // Ein Team ohne eine einzige punktende Station liegt bei Gleichstand hinten.
  int compare(TeamRun a, TeamRun b) {
    if (a.isExcluded != b.isExcluded) {
      return a.isExcluded ? 1 : -1;
    }
    final int byPoints = total(b).compareTo(total(a));
    if (byPoints != 0) {
      return byPoints;
    }
    final DateTime? left = a._lastScoredAt;
    final DateTime? right = b._lastScoredAt;
    if (left == null || right == null) {
      return (left == null ? 1 : 0) - (right == null ? 1 : 0);
    }
    return left.compareTo(right);
  }

  final List<TeamRun> sorted = <TeamRun>[...teams]
    ..sort((TeamRun a, TeamRun b) {
      final int order = compare(a, b);
      return order != 0 ? order : a.no.compareTo(b.no);
    });
  return <RoundRank>[
    for (final TeamRun team in sorted)
      RoundRank(
        team: team.no,
        points: pointsOf(team),
        rank: teams.length < 2 || team.isExcluded
            ? null
            : 1 + sorted.where((TeamRun t) => compare(t, team) < 0).length,
        speedRefused: refused[team.no],
        isExcluded: team.isExcluded,
        adjustments: team.adjustments,
      ),
  ];
}

/// Warum [team] keinen Tempo-Bonus bekommt, `null`, wenn doch.
SpeedRefusal? _refusal(
  RoundPoint startPoint,
  DateTime startedAt,
  TeamRun team, {
  required bool isWalked,
}) {
  final DateTime? at = team._finishedAt();
  if (at == null) {
    return SpeedRefusal.notFinished;
  }
  if (team._counting.where((StationRun s) => !s.wasReached).length >
      _freeSkips) {
    return SpeedRefusal.skipped;
  }
  if (!isWalked) {
    return null;
  }
  if (_mostlyReported(team._counting.where((StationRun s) => s.wasReached))) {
    return SpeedRefusal.tooManyReported;
  }
  return _isTooFast(startPoint, team, at.difference(startedAt))
      ? SpeedRefusal.tooFast
      : null;
}

/// Der Bonus der [finishers] nach [bonus], je Nummer. Alle sind fertig.
Map<int, int> _speed(List<int> bonus, List<TeamRun> finishers) => <int, int>{
  for (final TeamRun team in finishers)
    team.no:
        bonus[min(
          bonus.length - 1,
          finishers
              .where(
                (TeamRun other) =>
                    other._finishedAt()!.isBefore(team._finishedAt()!),
              )
              .length,
        )],
};

/// Luftlinie vom Start über alle besuchten Stationen, mal Umweg. Ausgelassene
/// zählen nicht, dorthin musste niemand. Der Rückweg auch nicht: Die Zeit
/// endet mit der letzten Station.
bool _isTooFast(RoundPoint startPoint, TeamRun team, Duration time) {
  final double meters = airMetersAlong(<RoundPoint>[
    startPoint,
    for (final StationRun station in team.stations)
      if (station.wasReached) station.point,
  ]);
  final double hours = time.inMilliseconds / Duration.millisecondsPerHour;
  return meters * RoundRules.detour / 1000 > _maxPaceKmh * hours;
}
