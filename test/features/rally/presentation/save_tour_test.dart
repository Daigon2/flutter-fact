// „Tour speichern“ nach einer schnellen Runde (T143).
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/save_tour_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';
import '../support/round_page_harness.dart';
import '../support/unsteady_plans.dart';

final AppStrings de = AppStrings.of(AppLanguage.de);

void main() {
  setUpAll(loadAppFonts);

  late InMemoryRallyWorld world;
  late RallyGame game;
  late UnsteadyPlans net;

  setUp(() => game = RallyGame(world = InMemoryRallyWorld()));

  Future<PagePhone> open(WidgetTester tester, RallyPlayer player) async {
    net = UnsteadyPlans(await world.plans(player.person));
    return PagePhone.open(
      tester,
      player,
      phone: AppPhone(
        player,
        more: [rallyPlansProvider.overrideWithValue(net)],
      ),
    );
  }

  testWidgets('Der Weg wird ein eigener Plan, einmal', (
    WidgetTester tester,
  ) async {
    final RallyPlayer player = (await game.running(1)).first;
    await player.playAll();
    final PagePhone page = await open(tester, player);

    // Ohne Netz geht nichts verloren und nichts doppelt.
    net.losesNextAnswer = true;
    await page.tap(SaveTourCard.saveKey);
    expect(find.text(de.text('round.fail.offline')), findsOneWidget);
    await page.tap(SaveTourCard.saveKey);
    expect(find.text('Gespeichert'), findsOneWidget);

    final SavedPlan saved = (await net.list()).single;
    expect(saved.plan.title, startsWith('Runde vom '));
    expect(saved.plan.stations, hasLength(game.stations.length));
    expect(saved.plan.stations.every((PlanStation s) => !s.isOwn), isTrue);

    // Eine Station ansehen und zurück: Es bleibt gespeichert.
    await page.tapOn(find.text('Platz 2'));
    await page.tap(RoundPageKeys.next);
    expect(find.byKey(SaveTourCard.saveKey), findsNothing);
    await page.tap(SaveTourCard.openKey);
    expect(page.openedPlans, <PlanId>[saved.id]);
    await page.close();
  });

  testWidgets('T103: Kein Platz mehr sagt, was zu tun ist', (
    WidgetTester tester,
  ) async {
    final RallyPlayer player = (await game.running(1)).first;
    await player.playAll();
    final PagePhone page = await open(tester, player);
    for (int i = 0; i < PlanRules.maxPlans; i++) {
      await net.create(
        RallyPlan(
          cityId: world.city,
          languageCode: 'de',
          start: OwnPlace(world.start),
          title: 'Plan $i',
        ),
        '00000000-0000-4000-8000-${'$i'.padLeft(12, '0')}',
      );
    }
    await page.tap(SaveTourCard.saveKey);
    expect(find.textContaining('schon 50 Rallyes'), findsOneWidget);
    await page.close();
  });

  testWidgets('Ein Gast wird zum Konto geführt, nicht abgewiesen', (
    WidgetTester tester,
  ) async {
    final RallyPlayer host = await game.account('Anna');
    final RallyPlayer guest = await game.guest('Ben');
    await guest.join(await game.open(host));
    await host.start();
    await host.playAll();
    final PagePhone page = await open(tester, guest);
    expect(find.textContaining('Mit einem Konto'), findsWidgets);
    await page.tap(SaveTourCard.saveKey);
    expect(page.createdAccounts, 1);
    expect(net.sent, isEmpty);
    await page.close();
  });

  testWidgets('Nach einer geplanten Rallye gibt es das nicht', (
    WidgetTester tester,
  ) async {
    final PlannedGame planned = PlannedGame(world);
    final RallyPlayer tom = await planned.account('Tom');
    final List<RallyPlayer> teams = await planned.teamsOut(
      tom,
      await planned.plan(tom),
    );
    await tom.closeRally();
    final PagePhone page = await open(tester, teams.first);
    expect(find.byType(SaveTourCard), findsNothing);
    await page.close();
  });
}
