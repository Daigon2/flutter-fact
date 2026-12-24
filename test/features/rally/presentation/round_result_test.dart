/// Das Ergebnis: T78 des Plans, dazu Plätze, Abruf der Coins und Schließen.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reward_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/round_page_harness.dart';

final AppStrings de = AppStrings.of(AppLanguage.de);

void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  group('T78: jeder Grund hat einen eigenen Satz', () {
    for (final AppLanguage language in AppLanguage.values) {
      test('auf ${language.code}', () {
        final AppStrings strings = AppStrings.of(language);
        final Set<String> sentences = <String>{
          for (final RewardRefusal reason in RewardRefusal.values)
            refusalText(strings, reason),
        };
        expect(sentences, hasLength(RewardRefusal.values.length));
        for (final String sentence in sentences) {
          expect(sentence, isNot(contains('rally.')));
          expect(sentence, isNot(contains('{')));
        }
      });
    }

    testWidgets('allein gespielt: der Grund steht da, kein Abruf', (
      tester,
    ) async {
      final RallyPlayer player = (await game.running(1)).first;
      await player.playAll();
      final PagePhone page = await PagePhone.open(tester, player);

      expect(find.text(de.text('rally.reward.none')), findsOneWidget);
      expect(find.text(de.text('rally.reward.alone')), findsOneWidget);
      expect(find.text('Geschafft!'), findsOneWidget);
      expect(find.text('300 Punkte'), findsOneWidget);
      expect(find.text('von maximal 300'), findsOneWidget);
      await page.close();
    });

    testWidgets('Gast: Einladung für das nächste Mal, ohne Versprechen für '
        'heute', (tester) async {
      final RallyPlayer host = await game.account('Anna');
      final RallyPlayer guest = await game.guest('Ben');
      await guest.join(await game.open(host));
      await host.start();
      await host.playAll();
      final PagePhone page = await PagePhone.open(tester, guest);

      expect(find.text(de.text('rally.reward.guestBody')), findsOneWidget);
      expect(find.text(de.text('rally.reward.none')), findsNothing);
      await page.tap(RoundPageKeys.createAccount);
      expect(page.createdAccounts, 1);
      await page.close();
    });
  });

  group('Coins', () {
    testWidgets('kommen von selbst, einmal', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(find.text('+20 Coins'), findsOneWidget);
      expect(find.text(de.text('rally.reward.paid')), findsOneWidget);
      expect((await all.first.look()).reward, isA<RewardPaid>());
      expect((await all.last.look()).reward, isA<RewardWaiting>());
      await page.close();
    });

    testWidgets('ohne Netz nie „ist auf deinem Konto“, danach schon', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll(count: 2);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      // Das andere Handy beendet, danach reißt die Verbindung ab.
      await page.send('Drachen3', confirm: true);
      all.first.fake.isOnline = false;
      await page.tap(RoundPageKeys.next);

      expect(find.text(de.text('rally.reward.waiting')), findsOneWidget);
      expect(find.text(de.text('rally.reward.paid')), findsNothing);

      all.first.fake.isOnline = true;
      await tester.pump(RoundRules.retryOffline);
      await tester.pumpAndSettle();
      expect(find.text(de.text('rally.reward.paid')), findsOneWidget);
      await page.close();
    });

    testWidgets('E-497: ausgeschaltet kommen sie erst beim nächsten Öffnen', (
      tester,
    ) async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      game = RallyGame(world);
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final PagePhone page = await PagePhone.open(
        tester,
        all.first,
        beforeOpen: () => world.server.isSwitchedOff = true,
      );
      world.server.isSwitchedOff = false;
      await tester.pump(const Duration(hours: 1));
      await tester.pumpAndSettle();
      expect((await all.first.look()).reward, isA<RewardWaiting>());
      expect(find.text(de.text('rally.reward.later')), findsOneWidget);

      page.phone
        ..background()
        ..foreground();
      await tester.pumpAndSettle();
      expect(find.text(de.text('rally.reward.paid')), findsOneWidget);
      await page.close();
    });

    testWidgets('die Antwort geht verloren: gezahlt ist trotzdem einmal', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final PagePhone page = await PagePhone.open(tester, all.last);
      expect((await all.first.look()).reward, isA<RewardWaiting>());
      await page.close();

      final PagePhone other = await PagePhone.open(
        tester,
        all.first,
        beforeOpen: () => all.first.fake.loseNextReply(),
      );
      await tester.pump(RoundRules.retryOffline);
      await tester.pumpAndSettle();
      await tester.pump(RoundRules.retryOffline);
      await tester.pumpAndSettle();

      expect(find.text(de.text('rally.reward.paid')), findsOneWidget);
      await other.close();
    });
  });

  group('Platz', () {
    testWidgets('gewonnen, mit Endstand und Tempo-Bonus', (tester) async {
      final List<RallyPlayer> all = await game.running(
        2,
        teams: 2,
        legMeters: 80,
      );
      await game.pass(const Duration(minutes: 20));
      await all.first.playAll();
      await game.pass(const Duration(minutes: 20));
      await all.last.playAll(count: 2);
      await all.last.skip((await all.last.look()).currentStation!.no);
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(find.text(de.text('rally.play.end.won')), findsOneWidget);
      expect(find.text('350 Punkte'), findsWidgets);
      expect(find.textContaining('Zielbonus 50'), findsOneWidget);
      expect(find.textContaining('Fragen 200'), findsOneWidget);
      await page.close();

      final PagePhone other = await PagePhone.open(tester, all.last);
      expect(find.text('von 2 Teams'), findsOneWidget);
      expect(find.text(de.text('rally.play.end.won')), findsNothing);
      await other.close();
    });

    for (final AppLanguage language in AppLanguage.values) {
      test('E-476: jeder Grund ohne Zielbonus hat einen Satz, '
          '${language.code}', () {
        final AppStrings strings = AppStrings.of(language);
        expect(<String>{
          for (final SpeedRefusal reason in SpeedRefusal.values)
            speedRefusalText(strings, reason),
        }, hasLength(SpeedRefusal.values.length));
      });
    }

    testWidgets('E-476: warum kein Zielbonus, nur beim eigenen Team', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(
        2,
        teams: 2,
        legMeters: 80,
      );
      await game.pass(const Duration(minutes: 20));
      await all.first.playAll();
      await all.first.act(const EndRound());
      final String reason = speedRefusalText(de, SpeedRefusal.notFinished);

      final PagePhone winner = await PagePhone.open(tester, all.first);
      expect(find.text(reason), findsNothing);
      await winner.close();

      final PagePhone other = await PagePhone.open(tester, all.last);
      expect(find.text(reason), findsOneWidget);
      await other.close();
    });

    testWidgets('niemand hat etwas geschafft: Unentschieden, kein Sieger', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2, teams: 2);
      await all.first.act(const EndRound());
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(find.text(de.text('team.results.tied')), findsOneWidget);
      expect(find.text(de.text('rally.play.end.won')), findsNothing);
      expect(find.text(de.text('rally.end.byLead')), findsOneWidget);
      await page.close();
    });

    testWidgets('allein ohne eine Antwort: kein „Geschafft!“', (tester) async {
      final RallyPlayer player = (await game.running(1)).first;
      await player.act(const EndRound());
      final PagePhone page = await PagePhone.open(tester, player);

      expect(find.text('Geschafft!'), findsNothing);
      expect(find.text(de.text('rally.play.end.thanks')), findsOneWidget);
      await page.close();
    });

    testWidgets('Platz und Punkte werden in einem Satz vorgelesen', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2, teams: 2);
      await all.last.playAll();
      await all.first.act(const EndRound());
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(
        find.semantics.byLabel(
          RegExp(r'Platz 2[\s\S]*von 2 Teams[\s\S]*0 Punkte'),
        ),
        findsOne,
      );
      await page.close();
    });
  });

  testWidgets('eine Station im Ergebnis öffnet, was dort war', (tester) async {
    final RallyPlayer player = (await game.running(1)).first;
    await player.playAll();
    final PagePhone page = await PagePhone.open(tester, player);

    await page.tapOn(find.text('Platz 2'));
    expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
    expect(find.text('Weil Nummer 2.'), findsOneWidget);
    await page.tap(RoundPageKeys.next);
    expect(find.text('Geschafft!'), findsOneWidget);
    await page.close();
  });

  testWidgets('T80: „Fertig“ schließt und blendet die Runde aus', (
    tester,
  ) async {
    final RallyPlayer player = (await game.running(1)).first;
    await player.playAll();
    final PagePhone page = await PagePhone.open(tester, player);

    await page.tap(RoundPageKeys.done);

    expect(page.closed, 1);
    expect(await player.phone.current(), isNull);
    await page.close();
  });

  testWidgets('abgesagt: die Seite sagt es und lässt sich schließen', (
    tester,
  ) async {
    final List<RallyPlayer> all = await game.openWith(2);
    // Wer die App erst danach öffnet. Vorher erklärt es der Warteraum.
    await all.first.act(const CancelRound());
    final PagePhone page = await PagePhone.open(tester, all.last);

    expect(find.text(de.text('rally.cancelled.title')), findsOneWidget);
    expect(find.text(de.text('rally.cancelled.byLead')), findsOneWidget);
    await page.tap(RoundPageKeys.done);
    expect(page.closed, 1);
    expect(await all.last.phone.current(), isNull);
    await page.close();
  });

  group('T84: 320 dp, Schrift 3.0, Englisch', () {
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('zwei Teams mit Gast und mit Konto, $name', (tester) async {
        final RallyPlayer host = await game.account(
          'Maximiliane',
          languageCode: 'en',
        );
        final RallyPlayer guest = await game.guest('Ben', languageCode: 'en');
        await guest.join(await game.open(host, teams: 2));
        await host.start();
        await host.playAll();
        await guest.playAll(count: 1);
        await host.act(const EndRound());
        for (final RallyPlayer player in <RallyPlayer>[host, guest]) {
          final PagePhone page = await PagePhone.open(
            tester,
            player,
            language: AppLanguage.en,
            theme: theme(),
            textScale: 3,
            size: const Size(320, 640),
          );
          expect(tester.takeException(), isNull);
          await expectMeetsGuidelines(tester);
          for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
            expect(
              text.data ?? '',
              isNot(matches('[\u00e4\u00f6\u00fc\u00df\u00c4\u00d6\u00dc]')),
            );
          }
          await page.close();
        }
      });
    }
  });
}
