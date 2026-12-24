import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';

/// Ein Plan, wie er auf diesem Handy gerade ist.
///
/// Er entsteht mit der ersten Antwort im Planer und bleibt, bis der Server
/// alles hat (`nv1-rallye-faelle.md` 2.6).
final class PlanDraft {
  /// Erzeugt ihn.
  const PlanDraft({
    required this.key,
    required this.plan,
    this.hasStart = true,
    this.base,
    this.pending,
    this.facts = const <StationFact>[],
  });

  /// Was der Server gerade geschickt hat, noch ohne Änderung.
  PlanDraft.of(SavedPlan saved)
    : key = saved.id.value,
      plan = saved.plan,
      hasStart = true,
      base = (id: saved.id, version: saved.version, plan: saved.plan),
      pending = null,
      facts = saved.facts;

  /// Eine Kennung nur auf diesem Handy, bei gespeicherten die des Plans.
  final String key;

  /// Der Inhalt.
  final RallyPlan plan;

  /// Hat schon jemand den Treffpunkt gewählt? Vorher steht dort die Mitte der
  /// Stadt.
  final bool hasStart;

  /// Was der Server zuletzt hatte, `null`, solange es den Plan dort nicht gibt.
  final ({PlanId id, int version, RallyPlan plan})? base;

  /// Was hinausging, ohne dass eine Antwort kam. Es geht mit derselben Kennung
  /// noch einmal hinaus, bevor Neueres folgt. Sonst läge der Plan am Ende
  /// zweimal auf dem Server.
  final ({String operationId, RallyPlan plan})? pending;

  /// Die Fakten der Stationen, wie der Server sie zuletzt kannte. Daran hängt
  /// der Ersatz für einen verschwundenen. Am Gerät liegen sie nicht.
  final List<StationFact> facts;

  /// Kennt der Server diesen Plan?
  bool get isSaved => base != null;

  /// Gibt es etwas zu senden?
  bool get hasChanges => base?.plan != plan;

  /// Ist alles beantwortet?
  bool get isComplete =>
      isSaved ||
      (plan.occasion != null && hasStart && plan.stations.isNotEmpty);

  /// Derselbe mit anderem Inhalt.
  PlanDraft withPlan(RallyPlan plan, {bool? hasStart}) => PlanDraft(
    key: key,
    plan: plan,
    hasStart: hasStart ?? this.hasStart,
    base: base,
    pending: pending,
    facts: facts,
  );

  /// Derselbe, und [plan] ist unter [operationId] unterwegs. Ohne: Es steht
  /// keine Antwort mehr aus.
  PlanDraft withPending(({String operationId, RallyPlan plan})? pending) =>
      PlanDraft(
        key: key,
        plan: plan,
        hasStart: hasStart,
        base: base,
        pending: pending,
        facts: facts,
      );

  /// Derselbe, der Server hat jetzt [saved].
  PlanDraft withSaved(SavedPlan saved) => PlanDraft(
    key: key,
    plan: plan,
    base: (id: saved.id, version: saved.version, plan: saved.plan),
    facts: saved.facts,
  );
}
