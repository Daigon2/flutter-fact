/// Der Weg zu den eigenen Rallyeplänen auf dem Server.
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Pläne lesen, speichern und löschen.
///
/// * Jede Methode wirft nur [RallyFailure], ohne Konto [AccountRequired].
/// * Ein fremder Plan ist [PlanNotFound], genau wie einer, den es nie gab.
/// * Eine Vorgangskennung (`newOperationId`) gehört zu einem Speichern. Kommt
///   keine Antwort, geht derselbe Inhalt mit derselben Kennung noch einmal
///   hinaus, und es entsteht keine zweite Kopie.
/// * Gespeichert wird auch, was `RallyPlanCheck` als Fehler meldet. Nur was
///   über eine Grenze geht, lehnt der Server ab (`PlanIssueKind.isOverLimit`).
abstract interface class RallyPlans {
  /// Alle eigenen Pläne, zuletzt gespeicherte zuerst.
  ///
  /// Sind es `PlanRules.maxPlans`, sagt die App das vor dem Bauen.
  Future<List<SavedPlan>> list();

  /// Ein Plan, wie er jetzt auf dem Server steht.
  Future<SavedPlan> read(PlanId id);

  /// Legt einen neuen Plan an, auch als Kopie. [PlanLimit], wenn es zu viele
  /// sind.
  Future<SavedPlan> create(RallyPlan plan, String operationId);

  /// Ersetzt den Inhalt von [id].
  ///
  /// [basedOn] ist die Fassung, von der die Änderung ausging. Steht dort
  /// inzwischen eine andere, kommt [PlanConflict], und nichts ist
  /// überschrieben. Das gilt auch für eine Wiederholung: War sie angekommen und
  /// hat danach ein anderes Gerät gespeichert, ist der eigene Inhalt nicht mehr
  /// der Stand (E-740).
  Future<SavedPlan> save(
    PlanId id,
    RallyPlan plan,
    String operationId, {
    required int basedOn,
  });

  /// Löscht [id]. Angelegte Runden bleiben, wie sie sind.
  Future<void> delete(PlanId id, String operationId);

  /// Macht aus der beendeten schnellen Runde [round] einen eigenen Plan: ihre
  /// Stationen in ihrer Reihenfolge, vom selben Startpunkt aus (T143).
  ///
  /// Darf jede Person mit Konto, die dabei war. Der Plan heißt [title], seine
  /// Sprache ist [languageCode]. Aus einer geplanten Runde geht das nicht, die
  /// Fragen gehören der Leitung. [PlanLimit] wie bei [create].
  Future<SavedPlan> createFromRound(
    RoundId round,
    String operationId, {
    required String title,
    required String languageCode,
  });
}

/// Die Voreinstellung ohne Server: Jeder Aufruf sagt [RallySwitchedOff].
const RallyPlans unavailableRallyPlans = _UnavailableRallyPlans();

class _UnavailableRallyPlans implements RallyPlans {
  const _UnavailableRallyPlans();

  @override
  Future<List<SavedPlan>> list() async => throw const RallySwitchedOff();

  @override
  Future<SavedPlan> read(PlanId id) async => throw const RallySwitchedOff();

  @override
  Future<SavedPlan> create(RallyPlan plan, String operationId) async =>
      throw const RallySwitchedOff();

  @override
  Future<SavedPlan> save(
    PlanId id,
    RallyPlan plan,
    String operationId, {
    required int basedOn,
  }) async => throw const RallySwitchedOff();

  @override
  Future<void> delete(PlanId id, String operationId) async =>
      throw const RallySwitchedOff();

  @override
  Future<SavedPlan> createFromRound(
    RoundId round,
    String operationId, {
    required String title,
    required String languageCode,
  }) async => throw const RallySwitchedOff();
}

/// Kennung eines Plans.
final class PlanId {
  /// Erzeugt die Kennung aus dem Wert des Servers.
  const PlanId(this.value);

  /// Die Kennung als Text.
  final String value;

  @override
  bool operator ==(Object other) => other is PlanId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PlanId($value)';
}

/// Ein Plan, wie der Server ihn kennt.
final class SavedPlan {
  /// Erzeugt einen Stand.
  const SavedPlan({
    required this.id,
    required this.version,
    required this.savedAt,
    required this.plan,
    required this.facts,
    this.cityOffset,
  });

  /// Die Kennung.
  final PlanId id;

  /// Zählt jedes Speichern.
  final int version;

  /// Wann zuletzt gespeichert wurde, nach der Uhr des Servers.
  final DateTime savedAt;

  /// Der Inhalt.
  final RallyPlan plan;

  /// Die Fakten der Stationen, wie sie heute sind. Ein archivierter steht als
  /// solcher darin, ein geändertes Rätsel in seiner neuen Fassung.
  final List<StationFact> facts;

  /// So weit ist die Uhr der Stadt gerade vor UTC. `null`, wenn der Server es
  /// nicht sagt, dann zählt beim Verabreden die Uhr des Handys (E-869).
  final Duration? cityOffset;

  /// Sucht in [facts], für `RallyPlanCheck`.
  StationFact? factOf(int factId) {
    for (final StationFact fact in facts) {
      if (fact.factId == factId) {
        return fact;
      }
    }
    return null;
  }
}
