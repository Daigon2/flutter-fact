// Entwürfe und ihr Weg zum Server (R14; T103, T106, T175, T176).
import 'dart:async';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/plans.dart';
import '../support/rally_world.dart';
import '../support/unsteady_plans.dart';

final class _Phone {
  _Phone(this.plans, {KeyValueStore? storage, this.account = 'anna'})
    : storage = storage ?? InMemoryKeyValueStore() {
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        rallyPlansProvider.overrideWithValue(plans),
        rallyAccountProvider.overrideWithValue(account),
        planDraftStoreProvider.overrideWith(
          (Ref ref, String? account) =>
              KeyValuePlanDraftStore(this.storage, account: account),
        ),
      ],
    )..listen(planDraftsProvider, (_, _) {});
    addTearDown(container.dispose);
  }

  final RallyPlans plans;
  final String? account;
  final KeyValueStore storage;
  late final ProviderContainer container;

  PlanDraftsNotifier get drafts => container.read(planDraftsProvider.notifier);
  List<DraftEntry> get entries => container.read(planDraftsProvider);
  DraftEntry get only => entries.single;

  /// Beginnt einen Entwurf und gibt seine Kennung.
  String begin([RallyPlan? plan]) {
    final String key = newOperationId();
    drafts.open(PlanDraft(key: key, plan: plan ?? _plan('Neu')));
    return key;
  }
}

RallyPlan _plan(String title) => planOf(
  <PlanStation>[ownStation(metersOff(0, 200))],
  title: title,
  city: testCity,
).copyWith(occasion: PlanOccasion.justSo);

