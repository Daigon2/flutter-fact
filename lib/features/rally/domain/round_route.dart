/// Eine vorgeschlagene Route, bevor es die Runde gibt.
///
/// Gebaut wird sie in `lib/app/rally/round_route_planner.dart`, weil `rally`
/// weder Fakten noch Rätsel kennt.
library;

import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Baut eine Route, oder `null`, wenn es dort zu wenige Stationen gibt.
typedef RoundRoutePlanner = RoundRoute? Function(RouteWish wish);

/// Was die Gruppe will.
final class RouteWish {
  /// Erzeugt einen Wunsch.
  const RouteWish({
    required this.start,
    required this.duration,
    required this.teamCount,
    this.shown = const <String>{},
    this.refused = const <String>{},
  });

  /// Wo die Gruppe steht oder sich treffen will.
  final RoundPoint start;

  /// Wie viel Zeit sie hat.
  final RoundDuration duration;

  /// Ein oder zwei Teams. Das zweite läuft eine andere Reihenfolge.
  final int teamCount;

  /// Rätselfassungen, die schon gezeigt wurden: „Andere Route“ lässt sie weg.
  final Set<String> shown;

  /// Rätselfassungen, die der Server nicht nimmt.
  final Set<String> refused;
}

/// Eine Route für eine Runde.
final class RoundRoute {
  /// Erzeugt eine Route.
  const RoundRoute({
    required this.cityId,
    required this.start,
    required this.stations,
    required this.lengthMeters,
    required this.time,
    this.startName,
    this.walkMeters = 0,
    this.walkTime = Duration.zero,
  });

  /// In welcher Stadt sie liegt.
  final CityId cityId;

  /// Wo sie beginnt. Weicht vom Wunsch ab, wenn dort zu wenig war. Kann der
  /// genaue eigene Standort sein, also nie so versenden (E-471).
  final RoundPoint start;

  /// Wie die Gegend heißt, in die der Start gerückt ist.
  final String? startName;

  /// Luftlinie zum verlegten Start, sonst 0.
  final double walkMeters;

  /// So lange dauert der Weg dorthin.
  final Duration walkTime;

  /// Die Stationen in der Reihenfolge von Team 1.
  final List<RouteStation> stations;

  /// Geschätzter Fußweg vom Start über alle Stationen.
  final double lengthMeters;

  /// Geschätzte Zeit samt [walkTime]. Nie über der gewünschten Dauer, auch
  /// nicht für das zweite Team.
  final Duration time;

  /// Liegt der Start woanders als gewünscht?
  bool get isMoved => walkMeters > 0;

  /// Alle Rätselfassungen, in Reihenfolge.
  List<String> get puzzleVersionIds => <String>[
    for (final RouteStation station in stations) station.puzzleVersionId,
  ];
}

/// Eine Station einer [RoundRoute].
final class RouteStation {
  /// Erzeugt eine Station.
  const RouteStation({required this.puzzleVersionId, required this.point});

  /// Die Rätselfassung.
  final String puzzleVersionId;

  /// Wo sie liegt.
  final RoundPoint point;
}
