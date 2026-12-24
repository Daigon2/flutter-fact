/// Was der Server auf Aktionen, Anfragen und beim Zuhören sagt.
library;

import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Was aus einer Aktion wurde.
sealed class RoundOutcome {
  const RoundOutcome();
}

/// Sie zählt.
final class Applied extends RoundOutcome {
  /// Erzeugt den Ausgang.
  const Applied();

  @override
  String toString() => 'Applied';
}

/// Es war schon geschehen, die Aktion hat nichts geändert. Kein Fehler.
final class Superseded extends RoundOutcome {
  /// Mit der Person [by], die schneller war.
  const Superseded([this.by]);

  /// Wer schneller war, wenn es jemand Bestimmtes war. Kann die Person selbst
  /// sein, etwa von ihrem zweiten Handy.
  ///
  /// Die Kennung und nicht der Name: Der Server merkt sich den Ausgang länger
  /// als die Namen (D51). Den Namen kennt `RoundSnapshot.memberOf`.
  final MemberId? by;

  @override
  String toString() => 'Superseded($by)';
}

/// Die Runde war schon vorbei.
final class TooLate extends RoundOutcome {
  /// Erzeugt den Ausgang.
  const TooLate();

  @override
  String toString() => 'TooLate';
}

/// Die Leitung hat die Station geschlossen. Sie zählt für niemanden, also auch
/// diese Aktion nicht.
final class StationClosed extends RoundOutcome {
  /// Erzeugt den Ausgang.
  const StationClosed();

  @override
  String toString() => 'StationClosed';
}

/// Die Antwort auf eine Aktion.
final class RoundReply {
  /// Erzeugt eine Antwort.
  const RoundReply(this.outcome, this.snapshot);

  /// Was daraus wurde. Eine Wiederholung nennt denselben Ausgang.
  final RoundOutcome outcome;

  /// Der heutige Stand, auch bei einer Wiederholung. Leer, wenn die Runde für
  /// diese Person vorbei ist: gegangen oder geschlossen. Genau dann liefert
  /// auch `current()` sie nicht mehr.
  final RoundSnapshot? snapshot;
}

/// Steht die Leitung zum Server?
enum RoundConnection {
  /// Der Stand ist frisch.
  connected,

  /// Keine Verbindung, der Stand kann alt sein.
  offline,
}

/// Was `RallyRounds.watch` meldet.
final class RoundUpdate {
  /// Erzeugt eine Meldung.
  const RoundUpdate(this.connection, this.snapshot);

  /// Die Verbindung.
  final RoundConnection connection;

  /// Der letzte bekannte Stand, leer nur vor dem ersten geglückten Lesen.
  final RoundSnapshot? snapshot;
}

/// Womit jemand eine Runde anlegt.
final class RoundRequest {
  /// Erzeugt eine Anfrage.
  const RoundRequest({
    required this.cityId,
    required this.puzzleVersionIds,
    required this.startPoint,
    required this.duration,
    required this.teamCount,
    required this.name,
  });

  /// Die Stadt.
  final CityId cityId;

  /// Die Rätselfassungen der Stationen in der Reihenfolge des Weges.
  final List<String> puzzleVersionIds;

  /// Wo es losgeht.
  final RoundPoint startPoint;

  /// Die Dauer.
  final RoundDuration duration;

  /// Ein Team oder zwei.
  final int teamCount;

  /// Der eigene Name in dieser Runde.
  final String name;
}

/// Womit jemand aus einem Plan eine Verabredung macht.
final class PlannedRoundRequest {
  /// Erzeugt eine Anfrage.
  const PlannedRoundRequest({
    required this.plan,
    required this.planVersion,
    required this.settings,
    required this.name,
    this.guests = const <String>[],
  });

  /// Der Plan. Die Runde bekommt eine Kopie, spätere Änderungen und auch das
  /// Löschen berühren sie nicht.
  final PlanId plan;

  /// Die Fassung, die die Person vor sich sieht.
  final int planVersion;

  /// Die Einstellungen.
  final RoundSettings settings;

  /// Die Gästeliste, freiwillig.
  final List<String> guests;

  /// Der Name der Spielleitung. Ihn sehen alle, sonst wüsste niemand, auf wen
  /// er wartet.
  final String name;
}

/// Was man vor dem Beitritt sieht. Nie Namen.
final class RoundPreview {
  /// Erzeugt eine Vorschau.
  const RoundPreview({
    required this.cityId,
    required this.startPoint,
    required this.limit,
    required this.teamCount,
    required this.stationCount,
    required this.memberCount,
    required this.isRunning,
    this.planned,
  });

  /// Die Stadt.
  final CityId cityId;

  /// Wo es losgeht.
  final RoundPoint startPoint;

  /// Die Spieldauer, `null` ohne Zeitlimit.
  final Duration? limit;

  /// Ein Team oder zwei.
  final int teamCount;

  /// Wie viele Stationen.
  final int stationCount;

  /// Wie viele Personen gerade dabei sind.
  final int memberCount;

  /// Läuft sie schon? Dann steht der Satz zum späten Einstieg da.
  final bool isRunning;

  /// Was eine geplante Runde dazu verrät, `null` beim Schnellstart.
  final PlannedPreview? planned;

  /// Wie viele hineinpassen.
  int get maxPeople =>
      planned == null ? RoundRules.maxPeople : PlanRules.maxPeople;

  /// Ist kein Platz mehr frei?
  bool get isFull => memberCount >= maxPeople;
}