void main() {
  late InMemoryRallyWorld world;
  late RallyPlans server;
  late UnsteadyPlans net;

  setUp(() async {
    world = InMemoryRallyWorld();
    server = await world.plans(Person.account('Anna'));
    net = UnsteadyPlans(server);
  });

  Future<List<String>> titles() async => <String>[
    for (final SavedPlan saved in await server.list()) saved.plan.title,
  ];

  testWidgets('T106: ändern, App sofort beendet, neu gestartet: Die Änderung '
      'ist da und geht hinaus', (WidgetTester tester) async {
    final SavedPlan saved = await server.create(_plan('Alt'), 'op');
    final _Phone phone = _Phone(net);
    phone.drafts
      ..open(PlanDraft.of(saved))
      ..change(saved.id.value, _plan('Anders'));
    await tester.pump(const Duration(milliseconds: 100));
    phone.container.dispose();
    expect(await titles(), <String>['Alt']);

    final _Phone again = _Phone(net, storage: phone.storage);
    await tester.pump();
    await tester.pump();
    expect(await titles(), <String>['Anders']);
    expect(again.only.draft.hasChanges, isFalse);
    // Alles beim Server, also liegt am Gerät nichts mehr.
    expect(
      KeyValuePlanDraftStore(phone.storage, account: 'anna').read(),
      isEmpty,
    );
  });

  testWidgets('Viele Änderungen kurz nacheinander gehen in einem hinaus, was '
      'unterwegs dazukommt, danach', (WidgetTester tester) async {
    final SavedPlan saved = await server.create(_plan('Alt'), 'op');
    final _Phone phone = _Phone(net);
    final String key = saved.id.value;
    phone.drafts.open(PlanDraft.of(saved));
    for (final String title in <String>['A', 'B', 'C']) {
      phone.drafts.change(key, _plan(title));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(net.sent, isEmpty);
    net.gate = Completer<void>();
    await tester.pump(planSaveDelay);
    expect(phone.only.state, DraftState.sending);
    phone.drafts.change(key, _plan('D'));
    net.gate!.complete();
    net.gate = null;
    await tester.pump();
    await tester.pump(planSaveDelay);
    expect(net.sent, <String>['save', 'save']);
    expect(await titles(), <String>['D']);
  });

  testWidgets('Die Antwort auf das Anlegen geht verloren, dann ändert sich '
      'noch etwas: ein Plan, nicht zwei', (WidgetTester tester) async {
    final _Phone phone = _Phone(net);
    final String key = phone.begin();
    net.losesNextAnswer = true;
    await phone.drafts.save(key);
    expect(phone.only.state, DraftState.waiting);
    phone.drafts.change(key, _plan('Neuer'));
    await tester.pump();
    // Auch über einen Neustart hinweg.
    phone.container.dispose();
    final _Phone again = _Phone(net, storage: phone.storage);
    await tester.pump();
    await tester.pump();
    expect(await titles(), <String>['Neuer']);
    expect(again.only.draft.isSaved, isTrue);
  });

  testWidgets('Ohne Netz wartet er und geht von selbst hinaus', (
    WidgetTester tester,
  ) async {
    final _Phone phone = _Phone(net);
    final String key = phone.begin();
    net.isOffline = true;
    await phone.drafts.save(key);
    expect(phone.only.failure, isA<RallyOffline>());
    net.isOffline = false;
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(await titles(), <String>['Neu']);
  });

  testWidgets('Ein neuer Entwurf geht nie von selbst zum Server', (
    WidgetTester tester,
  ) async {
    final _Phone phone = _Phone(net);
    final String key = phone.begin();
    phone.drafts.change(key, _plan('Fast fertig'));
    await tester.pump(const Duration(minutes: 1));
    expect(net.sent, isEmpty);
    phone.container.dispose();
    expect(
      _Phone(net, storage: phone.storage).only.draft.plan.title,
      'Fast fertig',
    );
  });

  group('auf dem anderen Gerät geändert', () {
    late SavedPlan saved;
    late _Phone phone;
    late String key;

    Future<void> collide(WidgetTester tester) async {
      saved = await server.create(_plan('Alt'), 'op');
      phone = _Phone(net);
      key = saved.id.value;
      phone.drafts.open(PlanDraft.of(saved));
      await server.save(saved.id, _plan('Vom Tablet'), 'op2', basedOn: 1);
      phone.drafts.change(key, _plan('Vom Handy'));
      await tester.pump(planSaveDelay);
      await tester.pump();
    }

    testWidgets('fragt die App, statt zu überschreiben', (
      WidgetTester tester,
    ) async {
      await collide(tester);
      expect(phone.only.state, DraftState.conflict);
      expect(phone.only.theirs!.plan.title, 'Vom Tablet');
      expect(await titles(), <String>['Vom Tablet']);
      // Weitertippen löst nichts aus.
      phone.drafts.change(key, _plan('Noch was'));
      await tester.pump(const Duration(seconds: 5));
      expect(await titles(), <String>['Vom Tablet']);
    });

    testWidgets('„Die von dort“', (WidgetTester tester) async {
      await collide(tester);
      phone.drafts.takeTheirs(key);
      expect(phone.only.draft.plan.title, 'Vom Tablet');
      expect(phone.only.isLocal, isFalse);
      phone.drafts.change(key, _plan('Weiter'));
      await tester.pump(planSaveDelay);
      await tester.pump();
      expect(await titles(), <String>['Weiter']);
    });

    testWidgets('„Diese als Kopie“ lässt beide stehen', (
      WidgetTester tester,
    ) async {
      await collide(tester);
      phone.drafts.keepAsNew(key, title: 'Kopie');
      await tester.pump();
      expect(await titles(), unorderedEquals(<String>['Vom Tablet', 'Kopie']));
    });

    testWidgets('T176: 50 Pläne, die Kopie passt nicht und bleibt am Handy', (
      WidgetTester tester,
    ) async {
      await collide(tester);
      for (int i = 1; i < PlanRules.maxPlans; i++) {
        await server.create(_plan('Plan $i'), 'fill$i');
      }
      final String copy = phone.drafts.keepAsNew(key, title: 'Kopie');
      await tester.pump();
      expect(phone.drafts.entryOf(copy)!.state, DraftState.full);
      expect(
        KeyValuePlanDraftStore(
          phone.storage,
          account: 'anna',
        ).read().single.plan.title,
        'Kopie',
      );
    });
  });

  testWidgets('T175: auf dem Tablet gelöscht, am Handy geändert, „Als neuen '
      'Plan speichern“', (WidgetTester tester) async {
    final SavedPlan saved = await server.create(_plan('Alt'), 'op');
    final _Phone phone = _Phone(net);
    phone.drafts.open(PlanDraft.of(saved));
    await server.delete(saved.id, 'weg');
    phone.drafts.change(saved.id.value, _plan('Vom Handy'));
    await tester.pump(planSaveDelay);
    await tester.pump();
    expect(phone.only.state, DraftState.gone);
    phone.drafts.keepAsNew(saved.id.value);
    await tester.pump();
    expect(await titles(), <String>['Vom Handy']);
  });

  testWidgets('Als Gast geplant: Nach dem Anmelden ist der Entwurf da', (
    WidgetTester tester,
  ) async {
    final RallyPlans asGuest = await world.plans(Person.guest('Anna'));
    final _Phone guest = _Phone(asGuest, account: null);
    final String key = guest.begin();
    await guest.drafts.save(key);
    expect(guest.only.state, DraftState.needsAccount);
    guest.container.dispose();

    final _Phone anna = _Phone(net, storage: guest.storage);
    await anna.drafts.save(key);
    expect(await titles(), <String>['Neu']);
    expect(KeyValuePlanDraftStore(guest.storage).read(), isEmpty);
  });

  testWidgets('Löschen nimmt auch weg, was hier noch wartete', (
    WidgetTester tester,
  ) async {
    final SavedPlan saved = await server.create(_plan('Alt'), 'op');
    final _Phone phone = _Phone(net);
    phone.drafts
      ..open(PlanDraft.of(saved))
      ..change(saved.id.value, _plan('Anders'));
    await phone.drafts.delete(saved.id);
    await tester.pump(const Duration(seconds: 5));
    expect(phone.entries, isEmpty);
    expect(await titles(), isEmpty);

    net.isOffline = true;
    await expectLater(
      phone.drafts.delete(const PlanId('x')),
      throwsA(isA<RallyOffline>()),
    );
  });
}
