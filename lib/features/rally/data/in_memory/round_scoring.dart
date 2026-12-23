/// Wie der Server Punkte rechnet (`nv1-rallye-faelle.md` 1.5).
///
/// Liegt bei der Attrappe und nicht in `domain`, damit keine Seite daran kommt
/// (Regel 17): Die App zeigt Punkte, sie rechnet sie nicht. Die zweite Fassung
/// steht in der Datenbank, `scoring_cases.json` hält beide zusammen.
library;

import 'dart:math';

import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Tempo-Bonus für Platz 1 und 2.
const List<int> _speedBonus = <int>[50, 30];

/// Schneller geht niemand zu Fuß über die ganze Runde.
const double _maxPaceKmh = 8;

/// So viel länger als die Luftlinie ist ein Fußweg.
const double _detour = 1.3;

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

/// Eine Station, wie ein Team sie hinter sich hat.
final class StationRun {
  /// Erzeugt eine Station.
  const StationRun({
    required this.point,
    required this.state,
    required this.points,
    required this.isReported,
    required this.settledAt,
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

  /// Beantwortet, also erledigt und nicht ausgelassen.
  bool get isAnswered =>
      state == StationState.right || state == StationState.wrong;
}

/// Eine Mannschaft mit ihren Stationen in ihrer Reihenfolge.
final class TeamRun {
  /// Erzeugt ein Team.
  const TeamRun({required this.no, required this.stations});

  /// Die Nummer.
  final int no;

  /// Die Stationen.
  final List<StationRun> stations;

  /// Wie viele beantwortet sind.
  int get answered => stations.where((StationRun s) => s.isAnswered).length;

  /// Mehr als die Hälfte der beantworteten nur gemeldet?
  bool get isMostlyReported =>
      stations.where((StationRun s) => s.isAnswered && s.isReported).length *
          2 >
      answered;

  int get _points =>
      stations.fold(0, (int sum, StationRun s) => sum + s.points);

  /// Die letzte Station, die Punkte brachte. Weiterspielen schadet so nie.
  DateTime? get _lastScoredAt =>
      _latest(stations.where((StationRun s) => s.points > 0));

  DateTime? _finishedAt() => stations.every((StationRun s) => s.state.isSettled)
      ? _latest(stations)
      : null;

  static DateTime? _latest(Iterable<StationRun> stations) => stations
      .map((StationRun s) => s.settledAt)
      .nonNulls
      .fold<DateTime?>(
        null,
        (DateTime? a, DateTime b) => a == null || b.isAfter(a) ? b : a,
      );
}

/// Die Rangliste, bester zuerst. Mit einem Team ohne Platz und ohne Bonus.
List<RoundRank> rankTeams({
  required RoundPoint startPoint,
  required DateTime startedAt,
  required List<TeamRun> teams,
}) {
  final Map<int, int> speed = teams.length < 2
      ? const <int, int>{}
      : _speed(startPoint, startedAt, teams);
  int total(TeamRun team) => team._points + (speed[team.no] ?? 0);

  // Ein Team ohne eine einzige punktende Station liegt bei Gleichstand hinten.
  int compare(TeamRun a, TeamRun b) {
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
        points: RankPoints(answers: team._points, speed: speed[team.no] ?? 0),
        rank: teams.length < 2
            ? null
            : 1 + sorted.where((TeamRun t) => compare(t, team) < 0).length,
      ),
  ];
}

Map<int, int> _speed(
  RoundPoint startPoint,
  DateTime startedAt,
  List<TeamRun> teams,
) {
  final Map<int, DateTime> finished = <int, DateTime>{};
  for (final TeamRun team in teams) {
    final DateTime? at = team._finishedAt();
    final int skipped = team.stations.length - team.answered;
    if (at != null &&
        skipped <= _freeSkips &&
        !team.isMostlyReported &&
        !_isTooFast(startPoint, team, at.difference(startedAt))) {
      finished[team.no] = at;
    }
  }
  return <int, int>{
    for (final MapEntry<int, DateTime>(:int key, :DateTime value)
        in finished.entries)
      key:
          _speedBonus[finished.values
              .where((DateTime other) => other.isBefore(value))
              .length],
  };
}

/// Luftlinie vom Start über alle besuchten Stationen, mal Umweg. Ausgelassene
/// zählen nicht, dorthin musste niemand. Der Rückweg auch nicht: Die Zeit
/// endet mit der letzten Station.
bool _isTooFast(RoundPoint startPoint, TeamRun team, Duration time) {
  double meters = 0;
  RoundPoint from = startPoint;
  for (final StationRun station in team.stations) {
    if (station.isAnswered) {
      meters += _metersBetween(from, station.point);
      from = station.point;
    }
  }
  final double hours = time.inMilliseconds / Duration.millisecondsPerHour;
  return meters * _detour / 1000 > _maxPaceKmh * hours;
}

double _metersBetween(RoundPoint a, RoundPoint b) {
  const double radius = 6371000;
  double rad(double degrees) => degrees * pi / 180;
  final double lat = sin(rad(b.latitude - a.latitude) / 2);
  final double lng = sin(rad(b.longitude - a.longitude) / 2);
  final double s =
      lat * lat + cos(rad(a.latitude)) * cos(rad(b.latitude)) * lng * lng;
  return 2 * radius * atan2(sqrt(s), sqrt(1 - s));
}
