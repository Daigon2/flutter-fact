import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/recording_diagnostic_sink.dart';
import '../support/plans.dart';

/// Ein Plan, in dem jedes Feld gesetzt ist.
final RallyPlan _full = RallyPlan(
  cityId: planOf(const <PlanStation>[]).cityId,
  languageCode: 'en',
  start: const OwnPlace(planStart, name: 'Übergang am Tor'),
  finish: OwnPlace(metersOff(300, 0), name: 'Ziel'),
  title: 'Lenas 30. „Geburtstag“',
  occasion: PlanOccasion.birthday,
  audience: RallyAudience.school,
  duration: PlanDuration.twoHours,
  stations: <PlanStation>[
    const PlanStation(place: FactPlace(7), question: FactQuestion('p7')),
    ownStation(metersOff(0, 100), text: 'Schaut hoch.', playerNote: 'Weiter.'),
    ownStation(metersOff(0, 200), question: estimateQuestion),
    ownStation(metersOff(0, 300), question: null),
    ownStation(
      metersOff(0, 400),
      question: const OwnQuestion(
        question: 'Welche Farbe?',
        hint: 'Oben.',
        explanation: 'Rot.',
        solution: ChoiceSolution(<String>['rot', 'blau'], correct: 1),
      ),
    ),
    ownStation(
      metersOff(0, 500),
      question: const OwnQuestion(
        question: 'Wie viele?',
        solution: NumberSolution(
          PlanNumber.whole(128),
          tolerance: PlanNumber.thousandths(2500),
        ),
      ),
    ),
  ],
  settings: PlanSettings(
    teamCount: 5,
    limit: const Duration(minutes: 90),
    speed: SpeedBonus.high,
    opensOnSite: false,
    people: 20,
    appointment: RoundAppointment(DateTime(2027, 5, 15), minuteOfDay: 840),
    naming: RoundNaming.people,
  ),
);

void main() {
  test('Ein Entwurf kommt nach einem Neustart genau so zurück', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await KeyValuePlanDraftStore(device, account: 'anna').write(<PlanDraft>[
      PlanDraft(
        key: 'k1',
        plan: _full,
        base: (
          id: const PlanId('plan'),
          version: 4,
          plan: planAlong(ring(9, 3)),
        ),
        pending: (operationId: 'op', plan: planAlong(ring(8, 3))),
      ),
      PlanDraft(
        key: 'k2',
        plan: planOf(const <PlanStation>[]),
        hasStart: false,
      ),
    ]);

    final List<PlanDraft> read = KeyValuePlanDraftStore(
      device,
      account: 'anna',
    ).read();
    expect(read.map((PlanDraft d) => d.key), <String>['k1', 'k2']);
    expect(read.first.plan, _full);
    expect(read.first.base, (
      id: const PlanId('plan'),
      version: 4,
      plan: planAlong(ring(9, 3)),
    ));
    expect(read.first.pending, (
      operationId: 'op',
      plan: planAlong(ring(8, 3)),
    ));
    expect(read.last.hasStart, isFalse);
    expect(read.last.isSaved, isFalse);
  });

  test('Jedes Konto hat seine eigenen, und leer räumt auf', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final KeyValuePlanDraftStore anna = KeyValuePlanDraftStore(
      device,
      account: 'anna',
    );
    await anna.write(<PlanDraft>[PlanDraft(key: 'k', plan: _full)]);
    expect(KeyValuePlanDraftStore(device).read(), isEmpty);
    await anna.write(const <PlanDraft>[]);
    expect(
      device.readString(KeyValuePlanDraftStore.storageKeyFor('anna')),
      isNull,
    );
  });

  test('Unlesbares fällt weg und wird gemeldet, der Rest bleibt', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
    final KeyValuePlanDraftStore store = KeyValuePlanDraftStore(
      device,
      sink: sink,
    );
    await store.write(<PlanDraft>[PlanDraft(key: 'k', plan: _full)]);
    final String good = device.readString(KeyValuePlanDraftStore.storageKey)!;
    await device.writeString(
      KeyValuePlanDraftStore.storageKey,
      '[{"key":"alt"},${good.substring(1)}',
    );
    expect(store.read().map((PlanDraft d) => d.key), <String>['k']);
    await device.writeString(KeyValuePlanDraftStore.storageKey, 'kaputt');
    expect(store.read(), isEmpty);
    expect(sink.events, hasLength(2));
  });
}
