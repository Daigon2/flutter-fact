/// Das Finale (R18, `nv1-rallye.md` 6.12): was Leitung und Teams sehen, während
/// aufgelöst wird, und was danach stehen bleibt.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/presentation/pages/meet_page.dart';
import 'package:fact_app/features/rally/presentation/round_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/guess_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_answers.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/setup_phone.dart';

void main() {
  late PlannedGame game;
  late RallyPlayer tom;
  setUp(() async {
    game = PlannedGame(InMemoryRallyWorld());
    tom = await game.account('Tom');
  });

  /// [team] erledigt Station [no], an der zweiten mit [guess].
  Future<void> play(RallyPlayer team, int no, String? guess) async {
    if (no == 2 && guess == null) {
      await team.act(const SkipStation(2));
    } else if (no == 2) {
      await team.guess(2, guess!);
    } else {
      await team.arrive(no);
      await team.answer(no);
    }
  }

  /// Drei Teams, an Station 2 eine Schätzfrage mit dem Wert 3412. Die Tipps
  /// stehen in [guesses], `null` lässt aus. Danach ist niemand mehr unterwegs.
  Future<List<RallyPlayer>> played({
    List<String?> guesses = const <String?>['3000', '3500', '5190'],
    bool leadPlays = false,
    bool isAllDone = true,
  }) async {
    final List<RallyPlayer> teams = await game.teamsOut(
      tom,
      await game.plan(
        tom,
        estimates: const <int, PlanNumber>{2: PlanNumber.whole(3412)},
      ),
      teams: guesses.length,
      leadPlays: leadPlays,
    );
    for (final (int i, RallyPlayer team) in teams.indexed) {
      if (!isAllDone && i == teams.length - 1) {
        break;
      }
      for (final RoundStation at in (await team.look()).stations) {
        await play(team, at.no, guesses[i]);
      }
    }
    return teams;
  }

  Future<void> showLead(
    WidgetTester tester, {
    PhoneLook look = const PhoneLook(),
  }) => showRallyPage(
    tester,
    SetupPhone.of(tom),
    MeetPage(round: tom.round, onClose: () {}, onShowRound: () {}),
    look: look,
  );

  int closed = 0;
  Future<void> showTeam(
    WidgetTester tester,
    RallyPlayer team, {
    PhoneLook look = const PhoneLook(),
    Duration Function()? elapsed,
  }) {
    closed = 0;
    return showRallyPage(
      tester,
      SetupPhone.of(team),
      RoundPage(
        location: const PlayerLocation(),
        onClose: () => closed++,
        onTurnLocationOn: () {},
        onOpenMaps: (_) {},
        map: (_) => const SizedBox(height: 120),
        answerInput: (_) => const SizedBox(),
        fact: (_) => const SizedBox(),
        waitingRoom: (_) => const Text('waiting room'),
        onCreateAccount: () {},
      ),
      look: look,
      elapsed: elapsed,
    );
  }

  Future<void> next(WidgetTester tester) =>
      tapRound(tester, find.byKey(RevealPage.nextKey));

  /// Schließt die Seite samt allem, was darin noch wartet.
  Future<void> away(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 11));
  }

  Future<int> step() async => (await tom.appointment()).planned!.reveal!.step;

  group('die Leitung', () {
    testWidgets('blättert von „Alle da?“ bis zum Siegerteam', (tester) async {
      await played();
      await showLead(tester);
      expect(find.text('Gleich wird aufgelöst'), findsOneWidget);
      expect(find.text('Eine Schätzfrage ist noch offen'), findsOneWidget);
      expect(find.text('Im Ziel'), findsNWidgets(3));

      await next(tester);
      expect(find.text('Schätzfrage bei Platz 2'), findsOneWidget);
      expect(find.text('3500'), findsOneWidget);
      expect(find.text('3412'), findsNothing);

      await next(tester);
      expect(find.text('3412'), findsOneWidget);
      expect(find.text('3500, 88 daneben'), findsOneWidget);
      expect(find.text('+100'), findsOneWidget);

      await tapRound(tester, find.text('Zur Siegerehrung'));
      expect(find.text('Noch geheim'), findsNWidgets(2));
      await tapRound(tester, find.text('Nächster Platz'));
      await tapRound(tester, find.text('Siegerteam zeigen'));
      expect(find.text('Das Siegerteam'), findsOneWidget);
      expect(find.text('Noch geheim'), findsNothing);
      expect(find.byKey(RevealPage.skipKey), findsNothing);

      await tapRound(tester, find.text('Rallye beenden'));
      expect((await tom.look()).state, RoundState.finished);
    });

    testWidgets('blättert auch mit Enter, je Druck eine Seite (P146)', (
      tester,
    ) async {
      await played();
      await showLead(tester);
      final int before = await step();
      bool isChosen() =>
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<RoundMainButton>()
              ?.key ==
          RevealPage.nextKey;
      for (int i = 0; i < 9 && !isChosen(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(isChosen(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      // Zu früh, wie ein Doppeltipp.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await step(), before + 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await step(), before + 2);
    });

    testWidgets('E-858: ändert vorher noch Punkte, danach nicht mehr', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await played();
      await showLead(tester);
      await tapRound(tester, find.byKey(RevealPage.pointsKey));
      await tapRound(tester, find.byKey(LeadRunSheet.teamKey(1)));
      // Ein Handy zu trennen hilft jetzt niemandem.
      expect(find.byKey(LeadRunSheet.freeKey), findsNothing);
      await tapRound(tester, find.byKey(LeadRunSheet.pointsKey));
      await tapRound(tester, find.byKey(PointsStepper.moreKey));
      await tapRound(
        tester,
        find.byKey(const ValueKey<String>('lead-reason-costume')),
      );
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect(
        (await teams.first.look()).planned!.news.single,
        isA<PointsAdjusted>(),
      );
      while (find.byType(LeadRunSheet).evaluate().isNotEmpty) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await next(tester);
      await next(tester);
      expect(find.byKey(RevealPage.pointsKey), findsOneWidget);
      await next(tester);
      expect(find.byKey(RevealPage.pointsKey), findsNothing);
    });

    testWidgets('ein Doppeltipp geht nur einen Schritt', (tester) async {
      await played();
      await showLead(tester);
      final Offset at = tester.getCenter(find.byKey(RevealPage.nextKey));
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(await step(), 1);
    });

    testWidgets('T136: Drückt die andere Leitung zuerst, geht es trotzdem nur '
        'einen Schritt', (tester) async {
      final List<RallyPlayer> teams = await played();
      final RoundSnapshot round = await tom.appointment();
      await tom.act(AppointLead(round.phoneOf(1)!.id));
      await showLead(tester);
      final Finder button = find.byKey(RevealPage.nextKey);
      // Beide haben Schritt 0 vor sich.
      await teams.first.act(const RevealNext(0));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(await step(), 1);
    });

    testWidgets('kann gleich zum Ergebnis, aber erst auf Nachfrage', (
      tester,
    ) async {
      await played();
      await showLead(tester);
      await tapRound(tester, find.byKey(RevealPage.skipKey));
      expect((await tom.appointment()).state, RoundState.revealing);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await tom.look()).state, RoundState.finished);
    });

    testWidgets('ruft von unterwegs zum Finale und liest vorher, wer noch '
        'spielt', (tester) async {
      final List<RallyPlayer> teams = await played(isAllDone: false);
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.timeKey));
      await tapRound(tester, find.byKey(LeadRunSheet.endKey));
      expect(find.textContaining('Noch unterwegs: Eulen.'), findsOneWidget);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(find.byType(RevealPage), findsOneWidget);
      expect((await teams.last.look()).state, RoundState.revealing);
    });

    testWidgets('ohne Netz bleibt der Schritt stehen, und sie erfährt warum', (
      tester,
    ) async {
      await played();
      await showLead(tester);
      tom.fake.isOnline = false;
      await next(tester);
      expect(find.text('Gleich wird aufgelöst'), findsOneWidget);
      expect(shownText(tester), contains('Verbindung'));
      tom.fake.isOnline = true;
      expect(await step(), 0);
      await away(tester);
    });

    testWidgets('spielt sie mit, sieht sie beides', (tester) async {
      await played(leadPlays: true);
      await showTeam(tester, tom);
      expect(find.text('3 von 3 Stationen'), findsOneWidget);
      expect(find.byKey(RevealPage.nextKey), findsOneWidget);
      expect(find.byKey(RevealPage.pointsKey), findsOneWidget);
    });
  });

  group('ein Team', () {
    testWidgets('zieht mit und kann nichts drücken', (tester) async {
      final List<RallyPlayer> teams = await played();
      await showTeam(tester, teams[1]);
      expect(find.textContaining('sobald Tom blättert'), findsOneWidget);
      expect(find.textContaining('Die Schätzfrage fehlt noch'), findsOne);
      expect(find.byKey(RevealPage.nextKey), findsNothing);

      await tom.act(const RevealNext(0));
      await tester.pumpAndSettle();
      expect(find.text('Füchse (ihr)'), findsOneWidget);
      expect(shownText(tester), isNot(contains('3412')));
      await tom.act(const RevealNext(1));
      await tester.pumpAndSettle();
      expect(find.text('3412'), findsOneWidget);
      expect(find.byKey(RevealPage.nextKey), findsNothing);
    });

    testWidgets('T139: ist die Leitung lange still, geht es ohne sie weiter', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await played();
      Duration passed = Duration.zero;
      await showTeam(tester, teams.first, elapsed: () => passed);
      expect(find.byKey(RevealPage.nextKey), findsNothing);

      await game.pass(PlanRules.revealSilence);
      passed = PlanRules.revealSilence;
      await tester.pump(PlanRules.revealSilence + const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.textContaining('Von Tom kommt gerade nichts'), findsOne);
      await next(tester);
      expect(await step(), 1);
      await away(tester);
    });

    testWidgets('T141: geht mitten im Finale, und die Coins bleiben', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await played();
      await showTeam(tester, teams.first);
      await tapRound(tester, find.byKey(RevealPage.leaveKey));
      expect(find.textContaining('Deine Coins bleiben dir'), findsOneWidget);
      await tapRound(tester, find.byKey(RoundPageKeys.confirm));
      expect(closed, 1);
      await away(tester);
    });

    testWidgets('liest sein letztes Ergebnis zu Ende, dann kommt das Finale', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await played(
        guesses: <String?>['3000', '3500'],
        isAllDone: false,
      );
      final RallyPlayer last = teams.last;
      final List<RoundStation> route = (await last.look()).stations;
      for (final RoundStation at in route.take(2)) {
        await play(last, at.no, '3500');
      }
      await showTeam(tester, last);
      await play(last, route.last.no, '3500');
      await tester.pumpAndSettle();
      expect((await last.look()).state, RoundState.revealing);
      expect(find.byType(RevealPage), findsNothing);
      await tapRound(tester, find.byKey(RoundPageKeys.next));
      expect(find.byType(RevealPage), findsOneWidget);
    });

    testWidgets('gewinnt, und das steht groß da', (tester) async {
      final List<RallyPlayer> teams = await played();
      await showTeam(tester, teams[1]);
      for (int at = 0; at < 5; at++) {
        await tom.act(RevealNext(at));
        await tester.pumpAndSettle();
      }
      expect(find.text('Ihr habt gewonnen!'), findsOneWidget);
      // Liegt alles offen, hängt es nicht mehr an der Leitung (J318).
      await tapRound(tester, find.text('Zum Ergebnis'));
      expect((await tom.look()).state, RoundState.finished);
    });
  });

  group('Sonderfälle:', () {
    testWidgets('niemand hat getippt', (tester) async {
      await played(guesses: <String?>[null, null]);
      await showLead(tester);
      await next(tester);
      expect(find.text('3412'), findsOneWidget);
      expect(find.text('Hier hat kein Team getippt.'), findsOneWidget);
      expect(find.text('Zur Siegerehrung'), findsOneWidget);
    });

    testWidgets('eins hat nicht getippt, zwei dasselbe', (tester) async {
      await played(guesses: <String?>['3412', '3412', null]);
      await showLead(tester);
      await next(tester);
      expect(find.text('Ohne Tipp: Eulen'), findsOneWidget);
      await next(tester);
      expect(find.text('3412, Genau getroffen'), findsNWidgets(2));
      await next(tester);
      await next(tester);
      expect(find.text('Gemeinsam auf Platz 1'), findsOneWidget);
      expect(find.text('Löwen und Füchse'), findsOneWidget);
    });

    testWidgets('alle spielen außer Wertung', (tester) async {
      await played(guesses: <String?>['3000', '3500']);
      await tom.act(const SetExcluded(1, isExcluded: true));
      await tom.act(const SetExcluded(2, isExcluded: true));
      await tom.act(const RevealNext(0));
      await tom.act(const RevealNext(1));
      await tom.act(const RevealNext(2));
      await showLead(tester);
      expect(find.text('Diesmal ohne Sieger'), findsOneWidget);
      expect(find.text('Rallye beenden'), findsOneWidget);
    });

    testWidgets('die Schätzstation ist geschlossen, dann kommen gleich die '
        'Plätze', (tester) async {
      final List<RallyPlayer> teams = await game.teamsOut(
        tom,
        await game.plan(
          tom,
          estimates: const <int, PlanNumber>{2: PlanNumber.whole(3412)},
        ),
      );
      await tom.act(const CloseStation(2));
      for (final RallyPlayer team in teams) {
        await team.playAll();
      }
      await showLead(tester);
      expect(find.text('Als Nächstes kommt die Siegerehrung'), findsOneWidget);
      await next(tester);
      expect(find.text('Siegerehrung'), findsOneWidget);
    });

    testWidgets('mit reduzierter Bewegung steht alles sofort da', (
      tester,
    ) async {
      await played();
      await tom.act(const RevealNext(0));
      await tom.act(const RevealNext(1));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await showLead(tester);
      expect(find.text('3412'), findsOneWidget);
      expect(find.text('+100'), findsOneWidget);
    });

    testWidgets('der Vorleser hört jeden Schritt', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<RallyPlayer> teams = await played();
      await showTeam(tester, teams.first);
      await tom.act(const RevealNext(0));
      await tom.act(const RevealNext(1));
      await tester.pump();
      await tester.pump();
      // Schon während die Zahl noch zählt.
      expect(find.semantics.byLabel(RegExp('Richtig ist: 3412')), findsOne);
      await tester.pumpAndSettle();
      await tom.act(const RevealNext(2));
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel(RegExp(r'^Platz 3: \w+, \d+ Punkte')),
        findsOne,
      );
      handle.dispose();
    });
  });

  group('die Schätzfrage unterwegs:', () {
    Future<RallyPlayer> atEstimate(WidgetTester tester) async {
      final List<RallyPlayer> teams = await game.teamsOut(
        tom,
        await game.plan(
          tom,
          stations: 2,
          estimates: const <int, PlanNumber>{
            1: PlanNumber.whole(3412),
            2: PlanNumber.whole(12),
          },
        ),
      );
      final RallyPlayer team = teams.first;
      await team.arrive((await team.look()).currentStation!.no);
      await showTeam(tester, team);
      return team;
    }

    testWidgets('nur eine Zahl geht hinaus, danach steht der Tipp', (
      tester,
    ) async {
      final RallyPlayer team = await atEstimate(tester);
      expect(find.textContaining('Ihr habt einen Tipp.'), findsOneWidget);
      Future<void> type(String text) async {
        await tester.enterText(find.byKey(GuessField.inputKey), text);
        await tester.pumpAndSettle();
      }

      await type('1,2345');
      expect(find.textContaining('Bitte nur eine Zahl'), findsOneWidget);
      await tapRound(tester, find.byKey(RoundPageKeys.send));
      expect((await team.look()).stations.first.answers, isEmpty);

      await type('1.200');
      await tapRound(tester, find.byKey(RoundPageKeys.send));
      expect(find.text('Euer Tipp steht'), findsOneWidget);
      expect(find.text('Richtig!'), findsNothing);
      await tapRound(tester, find.byKey(RoundPageKeys.next));
      await tapRound(tester, find.byKey(RoundPageKeys.score));
      expect(find.text('Tipp abgegeben'), findsOneWidget);
    });
  });

  group('danach:', () {
    testWidgets('E-958: von zwei Teams wusste es eins', (tester) async {
      final List<RallyPlayer> teams = await played(
        guesses: const <String?>['3000', '3500'],
        isAllDone: false,
      );
      await tom.closeRally();
      await showTeam(tester, teams.first);
      expect(find.text('1 von 2 Teams wusste es'), findsNWidgets(2));
    });

    testWidgets('lesen Team und Leitung dieselben Antworten', (tester) async {
      final List<RallyPlayer> teams = await played();
      await tom.act(
        const AdjustPoints(1, PointsAdjustment(-50, 'Mit dem Taxi gefahren')),
      );
      await tom.closeRally();
      await showTeam(tester, teams[1]);
      expect(find.text('Die Antworten'), findsOneWidget);
      expect(find.text('Richtig ist: 3412'), findsOneWidget);
      expect(find.text('Am nächsten dran: Füchse'), findsOneWidget);
      expect(find.textContaining('Ihr: 3500, 88 daneben'), findsOneWidget);
      expect(find.text('3 von 3 Teams wussten es'), findsNWidgets(2));
      expect(find.text('50 Punkte weg: Mit dem Taxi gefahren'), findsOne);
      await tapRound(tester, find.byKey(RoundAnswers.rowKey(2)));
      expect(find.text('Richtig ist: 3412'), findsOneWidget);
      expect(find.byType(GuessCard), findsOneWidget);
      await tapRound(tester, find.byKey(RoundPageKeys.next));

      await tester.pumpWidget(const SizedBox());
      await showTeam(tester, tom);
      expect(find.text('Das Siegerteam'), findsOneWidget);
      expect(find.text('Richtig ist: 3412'), findsOneWidget);
      expect(find.textContaining('Ihr: '), findsNothing);
      expect(
        find.text(
          'Du hast geleitet und nicht selbst gespielt. Coins gibt es fürs '
          'Mitspielen.',
        ),
        findsOneWidget,
      );
      await away(tester);
    });
  });

  group('lesbar', () {
    for (final (String name, PhoneLook look) in const <(String, PhoneLook)>[
      ('klein, größte Schrift, dunkel, englisch', PhoneLook.worst),
      (
        '320 × 568 mit Schrift 3',
        PhoneLook(size: Size(320, 568), textScale: 3),
      ),
      ('hell', PhoneLook()),
      ('Tablet quer', PhoneLook(size: Size(1194, 834))),
      ('englisch dunkel', PhoneLook(language: AppLanguage.en, isDark: true)),
    ]) {
      testWidgets('jeder Schritt, $name', (tester) async {
        final List<RallyPlayer> teams = await played(
          guesses: <String?>['3000', '3500', null],
        );
        await tom.act(const AdjustPoints(1, PointsAdjustment(-50, 'Taxi')));
        for (int at = 0; ; at++) {
          await showLead(tester, look: look);
          await expectReadable(tester);
          await tester.pumpWidget(const SizedBox());
          await showTeam(tester, teams.first, look: look);
          await expectReadable(tester);
          await tester.pumpWidget(const SizedBox());
          if ((await tom.appointment()).planned!.reveal!.isComplete) {
            break;
          }
          await tom.act(RevealNext(at));
        }
        await tom.closeRally().onError<RallyFailure>((_, _) {});
        await showTeam(tester, teams.first, look: look);
        await expectReadable(tester);
        await away(tester);
      });
    }
  });
}
