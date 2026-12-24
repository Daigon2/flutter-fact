/// Unterwegs in einer Runde: T67, T73, T74, T77, T84 und T85 des Plans und was
/// ohne Netz auf der Seite passiert.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/presentation/round_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';
import '../support/rally_world.dart';
import '../support/round_page_harness.dart';

final AppStrings de = AppStrings.of(AppLanguage.de);

void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  RoundStation stationOf(PagePhone page, int no) => page
      .phone
      .round
      .snapshot!
      .stations
      .firstWhere((RoundStation each) => each.no == no);

  group('E-497: ausgeschaltet', () {
    testWidgets('unterwegs: der Stand bleibt, der Knopf fragt neu', (
      tester,
    ) async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      final RallyPlayer player = (await RallyGame(world).running(1)).first;
      final PagePhone page = await PagePhone.open(tester, player);
      world.server.isSwitchedOff = true;
      await tester.pumpAndSettle();
      expect(find.text(de.text('rally.sync.off')), findsOneWidget);
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);

      world.server.isSwitchedOff = false;
      await page.tapOn(find.text(de.text('rally.round.retry')));
      expect(find.text(de.text('rally.sync.off')), findsNothing);
      await page.close();
    });

    testWidgets('ohne Stand: ein Satz und derselbe Knopf', (tester) async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      final RallyPlayer player = (await RallyGame(world).running(1)).first;
      world.server.isSwitchedOff = true;
      final PagePhone page = await PagePhone.open(tester, player);
      expect(find.text(de.text('rally.sync.off')), findsOneWidget);

      world.server.isSwitchedOff = false;
      await page.tapOn(find.text(de.text('rally.round.retry')));
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
      await page.close();
    });
  });

  testWidgets('der Kopf geht über die ganze Breite', (tester) async {
    final RallyPlayer player = (await game.running(1)).first;
    final PagePhone page = await PagePhone.open(tester, player);
    expect(tester.getSize(find.byType(PageBackHeader)).width, 390);
    await page.close();
  });

  group('Weg', () {
    for (final (String name, PlayerLocation here) in <(String, PlayerLocation)>[
      ('gute Ortung', PagePhone.at(0)),
      ('ungenaue Ortung', PagePhone.at(0, accuracy: 900)),
      ('keine Ortung', const PlayerLocation()),
      ('Standort aus', const PlayerLocation(access: PlayerLocationAccess.off)),
    ]) {
      testWidgets('T67: „Wir kommen nicht hin“ steht da, $name', (
        tester,
      ) async {
        final List<RallyPlayer> all = await game.running(1);
        final PagePhone page = await PagePhone.open(
          tester,
          all.first,
          location: here,
        );

        expect(find.text('Platz 1'), findsOneWidget);
        expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
        expect(find.text('Was steht hier? (1)'), findsNothing);
        await page.close();
      });
    }

    testWidgets('nahe genug öffnet die Frage von selbst', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(
        tester,
        all.first,
        location: PagePhone.at(80),
      );
      expect(find.text('70 m'), findsOneWidget);

      await page.walkTo(95);

      expect(find.text('Was steht hier? (1)'), findsOneWidget);
      expect(stationOf(page, 1).state, StationState.open);
      await page.close();
    });

    testWidgets('„Wir sind da“ öffnet die Frage ohne Ortung', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);

      await page.reportArrival();

      expect(find.text('Was steht hier? (1)'), findsOneWidget);
      await page.close();
    });

    testWidgets('auslassen fragt nach und führt zur nächsten Station', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);

      await page.tap(RoundPageKeys.cannotReach);
      await page.tap(RoundPageKeys.skip);
      expect(find.text(de.text('rally.way.skipBody')), findsOneWidget);
      await page.tap(RoundPageKeys.confirm);

      expect(find.text('Platz 2'), findsOneWidget);
      expect(stationOf(page, 1).state, StationState.skipped);
      expect(find.text(de.text('rally.play.toast.mateMoved')), findsNothing);
      await page.close();
    });

    testWidgets('die Karten-App bekommt den Ort der Station', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);

      await page.tap(RoundPageKeys.maps);

      expect(
        page.openedMaps.single.latitude,
        stationOf(page, 1).point.latitude,
      );
      await page.close();
    });
  });

  group('Teamantwort', () {
    testWidgets('T73: allein im Team ohne Rückfrage', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.send('Drachen1');

      expect(find.byKey(RoundPageKeys.confirm), findsNothing);
      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      await page.close();
    });

    testWidgets('T73: zu zweit mit Rückfrage, sie nennt die Antwort', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.send('Drachen1');

      expect(find.textContaining('Drachen1. Pro Team'), findsOneWidget);
      expect(stationOf(page, 1).answers, isEmpty);
      await page.tap(RoundPageKeys.confirm);
      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      await page.close();
    });

    testWidgets('eine leere Antwort geht nicht hinaus', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.send('   ');

      expect(stationOf(page, 1).answers, isEmpty);
      expect(page.phone.queue.waiting, isEmpty);
      await page.close();
    });

    testWidgets('T74: war B schneller, steht es da', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      // Bs Antwort ist beim Server, bevor A davon erfährt.
      all.first.fake.isOnline = false;
      await all.last.answer(1);
      await page.send('Kamel', confirm: true);
      all.first.fake.isOnline = true;
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();

      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      expect(find.textContaining('Person 2 war schneller'), findsOneWidget);
      await page.tapOn(find.text(de.text('rally.notice.ok')));
      expect(find.textContaining('war schneller'), findsNothing);
      await page.close();
    });

    testWidgets('antwortet B, während A tippt, liest A das Ergebnis', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      await tester.enterText(find.byKey(testAnswerField), 'Dra');

      await all.last.answer(1);
      await tester.pumpAndSettle();

      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      expect(
        find.text('Person 2 hat für euer Team geantwortet'),
        findsOneWidget,
      );
      await page.tap(RoundPageKeys.next);
      expect(find.text('Platz 2'), findsOneWidget);
      await page.close();
    });

    testWidgets('lässt B die Station aus, sagt die Seite es', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.first);

      await all.last.skip(1);
      await tester.pumpAndSettle();

      expect(find.text('Platz 2'), findsOneWidget);
      expect(find.text(de.text('rally.play.toast.mateMoved')), findsOneWidget);
      await page.close();
    });

    testWidgets('der zweite Versuch: was falsch war, wie viel es noch gibt', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.send('Kamel');

      expect(find.text('„Kamel“ war es nicht.'), findsOneWidget);
      expect(find.text(de.text('rally.play.q.retryBody')), findsOneWidget);
      expect(find.text('Kamel'), findsNothing, reason: 'das Feld ist leer');
      await page.send('Drachen1');
      expect(find.text('+50 Punkte im zweiten Versuch'), findsOneWidget);
      await page.close();
    });

    testWidgets('wer zu früh aufgibt, liest es im Ergebnis', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      await page.send('Kamel');

      await page.tap(RoundPageKeys.giveUp);

      expect(find.text(de.text('rally.play.r.wrong')), findsOneWidget);
      expect(find.text(de.text('rally.answer.lapsed')), findsOneWidget);
      expect(find.text('Weil Nummer 1.'), findsNothing);
      expect(find.text(de.text('rally.answer.inFact')), findsOneWidget);
      await page.close();
    });

    testWidgets('eine Auswahl nennt den Text, nicht die Kennung', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(
        1,
        kind: StationKind.choice,
      );
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.send('a');

      expect(find.text('ein Haus'), findsOneWidget);
      expect(find.text(de.text('rally.answer.lapsed')), findsNothing);
      await page.close();
    });
  });

  testWidgets('schickt B ab, während As Rückfrage offen ist, geht nichts still '
      'verloren', (tester) async {
    final List<RallyPlayer> all = await game.running(2);
    final PagePhone page = await PagePhone.open(tester, all.first);
    await page.reportArrival();
    await page.send('Drachen1');

    await all.last.answer(1, right: false);
    await tester.pumpAndSettle();
    await page.tap(RoundPageKeys.confirm);

    // Bs Antwort steht da, As Eingabe wartet im Feld auf den zweiten Versuch.
    expect(
      find.text('Person 2 hat „Kamel“ geantwortet. Das war es nicht.'),
      findsOneWidget,
    );
    expect(stationOf(page, 1).answers, hasLength(1));
    expect(find.text('Drachen1'), findsOneWidget);
    await page.tap(RoundPageKeys.send);
    await page.tap(RoundPageKeys.confirm);
    expect(find.text('+50 Punkte im zweiten Versuch'), findsOneWidget);
    await page.close();
  });

  group('Hinweis', () {
    testWidgets('steht da, sobald ihn jemand nimmt', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();

      await page.tap(RoundPageKeys.hint);

      expect(find.text('Schau nach oben (1).'), findsOneWidget);
      expect(find.byKey(RoundPageKeys.hint), findsNothing);
      await page.close();
    });

    testWidgets('ohne Netz sagt die Seite, warum er nicht kommt', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      all.first.fake.isOnline = false;

      await page.tap(RoundPageKeys.hint);

      expect(find.text(de.text('rally.hint.offline')), findsOneWidget);
      expect(find.byKey(RoundPageKeys.hint), findsOneWidget);
      await page.close();
    });
  });

  testWidgets('T77: erst der Ort, der Fakt nach der Station', (tester) async {
    final List<RallyPlayer> all = await game.running(1);
    final PagePhone page = await PagePhone.open(tester, all.first);
    expect(find.text('Platz 1'), findsOneWidget);
    expect(find.text('fact 1'), findsNothing);
    await page.reportArrival();
    expect(find.text('fact 1'), findsNothing);

    await page.send('Drachen1');

    expect(find.text('fact 1'), findsOneWidget);
    expect(find.text('Weil Nummer 1.'), findsOneWidget);
    await page.close();
  });

  group('ohne Netz', () {
    testWidgets('geht das Team weiter, das Ergebnis kommt nach', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      all.first.fake.isOnline = false;

      await page.send('Drachen1');
      expect(find.text(de.text('rally.sent.title')), findsOneWidget);
      await page.tap(RoundPageKeys.next);
      expect(find.text('Platz 2'), findsOneWidget);
      await page.reportArrival();
      await page.send('Kamel');
      await page.tap(RoundPageKeys.next);
      expect(find.text('Platz 3'), findsOneWidget);

      all.first.fake.isOnline = true;
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();

      expect(find.text('Station 1: richtig!'), findsOneWidget);
      expect(find.textContaining('Station 2 war noch nicht'), findsOneWidget);
      await page.tapOn(find.text(de.text('rally.late.show')));
      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      await page.tap(RoundPageKeys.next);
      expect(find.text('Platz 3'), findsOneWidget);
      expect(find.text('Station 1: richtig!'), findsNothing);

      await page.tapOn(find.text(de.text('rally.late.back')));
      expect(find.text('Was steht hier? (2)'), findsOneWidget);
      await page.send('Drachen2');
      expect(find.text('+50 Punkte im zweiten Versuch'), findsOneWidget);
      await page.close();
    });

    testWidgets('nach einem Neustart steht die wartende Antwort noch da', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final AppPhone before = AppPhone(all.first);
      await tester.pumpAndSettle();
      await all.first.arrive(1);
      await tester.pumpAndSettle();
      before.answer(1);
      all.first.fake.isOnline = false;
      await tester.pumpAndSettle();
      before.kill();

      all.first.fake.isOnline = true;
      final PagePhone page = await PagePhone.open(
        tester,
        all.first,
        phone: AppPhone(all.first, storage: before.storage),
      );

      expect(stationOf(page, 1).state, StationState.right);
      expect(stationOf(page, 1).answers, hasLength(1));
      await page.close();
    });

    testWidgets('ohne je einen Stand steht da, worauf man wartet', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      all.first.fake.isOnline = false;
      final PagePhone page = await PagePhone.open(tester, all.first);
      expect(find.text(de.text('rally.round.needsNet')), findsOneWidget);

      all.first.fake.isOnline = true;
      await page.tapOn(find.text(de.text('rally.round.retry')));

      expect(find.text('Platz 1'), findsOneWidget);
      await page.close();
    });
  });

  group('Ende', () {
    testWidgets('das letzte Ergebnis bleibt, bis man es gelesen hat', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      await all.first.playAll(count: 2);
      final PagePhone page = await PagePhone.open(tester, all.first);
      await page.reportArrival();
      await page.send('Drachen3');

      expect(page.phone.round.snapshot!.state, RoundState.finished);
      expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
      expect(find.byKey(RoundPageKeys.done), findsNothing);
      expect(find.byKey(RoundPageKeys.leave), findsNothing);
      await page.tapOn(find.text(de.text('rally.answer.toResult')));
      expect(find.byKey(RoundPageKeys.done), findsOneWidget);
      await page.close();
    });

    testWidgets('fertig vor dem anderen Team: warten, mit Fortschritt', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2, teams: 2);
      await all.first.playAll();
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(find.text(de.text('rally.done.title')), findsOneWidget);
      expect(find.textContaining('0/3'), findsOneWidget);
      await page.close();
    });

    testWidgets('die Zeit ist um: keine Frage mehr, die letzten Antworten', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      page.phone.elapsed = const Duration(minutes: 60);
      await tester.pump(const Duration(minutes: 60, seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text(de.text('rally.last.body')), findsOneWidget);
      expect(find.byKey(RoundPageKeys.cannotReach), findsNothing);
      await page.close();
    });

    testWidgets('gehen fragt nach und sagt, was danach gilt', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.last);

      await page.tap(RoundPageKeys.leave);
      expect(find.text(de.text('rally.leave.body')), findsOneWidget);
      await page.tap(RoundPageKeys.confirm);

      expect((await all.first.look()).present, hasLength(1));
      expect(page.closed, 1);
      await page.close();
    });

    testWidgets('der Letzte beendet mit dem Gehen die Runde', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);

      await page.tap(RoundPageKeys.leave);

      expect(find.text(de.text('rally.leave.last')), findsOneWidget);
      await page.close();
    });

    testWidgets('gehen ohne Netz: die Seite bleibt und sagt warum', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.last);
      all.last.fake.isOnline = false;

      await page.tap(RoundPageKeys.leave);
      await page.tap(RoundPageKeys.confirm);

      expect(find.text(de.text('rally.failure.offline')), findsOneWidget);
      expect(page.closed, 0);
      await page.close();
    });

    testWidgets('nur wer leitet, beendet für alle', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      PagePhone page = await PagePhone.open(tester, all.last);
      expect(find.byKey(RoundPageKeys.end), findsNothing);
      await page.close();

      page = await PagePhone.open(tester, all.first);
      await page.tap(RoundPageKeys.end);
      await page.tap(RoundPageKeys.confirm);
      expect(find.byKey(RoundPageKeys.done), findsOneWidget);
      await page.close();
    });

    testWidgets('entfernt: die Seite sagt es einmal', (tester) async {
      final List<RallyPlayer> all = await game.running(2);
      final PagePhone page = await PagePhone.open(tester, all.last);
      final RoundSnapshot round = await all.first.look();
      await all.first.act(
        RemoveMember(round.members.firstWhere((m) => !m.isMe).id),
      );
      await tester.pumpAndSettle();

      expect(find.text(de.text('rally.play.removed.title')), findsOneWidget);
      await page.tapOn(find.text(de.text('common.close')));
      expect(page.closed, 1);
      expect(page.phone.round.wasRemoved, isFalse);
      await page.close();
    });

    testWidgets('eine zu alte App sagt, was zu tun ist', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      all.first.fake.failNext(const RallyUpdateRequired());
      final PagePhone page = await PagePhone.open(tester, all.first);

      expect(find.text(de.text('rally.sync.update')), findsOneWidget);
      await page.close();
    });
  });

  testWidgets('Punkte: Stationen mit Stand, eine erledigte öffnet sich', (
    tester,
  ) async {
    final List<RallyPlayer> all = await game.running(1);
    await all.first.playAll(count: 1);
    final PagePhone page = await PagePhone.open(tester, all.first);

    await page.tap(RoundPageKeys.score);
    expect(find.text('EURE STATIONEN'), findsOneWidget);
    expect(find.text(de.text('rally.score.open')), findsNWidgets(2));
    await page.tapOn(find.text('Platz 1'));

    expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
    await page.tap(RoundPageKeys.next);
    expect(find.text('Platz 2'), findsOneWidget);
    await page.close();
  });

  group('T85: Vorlesen', () {
    testWidgets('sagt Ankunft, Ergebnis und noch 5 Minuten an', (tester) async {
      final List<RallyPlayer> all = await game.running(1);
      final PagePhone page = await PagePhone.open(tester, all.first);
      List<String> live() => <String>[
        for (final SemanticsNode node
            in find.semantics
                .byPredicate(
                  (SemanticsNode node) =>
                      node.getSemanticsData().flagsCollection.isLiveRegion,
                )
                .evaluate())
          node.label,
      ];
      expect(live(), isEmpty);

      await page.reportArrival();
      expect(live(), contains(de.text('rally.play.q.arrived')));
      await page.send('Drachen1');
      expect(live(), contains(startsWith('Richtig!')));

      page.phone.elapsed = const Duration(minutes: 55, seconds: 30);
      await tester.pump(const Duration(minutes: 55, seconds: 30));
      await tester.pumpAndSettle();
      expect(live(), contains(de.text('rally.time.five')));

      page.phone.elapsed = const Duration(minutes: 56, seconds: 30);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(live(), isNot(contains(de.text('rally.time.five'))));
      await page.close();
    });
  });

  group('T84: 320 dp, Schrift 3.0, Englisch', () {
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('Weg, Frage, zweiter Versuch, Ergebnis, Punkte, $name', (
        tester,
      ) async {
        final RallyPlayer host = await game.account(
          'Maximiliane',
          languageCode: 'en',
        );
        final RallyPlayer mate = await game.account('Ben', languageCode: 'en');
        await mate.join(await game.open(host, teams: 2));
        await host.start();
        final PagePhone page = await PagePhone.open(
          tester,
          host,
          language: AppLanguage.en,
          theme: theme(),
          textScale: 3,
          size: const Size(320, 640),
          location: const PlayerLocation(access: PlayerLocationAccess.off),
        );
        Future<void> check() async {
          expect(tester.takeException(), isNull);
          await expectMeetsGuidelines(tester);
          for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
            expect(text.data ?? '', isNot(matches('[äöüßÄÖÜ]')));
          }
        }

        await check();
        await page.tap(RoundPageKeys.cannotReach);
        await check();
        await page.tap(RoundPageKeys.arrived);
        await check();
        await page.send('Camel');
        await check();
        await page.tap(RoundPageKeys.giveUp);
        await check();
        await page.tap(RoundPageKeys.score);
        await check();
        await page.close();
      });
    }
  });
}
