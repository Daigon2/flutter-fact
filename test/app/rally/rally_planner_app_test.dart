/// Der Planer in der ganzen App (P126, R14): vom Spielen-Tab bis zur
/// Verabredung.
library;

import 'package:fact_app/app/rally/rally_play_tab.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/presentation/pages/plan_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_plans_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import '../../features/rally/support/rally_game.dart';
import '../../support/accessibility.dart';
import 'rally_app.dart';

void main() {
  late RallyGame game;

  setUp(() {
    final InMemoryRallyWorld world = InMemoryRallyWorld();
    world.server.addPuzzles(
      trialPuzzlesOf(rallyFacts, languages: <String>['de', 'en']),
    );
    game = RallyGame(world);
  });

  void size(WidgetTester tester, [Size size = const Size(390, 844)]) {
    holdPlatformViews(tester);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('Von „Spielen“ zur Verabredung, ohne etwas zweimal zu fragen', (
    WidgetTester tester,
  ) async {
    size(tester);
    final RallyApp app = RallyApp(tester, await game.account('Anna'));
    await app.show();
    await app.go(const ChallengesRoute().location);
    await app.tap(find.byKey(RallyPlayTab.planKey));

    await app.tap(find.byKey(OccasionQuestion.keyOf(PlanOccasion.birthday)));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.textContaining('Ort ').first);
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    expect(app.text('rally.plan.done.title'), findsOneWidget);
    await app.tap(find.byKey(RallyPlannerPage.nextKey));

    expect(app.path, const RallyPlanRoute().location);
    expect(app.text('rally.meet.guests.title'), findsOneWidget);
    await app.tap(find.byKey(PlanRoundPage.nextKey));
    await app.tap(find.byKey(PlanRoundPage.nextKey));
    expect(app.path, startsWith('/rally/meet/'));
    final RoundSnapshot round = (await app.player.phone.appointments()).single;
    final RoundSettings settings = round.planned!.settings;
    expect(settings.title, 'Geburtstagsrallye');
    expect(settings.teamCount, 3);

    // Danach steht der Plan unter den eigenen.
    await app.go(const ChallengesRoute().location);
    await app.tap(find.byKey(RallyPlayTab.planKey));
    expect(app.path, const RallyPlansRoute().location);
    expect(find.text('Geburtstagsrallye'), findsOneWidget);
    await app.close();
  });

  testWidgets('App zwischendurch beendet: Der Entwurf steht in der Liste', (
    WidgetTester tester,
  ) async {
    size(tester);
    RallyApp app = RallyApp(tester, await game.account('Anna'));
    await app.show();
    await app.go(const RallyPlannerRoute(id: 'new').location);
    await app.tap(find.byKey(OccasionQuestion.keyOf(PlanOccasion.company)));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));

    app = await app.restart();
    await app.show();
    await app.go(const ChallengesRoute().location);
    await app.tap(find.byKey(RallyPlayTab.planKey));
    expect(app.path, const RallyPlansRoute().location);
    await app.tap(find.text('Teamrallye'));
    expect(app.text('rally.plan.place.title'), findsOneWidget);
    await app.close();
  });

  testWidgets('Eine Adresse aus der Suche des Rundgangs wird der Treffpunkt', (
    WidgetTester tester,
  ) async {
    size(tester);
    final RallyApp app = RallyApp(tester, await game.account('Anna'));
    await app.show();
    await app.go(const RallyPlannerRoute(id: 'new').location);
    await app.tap(find.byKey(OccasionQuestion.keyOf(PlanOccasion.justSo)));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.byKey(PlaceQuestion.elsewhereKey));
    expect(app.text('rally.plan.search.title'), findsOneWidget);
    await app.tapText('walk.start.onMap');
    expect(app.text('rally.plan.pin.title'), findsOneWidget);
    await app.tapText('rally.plan.pin.here');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(app.text('rally.meet.when.title'), findsOneWidget);
    await app.close();
  });

  testWidgets('Ein Gast plant, meldet sich an und macht genau dort weiter', (
    WidgetTester tester,
  ) async {
    size(tester);
    final RallyApp app = RallyApp(tester, await game.guest('Anna'));
    await app.show();
    await app.go(const RallyPlannerRoute(id: 'new').location);
    await app.tap(find.byKey(OccasionQuestion.keyOf(PlanOccasion.justSo)));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.textContaining('Ort ').first);
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    expect(app.text('rally.plan.state.accountTitle'), findsOneWidget);
    await app.tapText('rally.plan.signIn');
    expect(app.path, const LoginRoute().location);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(app.text('rally.plan.state.accountTitle'), findsOneWidget);
    await app.close();
  });

  testWidgets('Ohne den Schalter `rally` führen beide Wege zur Karte', (
    WidgetTester tester,
  ) async {
    size(tester);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      isOn: false,
    );
    await app.show();
    for (final String location in <String>[
      const RallyPlansRoute().location,
      const RallyPlannerRoute(id: 'new').location,
    ]) {
      await app.go(location);
      expect(app.path, const MapRoute().location);
    }
    await app.close();
  });

  testWidgets('Auf dem Tablet quer bleibt die Karte breit', (
    WidgetTester tester,
  ) async {
    size(tester, const Size(1194, 834));
    final RallyApp app = RallyApp(tester, await game.account('Anna'));
    await app.show();
    await app.go(const RallyPlannerRoute(id: 'new').location);
    expect(tester.getSize(find.byType(RallyPlannerPage)).width, 1194);
    await app.go(const RallyPlansRoute().location);
    expect(tester.getSize(find.byType(RallyPlansPage)).width, lessThan(900));
    await app.close();
  });
}
