/// Eine ganze Runde über die echte App auf zwei Handys (P126, R7).
library;

import 'package:fact_app/app/rally/rally_play_tab.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/quick_start_page.dart';
import 'package:fact_app/features/rally/presentation/pages/waiting_room_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import '../../features/rally/support/rally_game.dart';
import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import 'rally_app.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('zwei Handys spielen eine Runde: Einladung, Funkloch, Neustart, '
      'der Gastgeber geht, der Gast bringt sie zu Ende', (tester) async {
    holdPlatformViews(tester);
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final InMemoryRallyWorld world = InMemoryRallyWorld();
    world.server.addPuzzles(
      trialPuzzlesOf(rallyFacts, languages: const <String>['de', 'en']),
    );
    final RallyGame game = RallyGame(world);
    final RallyApp anna = RallyApp(tester, await game.account('Anna'));
    RallyApp ben = RallyApp(tester, await game.guest('Ben'));

    /// Geht zur nächsten offenen Station und wählt dort [choice].
    Future<void> answerNext(RallyApp app, {required String choice}) async {
      final RoundStation station = app.round!.stations.firstWhere(
        (RoundStation each) => !each.state.isSettled,
      );
      await app.walkTo(station.point);
      await app.tap(find.text(choice));
      await app.tap(find.byKey(RoundPageKeys.send));
      // Nur wer Mitspieler hat, wird noch einmal gefragt.
      if (app.round!.present.length > 1) {
        await app.tap(find.byKey(RoundPageKeys.confirm));
      }
    }

    // Anna richtet die Runde ein und landet im Warteraum.
    await anna.show();
    await anna.go(const ChallengesRoute().location);
    await anna.tap(find.byKey(RallyPlayTab.friendsKey));
    await anna.tap(find.byKey(RoundNameField.suggestionKey));
    await anna.tap(find.byKey(QuickStartPage.goKey));
    expect(anna.path, const RallyRoundRoute().location);
    expect(find.byType(WaitingRoomPage), findsOneWidget);
    final String code = anna.round!.code!.value;

    // Ben hat kein Konto und tippt den Code ein.
    await ben.show();
    await ben.go(const ChallengesRoute().location);
    await ben.tap(find.byKey(RallyPlayTab.joinKey));
    await tester.enterText(find.byKey(JoinRoundPage.codeKey), code);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(RoundNameField.inputKey), 'Ben');
    await tester.pumpAndSettle();
    await ben.tap(find.byKey(JoinRoundPage.joinKey));
    expect(ben.path, const RallyRoundRoute().location);
    expect(find.text('Anna'), findsOneWidget);

    // Anna sieht ihn und startet.
    await anna.show();
    expect(find.text('Ben'), findsOneWidget);
    await anna.tap(find.byKey(WaitingRoomPage.startKey));
    expect(anna.round!.state, RoundState.running);
    await answerNext(anna, choice: 'Einen Löwen');
    expect(anna.round!.stations.first.state, StationState.right);

    // Ben ist an der zweiten Station im Funkloch. Seine Antwort wartet.
    await ben.show();
    expect(ben.round!.stations.first.state, StationState.right);
    ben.player.fake.isOnline = false;
    if (find.byKey(RoundPageKeys.next).evaluate().isNotEmpty) {
      await ben.tap(find.byKey(RoundPageKeys.next));
    }
    await answerNext(ben, choice: 'Einen Löwen');
    expect(ben.text('rally.sent.title'), findsWidgets);

    // Das System beendet die App. Wieder mit Netz geht die Antwort hinaus,
    // und die Runde steht von selbst da.
    ben = await ben.restart();
    ben.player.fake.isOnline = true;
    await ben.show();
    await tester.pumpAndSettle();
    expect(ben.path, const RallyRoundRoute().location);
    expect(ben.round!.stations[1].state, StationState.right);

    // Anna geht. Ben ist allein. Ohne Konto wird er nicht Gastgeber, aber er
    // spielt zu Ende.
    await anna.show();
    await anna.tap(find.byKey(RoundPageKeys.leave));
    await anna.tap(find.byKey(RoundPageKeys.confirm));
    expect(anna.path, const ChallengesRoute().location);
    expect(anna.round, isNull);
    expect(find.byKey(RallyPlayTab.soloKey), findsOneWidget);

    await ben.show();
    expect(ben.round!.present.single.name, 'Ben');
    expect(ben.round!.me.isLead, isFalse);
    for (int left = 20; left > 0; left--) {
      if (ben.round!.state != RoundState.running) {
        break;
      }
      if (find.byKey(RoundPageKeys.next).evaluate().isNotEmpty) {
        await ben.tap(find.byKey(RoundPageKeys.next));
        continue;
      }
      await answerNext(ben, choice: 'Einen Löwen');
    }
    expect(ben.round!.state, RoundState.finished);
    if (find.byKey(RoundPageKeys.next).evaluate().isNotEmpty) {
      await ben.tap(find.byKey(RoundPageKeys.next));
    }
    expect(ben.text('rally.reward.guestTitle'), findsOneWidget);
    await ben.tap(find.byKey(RoundPageKeys.done));
    expect(ben.path, isNot(const RallyRoundRoute().location));

    await tester.pumpWidget(const SizedBox());
    await ben.close();
    await anna.close();
  });
}
