import 'dart:async';

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Der Weg zu den Plänen über ein Netz, das ausfallen kann.
final class UnsteadyPlans implements RallyPlans {
  /// Geht über [plans].
  UnsteadyPlans(this.plans);

  /// Der Server dahinter.
  RallyPlans plans;

  /// Kommt gar nichts durch?
  bool isOffline = false;

  /// Geht nur die nächste Antwort verloren? Angekommen ist der Auftrag dann.
  bool losesNextAnswer = false;

  /// Hält Antworten auf, solange gesetzt.
  Completer<void>? gate;

  /// Was hinausging: anlegen, speichern, löschen.
  final List<String> sent = <String>[];

  Future<T> _over<T>(String name, Future<T> Function() call) async {
    if (isOffline) {
      throw const RallyOffline();
    }
    if (name.isNotEmpty) {
      sent.add(name);
    }
    final T answer = await call();
    await gate?.future;
    if (losesNextAnswer) {
      losesNextAnswer = false;
      throw const RallyOffline();
    }
    return answer;
  }

  @override
  Future<List<SavedPlan>> list() => _over('', plans.list);

  @override
  Future<SavedPlan> read(PlanId id) => _over('', () => plans.read(id));

  @override
  Future<SavedPlan> create(RallyPlan plan, String operationId) =>
      _over('create', () => plans.create(plan, operationId));

  @override
  Future<SavedPlan> save(
    PlanId id,
    RallyPlan plan,
    String operationId, {
    required int basedOn,
  }) =>
      _over('save', () => plans.save(id, plan, operationId, basedOn: basedOn));

  @override
  Future<void> delete(PlanId id, String operationId) =>
      _over('delete', () => plans.delete(id, operationId));

  @override
  Future<SavedPlan> createFromRound(
    RoundId round,
    String operationId, {
    required String title,
    required String languageCode,
  }) => _over(
    'createFromRound',
    () => plans.createFromRound(
      round,
      operationId,
      title: title,
      languageCode: languageCode,
    ),
  );
}
