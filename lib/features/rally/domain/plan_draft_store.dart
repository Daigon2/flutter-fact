import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';

/// Wo Entwürfe und ungesendete Änderungen eines Kontos liegen.
abstract interface class PlanDraftStore {
  /// Alle, der zuletzt geänderte zuerst.
  List<PlanDraft> read();

  /// Ersetzt sie. Aufrufe wirken in ihrer Reihenfolge, auch ohne `await`.
  Future<void> write(List<PlanDraft> drafts);
}

/// Flüchtig, als Voreinstellung ohne Gerätespeicher.
final class InMemoryPlanDraftStore implements PlanDraftStore {
  List<PlanDraft> _drafts = const <PlanDraft>[];

  @override
  List<PlanDraft> read() => _drafts;

  @override
  Future<void> write(List<PlanDraft> drafts) async => _drafts = drafts;
}
