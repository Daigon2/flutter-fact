import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_plans_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/planner_phone.dart';
import '../support/plans.dart';
import '../support/rally_page.dart';

RallyPlan _plan(String title) => planOf(<PlanStation>[
  ownStation(metersOff(0, 100)),
  ownStation(metersOff(0, 200)),
  ownStation(metersOff(0, 300)),
], title: title).copyWith(occasion: PlanOccasion.justSo);

void main() {
  late PlannerPhone phone;
  final List<String> opened = <String>[];
  int news = 0;

  setUp(() async {
    phone = await PlannerPhone.of(town(20));
    opened.clear();
    news = 0;
  });

  Future<ProviderContainer> show(
    WidgetTester tester, {
    PhoneLook look = const PhoneLook(),
  }) => showRallyWidget(
    tester,
    RallyPlansPage(onClose: () {}, onNew: () => news++, onOpen: opened.add),
    look: look,
    overrides: phone.overrides,
  );

  testWidgets('Entwürfe zuerst, dann was auf dem Konto liegt', (
    WidgetTester tester,
  ) async {
    final SavedPlan old = await phone.server.create(_plan('Alt'), 'a');
    final SavedPlan other = await phone.server.create(_plan('Sommer'), 'b');
    final ProviderContainer app = await show(tester);
    phone.net.isOffline = true;
    app.read(planDraftsProvider.notifier)
      ..open(PlanDraft(key: 'neu', plan: _plan('Neu'), hasStart: false))
      ..open(PlanDraft.of(old))
      ..change(old.id.value, _plan('Alt, aber anders'));
    await tester.pumpAndSettle();

    expect(find.text('Noch nicht gespeichert'), findsOneWidget);
    expect(find.text('Da fehlen noch Antworten'), findsOneWidget);
    expect(find.text('Alt, aber anders'), findsOneWidget);
    expect(find.text('Alt'), findsNothing);
    expect(find.text('Änderungen noch nicht gespeichert'), findsOneWidget);
    expect(find.text('3 Stationen, Treffpunkt Marienplatz'), findsOneWidget);

    for (final String key in <String>['neu', old.id.value, other.id.value]) {
      await tapRound(tester, find.byKey(RallyPlansPage.rowKey(key)));
    }
    expect(opened, <String>['neu', old.id.value, other.id.value]);
    await tapRound(tester, find.byKey(RallyPlansPage.newKey));
    expect(news, 1);
    await tester.pump(planSaveDelay);
    await expectReadable(tester);
    app.dispose();
  });

  testWidgets('Ohne Netz steht da, was auf dem Handy liegt', (
    WidgetTester tester,
  ) async {
    final SavedPlan old = await phone.server.create(_plan('Alt'), 'a');
    phone.net.isOffline = true;
    final ProviderContainer app = await show(tester);
    app.read(planDraftsProvider.notifier)
      ..open(PlanDraft.of(old))
      ..change(old.id.value, _plan('Alt, aber anders'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Du bist offline'), findsOneWidget);
    expect(find.text('Alt, aber anders'), findsOneWidget);

    phone.net.isOffline = false;
    await tapRound(tester, find.text('Noch mal versuchen'));
    expect(find.textContaining('Du bist offline'), findsNothing);
    await tester.pump(planSaveDelay);
    await tester.pumpAndSettle();
  });

  testWidgets('Bei 50 sagt sie es, bevor jemand anfängt', (
    WidgetTester tester,
  ) async {
    for (int i = 0; i < PlanRules.maxPlans; i++) {
      await phone.server.create(_plan('Plan $i'), 'op$i');
    }
    await show(tester);
    expect(find.textContaining('mehr passen nicht'), findsOneWidget);
    await tapRound(tester, find.byKey(RallyPlansPage.newKey));
    expect(news, 0);
  });

  testWidgets('T84: klein, groß geschrieben, dunkel und Englisch', (
    WidgetTester tester,
  ) async {
    await phone.server.create(_plan('Junggesellenabschied von Tim'), 'a');
    await show(tester, look: PhoneLook.worst);
    await expectReadable(tester);
  });
}
