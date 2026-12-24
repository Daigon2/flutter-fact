/// Pläne für Tests: kurz zu schreiben, in Metern statt in Grad.
library;

import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Der Treffpunkt aller Pläne hier.
const RoundPoint planStart = RoundPoint(48.137, 11.575);

/// Ein Grad Breite in Metern.
const double _perDegree = 6371000 * math.pi / 180;

/// Ein Punkt [east] und [north] Meter neben [planStart].
RoundPoint metersOff(num east, num north) => RoundPoint(
  planStart.latitude + north / _perDegree,
  planStart.longitude +
      east / (_perDegree * math.cos(planStart.latitude * math.pi / 180)),
);

/// [count] Punkte auf einem Kreis um den Treffpunkt.
List<RoundPoint> ring(double radius, int count) => <RoundPoint>[
  for (int i = 0; i < count; i++)
    metersOff(
      radius * math.sin(i * 2 * math.pi / count),
      radius * math.cos(i * 2 * math.pi / count),
    ),
];

/// [count] Punkte nach Norden, der erste [first] Meter weit weg.
List<RoundPoint> line(double first, double leg, int count) => <RoundPoint>[
  for (int i = 0; i < count; i++) metersOff(0, first + i * leg),
];

/// Eine eigene Frage mit getippter Antwort.
const OwnQuestion simpleQuestion = OwnQuestion(
  question: 'Was hält der Löwe?',
  solution: TextSolution(<String>['ein Schild']),
);

/// Eine Schätzfrage.
const OwnQuestion estimateQuestion = OwnQuestion(
  question: 'Wie schwer ist der Löwe?',
  solution: EstimateSolution(PlanNumber.whole(900)),
);

/// Eine Station an einem eigenen Ort.
PlanStation ownStation(
  RoundPoint point, {
  PlanQuestion? question = simpleQuestion,
  String name = 'Am Löwen',
  String text = '',
  String playerNote = '',
}) => PlanStation(
  place: OwnPlace(point, name: name),
  question: question,
  text: text,
  playerNote: playerNote,
);

/// Ein Plan über [points] mit einer eigenen Frage je Station.
RallyPlan planAlong(
  List<RoundPoint> points, {
  RoundPoint? finish,
  RallyAudience audience = RallyAudience.adults,
  int teams = PlanRules.defaultTeams,
  Duration? limit,
}) => planOf(
  <PlanStation>[for (final RoundPoint point in points) ownStation(point)],
  finish: finish,
  audience: audience,
  teams: teams,
  limit: limit,
);

/// Ein Plan aus [stations].
RallyPlan planOf(
  List<PlanStation> stations, {
  String title = 'Samstag mit Lea',
  RoundPoint? finish,
  RallyAudience audience = RallyAudience.adults,
  int teams = PlanRules.defaultTeams,
  Duration? limit,
  CityId city = const CityId('stadt'),
  SpeedBonus speed = SpeedBonus.low,
  bool opensOnSite = true,
}) => RallyPlan(
  cityId: city,
  languageCode: 'de',
  start: const OwnPlace(planStart, name: 'Marienplatz'),
  finish: finish == null ? null : OwnPlace(finish),
  title: title,
  audience: audience,
  stations: stations,
  settings: PlanSettings(
    teamCount: teams,
    limit: limit,
    speed: speed,
    opensOnSite: opensOnSite,
  ),
);
