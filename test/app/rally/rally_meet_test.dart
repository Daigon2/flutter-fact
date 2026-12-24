import 'package:fact_app/app/rally/rally_play_tab.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/rally/rally_trial_strip.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/plan_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_guest.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import '../../features/rally/support/planned_game.dart';
import '../../features/rally/support/rally_game.dart';
import '../../support/symbols.dart';
import 'rally_app.dart';

/// Die Verabredung in der ganzen App (R16), mit und ohne Probebetrieb.
void main() {
  late InMemoryRallyWorld world;
  late PlannedGame game;
  setUp(() {
    world = InMemoryRallyWorld();
    game = PlannedGame(world);
  });

  void size(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('Probebetrieb: verabreden, drei Gespielte bringen Handys mit, '
      'das eigene spielt auch, los', (tester) async {
    size(tester);
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      trial: trial,
      // Runden und Pläne gehören derselben Person, wie in der App.
      rounds: (_) => trial.phoneOf('Anna', languageCode: 'de'),
    );
    await app.show();
    await app.go(const ChallengesRoute().location);
    // Die Karten im Spielen-Tab sehen alle gleich aus.
    for (final (Key key, AppSymbol symbol) in <(Key, AppSymbol)>[
      (RallyPlayTab.soloKey, AppSymbols.compass),
      (RallyPlayTab.friendsKey, AppSymbols.team),
      (RallyPlayTab.planKey, BookSymbols.calendar),
      (RallyPlayTab.joinKey, OutingSymbols.key),
    ]) {
      expect(
        find.descendant(of: find.byKey(key), matching: findSymbol(symbol)),
        findsOneWidget,
        reason: symbol.name,
      );
    }
    await app.tap(find.byKey(RallyPlayTab.planKey));
    // Neben den eigenen steht der fertige Beispielplan des Probebetriebs.
    expect(app.path, const RallyPlansRoute().location);
    await app.tap(find.text('Lauras Geburtstag'));
    await app.tap(find.byKey(RallyPlannerPage.nextKey));
    // Er weiß noch nichts von Leuten und Termin, also fragt die Seite alles.
    expect(app.path, const RallyPlanRoute().location);

    await app.tap(find.byKey(PhonesQuestion.keyOf(RoundNaming.teams)));
    for (int i = 0; i < 3; i++) {
      await app.tap(find.byKey(PlanRoundPage.nextKey));
    }
    await app.tap(find.byKey(PlanRoundPage.nextKey));
    expect(app.path, startsWith('/rally/meet/'));

    // Die Karte unter „Spielen“ führt wieder her.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(app.path, const ChallengesRoute().location);
    await app.tapText('rally.meet.home.open');
    await app.tap(find.byKey(MeetHost.goKey));

    await app.tap(find.byKey(MeetHost.rowKey(MeetEdit.mine)));
    await app.tap(find.byKey(MeetHostSheet.teamKey(1)));
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    for (int i = 0; i < 3; i++) {
      await app.tap(find.byKey(RallyTrialStrip.addKey));
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    expect(app.text('rally.meet.connect.all'), findsOneWidget);
    await app.tap(find.byKey(MeetHost.nextKey));
    expect(app.path, const RallyRoundRoute().location);
    expect(app.round!.teams, hasLength(4));
    expect(app.round!.me.team, 1);

    // Unterwegs leiten: Ein Team verstummt, und nach einer Weile fällt es auf.
    await app.tap(find.byKey(RoundPageKeys.lead));
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    await app.tap(find.byKey(RallyTrialStrip.quietKey));
    await app.tap(find.byKey(RallyTrialStrip.laterKey));
    expect(find.text('Seit 20 Minuten nichts gehört'), findsOneWidget);
    await app.tap(find.byKey(RallyTrialStrip.quietKey));
    expect(find.textContaining('nichts gehört'), findsNothing);
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));

    // Die Gespielten lesen, was man schreibt.
    await app.tap(find.byKey(LeadRunView.messageKey));
    await app.tap(find.byKey(LeadRunSheet.phraseKey(LeadPhrase.toFinish)));
    for (int i = 0; i < 3; i++) {
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    expect(app.round!.planned!.lead!.message!.readBy, containsAll(<int>[2, 3]));
    trial.dispose();
    await app.close();
  });

  testWidgets('Probebetrieb: sich einladen lassen und das Team wählen', (
    tester,
  ) async {
    size(tester);
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      trial: trial,
      // Runden und Pläne gehören derselben Person, wie in der App.
      rounds: (_) => trial.phoneOf('Anna', languageCode: 'de'),
    );
    await app.show();
    await app.go(const RallyJoinRoute().location);
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    await app.tap(find.byKey(RallyTrialStrip.meetingKey));
    final String said = tester
        .widget<Text>(find.textContaining('Dein Code: '))
        .data!;
    await tester.enterText(
      find.byKey(JoinRoundPage.codeKey),
      said.split(' ').last,
    );
    await tester.pumpAndSettle();
    await app.tap(find.byKey(JoinRoundPage.joinKey));
    expect(app.path, startsWith('/rally/meet/'));
    await app.tap(find.byKey(MeetGuest.teamKey(2)));
    await tester.pump(trial.pace);
    await tester.pumpAndSettle();
    expect(app.path, const RallyRoundRoute().location);
    expect(app.round!.me.team, 2);

    // Mia leitet und macht vor, was unterwegs ankommen kann.
    for (int i = 0; i < 16; i++) {
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    final List<RoundNews> news = app.round!.planned!.news;
    expect(news.whereType<LeadMessage>(), hasLength(1));
    expect(news.whereType<TimeExtended>(), hasLength(1));
    expect(news.whereType<PointsAdjusted>(), hasLength(1));
    expect(news.whereType<StationWasClosed>(), hasLength(1));
    expect(find.byType(RoundNewsCard), findsOneWidget);

    // Ungelesen sagt es auch die Karte im Spielen-Tab, gelesen nicht mehr.
    await app.go(const ChallengesRoute().location);
    expect(find.text('Neues von der Spielleitung'), findsWidgets);
    await app.go(const RallyRoundRoute().location);
    await app.tap(find.byKey(RoundNewsCard.readKey));
    await app.go(const ChallengesRoute().location);
    expect(find.text('Neues von der Spielleitung'), findsNothing);

    // Das eigene Team macht seine Stationen, dann löst Mia auf.
    final RallyRounds phone = trial.phoneOf('Anna', languageCode: 'de');
    final RoundSnapshot mine = app.round!;
    for (final RoundStation station in mine.stations) {
      if (!station.state.isSettled) {
        await phone.act(mine.id, SkipStation(station.no), newOperationId());
      }
    }
    await app.go(const RallyRoundRoute().location);
    expect(app.round!.state, RoundState.revealing);
    // Mia ist weg. Nach einer halben Stunde darf man selbst blättern.
    await tester.pump(trial.pace);
    await tester.pumpAndSettle();
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    await app.tap(find.byKey(RallyTrialStrip.quietKey));
    expect(find.byKey(RevealPage.nextKey), findsNothing);
    await app.tap(find.byKey(RallyTrialStrip.laterKey));
    await app.tap(find.byKey(RallyTrialStrip.laterKey));
    await app.tap(find.byKey(RevealPage.nextKey));
    await app.tap(find.byKey(RallyTrialStrip.quietKey));
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    // Unter „Spielen“ und auf der Karte sieht man es auch.
    await app.go(const ChallengesRoute().location);
    expect(app.text('rally.reveal.own.title'), findsWidgets);
    await app.go(const RallyRoundRoute().location);
    for (int i = 0; i < 8; i++) {
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    expect(app.round!.state, RoundState.finished);
    expect(app.text('rally.result.answers'), findsOneWidget);
    trial.dispose();
    await app.close();
  });

  testWidgets('Probebetrieb: leiten, ohne selbst zu spielen, bis zum '
      'Siegerteam', (tester) async {
    size(tester);
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      trial: trial,
      rounds: (_) => trial.phoneOf('Anna', languageCode: 'de'),
    );
    await app.show();
    await app.go(const RallyPlanRoute().location);
    await app.tap(find.byKey(PhonesQuestion.keyOf(RoundNaming.teams)));
    for (int i = 0; i < 4; i++) {
      await app.tap(find.byKey(PlanRoundPage.nextKey));
    }
    await app.tap(find.byKey(MeetHost.goKey));
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    for (int i = 0; i < 3; i++) {
      await app.tap(find.byKey(RallyTrialStrip.addKey));
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    await app.tap(find.byKey(RallyTrialStrip.toggleKey));
    await app.tap(find.byKey(MeetHost.nextKey));
    // Das vierte Team hat kein Handy.
    await app.tap(find.byKey(confirmRoundKey));

    for (int i = 0; i < 12; i++) {
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
    }
    // Auf das Team ohne Handy wartet niemand.
    expect(app.text('rally.reveal.soon'), findsOneWidget);
    // Zwischendurch weg: „Spielen“ sagt, dass aufgelöst wird.
    await app.go(const ChallengesRoute().location);
    expect(app.text('rally.reveal.own.title'), findsOneWidget);
    await app.tapText('rally.meet.home.open');
    await app.tap(find.byKey(RevealPage.nextKey));
    expect(app.text('rally.trial.estimate'), findsOneWidget);
    expect(find.text('6500'), findsWidgets);
    await app.tap(find.byKey(RevealPage.nextKey));
    expect(find.text('8430'), findsOneWidget);
    for (int i = 0; i < 3; i++) {
      await app.tap(find.byKey(RevealPage.nextKey));
    }
    expect(app.text('rally.reveal.winner'), findsOneWidget);
    await app.tap(find.byKey(RevealPage.nextKey));
    expect(app.path, const RallyRoundRoute().location);
    expect(app.round!.state, RoundState.finished);
    expect(app.text('rally.result.answers'), findsOneWidget);
    trial.dispose();
    await app.close();
  });

  testWidgets('die Leitung ohne eigenes Handy sieht nach dem Ende das '
      'Ergebnis', (tester) async {
    size(tester);
    final RallyPlayer tom = await game.account('Tom');
    final RoundSnapshot round = await game.openPlanned(
      tom,
      settings: const RoundSettings(title: 'Fest', teamCount: 2),
    );
    final RallyPlayer eva = await game.joined('Eva', round);
    final RallyPlayer ben = await game.joined('Ben', round);
    await eva.act(const ChooseTeam(1));
    await ben.act(const ChooseTeam(2));
    await tom.act(const StartRound());
    final RallyApp app = RallyApp(tester, tom);
    await app.show();
    await app.go(RallyMeetRoute(id: round.id.value).location);
    expect(app.text('rally.meet.run.title'), findsOneWidget);
    await app.tap(find.byKey(LeadRunView.moreKey));
    await app.tap(find.byKey(LeadRunSheet.endKey));
    await app.tap(find.byKey(confirmRoundKey));
    expect(app.text('rally.reveal.soon'), findsOneWidget);
    await app.tap(find.byKey(RevealPage.skipKey));
    await app.tap(find.byKey(confirmRoundKey));
    expect(app.path, const RallyRoundRoute().location);
    expect(app.round!.state, RoundState.finished);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Löwen'), findsWidgets);
    await app.close();
  });

  testWidgets('ein getrenntes Teamhandy findet zurück zur Wahl', (
    tester,
  ) async {
    size(tester);
    final RallyPlayer tom = await game.account('Tom');
    final RoundSnapshot round = await game.openPlanned(
      tom,
      settings: const RoundSettings(title: 'Fest', teamCount: 2),
    );
    final RallyPlayer eva = await game.joined('Eva', round);
    final RallyPlayer ben = await game.joined('Ben', round);
    await eva.act(const ChooseTeam(1));
    await ben.act(const ChooseTeam(2));
    await tom.act(const StartRound());
    final RallyApp app = RallyApp(tester, eva);
    await app.show();
    await app.go(const RallyRoundRoute().location);
    final RoundMember phone = (await tom.appointment()).phoneOf(1)!;
    await tom.act(MoveMember(phone.id, null));
    await tester.pumpAndSettle();
    expect(app.text('rally.meet.late.replaced'), findsOneWidget);
    await app.tapText('rally.meet.late.pick');
    await app.tap(find.byKey(MeetGuest.teamKey(1)));
    expect(app.path, const RallyRoundRoute().location);
    expect(app.round!.me.team, 1);
    await app.close();
  });

  testWidgets('ohne Plan führt „Rallye planen“ gleich zur ersten Frage', (
    tester,
  ) async {
    size(tester);
    final RallyApp app = RallyApp(tester, await game.account('Anna'));
    await app.show();
    await app.go(const ChallengesRoute().location);
    await app.tap(find.byKey(RallyPlayTab.planKey));
    expect(app.path, const RallyPlannerRoute(id: 'new').location);
    expect(app.text('rally.plan.occasion.title'), findsOneWidget);
    await app.close();
  });
}
