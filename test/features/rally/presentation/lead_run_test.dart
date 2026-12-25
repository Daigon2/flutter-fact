/// Unterwegs leiten (R17, `nv1-rallye.md` 6.11): was die Spielleitung sieht und
/// tut, und was bei den Teams ankommt.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/presentation/pages/meet_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/score_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/round_page_harness.dart';
import '../support/setup_phone.dart';

void main() {
  late PlannedGame game;
  late RallyPlayer tom;
  late RoundSnapshot round;
  setUp(() async {
    game = PlannedGame(InMemoryRallyWorld());
    tom = await game.account('Tom');
  });

  /// Tom leitet, je Team ein Handy. Mit [plays] spielt sein eigenes für das
  /// erste Team.
  Future<List<RallyPlayer>> running({
    int teams = 2,
    int stations = 3,
    Duration? limit = const Duration(minutes: 60),
    bool plays = false,
    List<String> guests = const <String>[],
  }) async {
    round = await game.openPlanned(
      tom,
      settings: RoundSettings(
        title: 'Lauras Geburtstag',
        teamCount: teams,
        limit: limit,
      ),
      stations: stations,
      guests: guests,
    );
    final List<RallyPlayer> phones = <RallyPlayer>[
      if (plays) tom,
      for (int no = plays ? 2 : 1; no <= teams; no++)
        await game.joined('Handy $no', round),
    ];
    if (guests.isNotEmpty) {
      await tom.act(const DrawTeams());
    }
    for (final (int i, RallyPlayer phone) in phones.indexed) {
      await phone.act(ChooseTeam(i + 1));
    }
    await tom.start();
    return phones;
  }

  Future<void> showLead(
    WidgetTester tester, {
    PhoneLook look = const PhoneLook(),
    Duration Function()? elapsed,
  }) => showRallyPage(
    tester,
    SetupPhone.of(tom),
    MeetPage(round: round.id, onClose: () {}, onShowRound: () {}),
    look: look,
    elapsed: elapsed,
  );

  Future<LeadSight> sight() async => (await tom.appointment()).planned!.lead!;

  Future<List<RoundNews>> newsOf(RallyPlayer player) async =>
      (await player.look()).planned!.news;

  group('die Leitung sieht', () {
    testWidgets(
      'Zeit, Fortschritt und die nächste Station, nie Punkte (J245)',
      (tester) async {
        final List<RallyPlayer> teams = await running();
        await teams.first.playAll(count: 1);
        await showLead(tester);
        expect(find.text('60 Min.'), findsOneWidget);
        expect(find.textContaining('Schluss um '), findsOneWidget);
        expect(
          find.textContaining('1 von 3 Stationen, als Nächstes '),
          findsOneWidget,
        );
        expect(find.textContaining('gerade eben'), findsNWidgets(2));
        expect(shownText(tester), isNot(matches(RegExp(r'\d+ Punkt'))));
        expect(find.byKey(LeadRunView.shortKey), findsNothing);
      },
    );

    testWidgets('T134: ein stilles Team, mit einem Rat statt einem Vorwurf', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running(limit: null);
      await game.pass(const Duration(minutes: 23));
      await teams.last.look();
      await showLead(tester);
      expect(find.text('Ohne Zeitlimit'), findsOneWidget);
      expect(find.text('Seit 23 Minuten nichts gehört'), findsOneWidget);
      await tapRound(tester, find.byKey(LeadRunView.teamKey(1)));
      expect(find.textContaining('kann ohne Netz weiterspielen'), findsOne);
    });

    testWidgets('ohne eigenes Netz hält sie niemanden für still', (
      tester,
    ) async {
      Duration passed = Duration.zero;
      await running();
      await showLead(tester, elapsed: () => passed);
      tom.fake.isOnline = false;
      await tester.pump(const Duration(seconds: 1));
      passed = const Duration(minutes: 30);
      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      // Die Uhr läuft weiter, die Teams kommen vom letzten Stand.
      expect(find.text('30 Min.'), findsOneWidget);
      expect(find.textContaining('nichts gehört'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 11));
    });

    testWidgets('wem die Zeit nicht reicht, und was dagegen hilft', (
      tester,
    ) async {
      await running(limit: const Duration(minutes: 30), stations: 6);
      await game.pass(const Duration(minutes: 20));
      await showLead(tester);
      expect(find.text('Das wird knapp'), findsOneWidget);
      await tapRound(tester, find.byKey(LeadRunView.shortKey));
      expect(find.text('Noch 10 Minuten'), findsOneWidget);
      expect(find.byKey(LeadRunSheet.extendKey), findsOneWidget);
    });
  });

  group('eine Nachricht', () {
    testWidgets('ein fertiger Satz geht mit einem Tipp hinaus, und man sieht, '
        'wer ihn gelesen hat', (tester) async {
      final List<RallyPlayer> teams = await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.messageKey));
      await tapRound(
        tester,
        find.byKey(LeadRunSheet.phraseKey(LeadPhrase.toFinish)),
      );
      expect(find.byType(LeadRunSheet), findsNothing);
      expect(find.text('„Kommt jetzt bitte zum Ziel“'), findsOneWidget);
      expect(find.textContaining('Noch hat es kein Team'), findsOneWidget);

      await teams.first.act(const ReadNews(1));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gelesen: 1 von 2 Teams.'), findsOneWidget);
      await teams.last.act(const ReadNews(1));
      await tester.pumpAndSettle();
      expect(find.text('Alle Teams haben es gelesen.'), findsOneWidget);
    });

    testWidgets('eigene Worte: höchstens 160 Zeichen, und nicht jedes Wort', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.messageKey));
      final Finder field = find.byKey(OwnWordsField.fieldKey);
      Future<void> write(String text) async {
        await tester.ensureVisible(field);
        await tester.enterText(field, text);
        await tester.pumpAndSettle();
      }

      await write('Wir treffen uns am Brunnen');
      await write('x' * (PlanRules.maxMessage + 1));
      // Eingefügt wird, was hineinpasst.
      expect(find.text('x' * PlanRules.maxMessage), findsOneWidget);

      await write('Du Arschloch');
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect(find.textContaining('Dieser Text geht so nicht'), findsOneWidget);
      expect(await newsOf(teams.first), isEmpty);

      // Ein eingefügter Umbruch wird ein Leerzeichen.
      await write('Wir treffen uns\nam Brunnen');
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect(
        (await newsOf(teams.first)).whereType<LeadMessage>().single.text,
        'Wir treffen uns am Brunnen',
      );
    });

    testWidgets('ohne Netz bleibt das Blatt offen und sagt, warum', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.messageKey));
      tom.fake.failNext(const RallyOffline());
      final Finder phrase = find.byKey(
        LeadRunSheet.phraseKey(LeadPhrase.hurryUp),
      );
      await tapRound(tester, phrase);
      expect(find.byType(LeadRunSheet), findsOneWidget);
      expect(await newsOf(teams.first), isEmpty);
      await tapRound(tester, phrase);
      expect(await newsOf(teams.first), hasLength(1));
    });
  });

  group('T129, T130: eine Station schließen', () {
    testWidgets('erst steht da, wen es trifft, dann ist sie zu', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll(count: 1);
      final RoundStation done = (await teams.first.look()).stations.first;
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.stationsKey));
      expect(find.text('Ein Team war schon da'), findsOneWidget);
      expect(find.text('Noch niemand war da'), findsNWidgets(2));
      await tapRound(tester, find.byKey(LeadRunSheet.stationKey(done.no)));
      expect(find.text('${done.place} schließen?'), findsOneWidget);
      expect(find.textContaining('auch für Löwen'), findsOneWidget);
      expect((await sight()).stations.any((s) => s.isClosed), isFalse);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await sight()).station(done.no)!.isClosed, isTrue);
      expect(find.text('${done.place} ist geschlossen'), findsOneWidget);
      expect(find.textContaining('0 von 2 Stationen'), findsNWidgets(2));
      expect((await teams.first.look()).teams.first.points, 0);
    });

    testWidgets('bei der letzten sagt sie, dass die Rallye damit endet', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      for (final RallyPlayer team in teams) {
        await team.playAll(count: 1);
      }
      await tom.act(const CloseStation(1));
      await tom.act(const CloseStation(2));
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.stationsKey));
      expect(find.text('Schon geschlossen'), findsNWidgets(2));
      await tapRound(tester, find.byKey(LeadRunSheet.stationKey(3)));
      expect(
        find.textContaining('das Finale beginnt'),
        (await sight()).teams.any((LeadTeam t) => t.open.isNotEmpty)
            ? findsOneWidget
            : findsNothing,
      );
    });
  });

  testWidgets('zweimal eine Viertelstunde dazu, dann ist Schluss', (
    tester,
  ) async {
    await running();
    final DateTime end = (await tom.appointment()).endsAt!;
    await showLead(tester);
    for (int i = 1; i <= PlanRules.maxExtensions; i++) {
      await tapRound(tester, find.byKey(LeadRunView.timeKey));
      await tapRound(tester, find.byKey(LeadRunSheet.extendKey));
      expect(
        (await tom.appointment()).endsAt,
        end.add(PlanRules.extension * i),
      );
    }
    expect(find.text('90 Min.'), findsOneWidget);
    await tapRound(tester, find.byKey(LeadRunView.timeKey));
    expect(find.byKey(LeadRunSheet.extendKey), findsNothing);
    expect(find.text('Zweimal verlängert, mehr geht nicht.'), findsOneWidget);
  });

  group('E-957: ein zweiter Tipp', () {
    testWidgets('auf „15 Minuten dazu“ trifft nicht die Seite darunter', (
      tester,
    ) async {
      await running(teams: 4);
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.timeKey));
      final Offset spot = tester.getCenter(find.byKey(LeadRunSheet.extendKey));
      await tester.tapAt(spot);
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(LeadRunSheet), findsNothing);
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(find.byType(LeadRunSheet), findsNothing);

      // Danach zählt er wieder, und dort liegt wirklich etwas.
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(find.byType(LeadRunSheet), findsOneWidget);
    });

    testWidgets('auf „Gelesen“ trifft nicht, was nachrückt', (tester) async {
      final RallyPlayer eva = (await running()).last;
      await tom.act(AppointLead((await tom.appointment()).phoneOf(2)!.id));
      await tom.act(const SendMessage.phrase(LeadPhrase.takeBreak));
      final PagePhone page = await PagePhone.open(tester, eva);
      await page.tap(RoundPageKeys.lead);
      final Offset spot = tester.getCenter(find.byKey(RoundNewsCard.readKey));
      await tester.tapAt(spot);
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(RoundNewsCard), findsNothing);
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(find.byType(LeadRunSheet), findsNothing);

      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(find.byType(LeadRunSheet), findsOneWidget);
      await page.close();
    });

    testWidgets('auch auf dem Handy eines Teams', (tester) async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SendMessage.phrase(LeadPhrase.takeBreak));
      final PagePhone page = await PagePhone.open(tester, teams.first);
      await tester.tap(find.byKey(RoundNewsCard.readKey));
      await tester.pump();
      expect(find.byType(RoundNewsCard), findsNothing);
      // Der ganze Inhalt steht jetzt weiter oben.
      await tester.tap(find.byKey(RoundPageKeys.score), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(StationList), findsNothing);
      await page.tap(RoundPageKeys.score);
      expect(find.byType(StationList), findsOneWidget);
      await page.close();
    });
  });

  testWidgets('E-957: das eigene Textfeld ist sofort ganz zu sehen', (
    tester,
  ) async {
    await running();
    Future<void> expectVisible(List<Key> way) async {
      for (final Key key in way) {
        await tapRound(tester, find.byKey(key));
      }
      final Rect field = tester.getRect(find.byKey(OwnWordsField.fieldKey));
      final Rect send = tester.getRect(find.byKey(LeadRunSheet.sendKey));
      expect(field.bottom, lessThanOrEqualTo(send.top));
    }

    for (final Size size in const <Size>[Size(390, 844), Size(320, 640)]) {
      await showLead(tester, look: PhoneLook(size: size));
      await expectVisible(<Key>[LeadRunView.messageKey]);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await expectVisible(<Key>[
        LeadRunView.teamKey(1),
        LeadRunSheet.pointsKey,
      ]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('T131 bis T133: ein Team', () {
    testWidgets('Punkte abziehen, mit Grund, und wieder zurücknehmen', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.teamKey(1)));
      await tapRound(tester, find.byKey(LeadRunSheet.pointsKey));
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect(find.text('Punkte für Löwen'), findsOneWidget);

      await tapRound(tester, find.byKey(PointsStepper.lessKey));
      await tapRound(tester, find.byKey(PointsStepper.lessKey));
      // Ohne Grund geht es nicht.
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect((await sight()).team(1)!.adjustments, isEmpty);
      expect(find.textContaining('Dieser Text geht so nicht'), findsNothing);
      await tapRound(tester, find.text('Mit dem Taxi gefahren'));
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect((await sight()).team(1)!.adjustments, const <PointsAdjustment>[
        PointsAdjustment(-50, 'Mit dem Taxi gefahren'),
      ]);
      expect(find.text('50 Punkte weg: Mit dem Taxi gefahren'), findsOneWidget);

      await tapRound(tester, find.byKey(AdjustmentList.undoKey(0)));
      expect(find.text('+50'), findsOneWidget);
      await tapRound(tester, find.byKey(LeadRunSheet.sendKey));
      expect(
        (await sight()).team(1)!.adjustments.last,
        const PointsAdjustment(50, 'Zurückgenommen'),
      );
      expect(await newsOf(teams.first), hasLength(2));
      expect(await newsOf(teams.last), isEmpty);
    });

    testWidgets('aus der Wertung und zurück', (tester) async {
      await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.teamKey(2)));
      await tapRound(tester, find.byKey(LeadRunSheet.excludeKey));
      expect((await sight()).team(2)!.isExcluded, isTrue);
      expect(find.text('Wieder in die Wertung nehmen'), findsOneWidget);
      await tapRound(tester, find.byKey(LeadRunSheet.excludeKey));
      expect((await sight()).team(2)!.isExcluded, isFalse);
    });

    testWidgets('ein totes Handy trennen, der Code für ein anderes liegt '
        'bereit', (tester) async {
      final List<RallyPlayer> teams = await running();
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.teamKey(1)));
      await tapRound(tester, find.byKey(LeadRunSheet.freeKey));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(find.textContaining('Kein Handy verbunden'), findsOneWidget);
      expect(await teams.first.phone.current(), isNull);
      await tapRound(tester, find.byKey(LeadRunView.moreKey));
      await tapRound(tester, find.byKey(LeadRunSheet.spareKey));
      expect(find.byType(RoundCodeCard), findsOneWidget);
    });

    testWidgets('von der Gästeliste stehen die Namen dabei', (tester) async {
      await running(guests: <String>['Mia', 'Paul', 'Lea', 'Tim']);
      final RoundGuest mia = (await tom.appointment()).planned!.guests
          .firstWhere((RoundGuest guest) => guest.name == 'Mia');
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.teamKey(mia.team!)));
      expect(find.textContaining('Mia'), findsOneWidget);
    });
  });

  group('T128: weitere Leitungen', () {
    testWidgets('schon vor dem Start ernennen und wieder absetzen', (
      tester,
    ) async {
      round = await game.openPlanned(
        tom,
        settings: const RoundSettings(
          title: 'Fest',
          teamCount: 2,
          naming: RoundNaming.people,
        ),
      );
      await game.joined('Eva', round);
      await showLead(tester);
      expect(find.text('Nur du'), findsOneWidget);
      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.leads)));
      RoundMember eva = (await tom.appointment()).named('Eva');
      final RoundMember host = (await tom.appointment()).me;
      await tapRound(tester, find.byKey(LeadsQuestion.memberKey(host)));
      expect(find.byKey(confirmRoundKey), findsNothing);
      await tapRound(tester, find.byKey(LeadsQuestion.memberKey(eva)));
      expect(find.text('Soll Eva mitleiten?'), findsOneWidget);
      await tapRound(tester, find.byKey(confirmRoundKey));
      eva = (await tom.appointment()).named('Eva');
      expect(eva.isLead, isTrue);
      expect(find.text('Leitet mit'), findsOneWidget);
      await tapRound(tester, find.byKey(LeadsQuestion.memberKey(eva)));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await tom.appointment()).named('Eva').isLead, isFalse);
    });

    testWidgets('unterwegs, und ohne Konto geht es nicht', (tester) async {
      await running();
      final RallyPlayer guest = await game.guest('Gast');
      await guest.join(await tom.appointment());
      await showLead(tester);
      await tapRound(tester, find.byKey(LeadRunView.moreKey));
      await tapRound(tester, find.byKey(LeadRunSheet.leadsKey));
      final RoundMember phone = (await tom.appointment()).phoneOf(2)!;
      await tapRound(tester, find.byKey(LeadsQuestion.memberKey(phone)));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await tom.appointment()).phoneOf(2)!.isLead, isTrue);

      final RoundMember loose = (await tom.appointment()).present.firstWhere(
        (RoundMember member) => member.team == null && !member.isMe,
      );
      await tapRound(tester, find.byKey(LeadsQuestion.memberKey(loose)));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(find.textContaining('kein Konto angemeldet'), findsOneWidget);
    });
  });

  group('T84 unterwegs:', () {
    for (final PhoneLook look in _looks) {
      testWidgets('jedes Blatt der Leitung, ${_nameOf(look)}', (tester) async {
        final List<RallyPlayer> teams = await running(
          teams: 3,
          stations: 5,
          guests: <String>['Mia', 'Paul', 'Lea', 'Tim', 'Ida', 'Emil'],
        );
        await teams.first.playAll(count: 2);
        await game.pass(const Duration(minutes: 47));
        await teams.first.look();
        await tom.act(const SendMessage.phrase(LeadPhrase.meetingPointMoved));
        await tom.act(
          const AdjustPoints(2, PointsAdjustment(-50, 'Mit dem Taxi')),
        );
        await tom.act(const SetExcluded(2, isExcluded: true));
        await tom.act(const CloseStation(5));
        await showLead(tester, look: look);
        await expectReadable(tester);
        Future<void> visit(List<Key> way) async {
          for (final Key key in way) {
            await tapRound(tester, find.byKey(key));
          }
          await expectReadable(tester);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          if (find.byType(LeadRunSheet).evaluate().isNotEmpty) {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
          expect(find.byType(LeadRunSheet), findsNothing);
        }

        await visit(<Key>[LeadRunView.messageKey]);
        await visit(<Key>[LeadRunView.stationsKey]);
        await visit(<Key>[LeadRunView.timeKey]);
        await visit(<Key>[LeadRunView.teamKey(2)]);
        await visit(<Key>[LeadRunView.teamKey(2), LeadRunSheet.pointsKey]);
        await visit(<Key>[LeadRunView.moreKey]);
        await visit(<Key>[LeadRunView.moreKey, LeadRunSheet.spareKey]);
        await visit(<Key>[LeadRunView.moreKey, LeadRunSheet.leadsKey]);

        // Die Rückfrage nennt drei Teams und steht im schmalsten Kasten.
        await tapRound(tester, find.byKey(LeadRunView.stationsKey));
        await tapRound(tester, find.byKey(LeadRunSheet.stationKey(1)));
        await expectReadable(tester);
      });
    }
  });

  testWidgets('mit einem Vorleser: jedes Team ist ein Knopf mit seinem Stand', (
    tester,
  ) async {
    await running();
    await showLead(tester);
    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsNode lions = tester.getSemantics(
      find.byKey(LeadRunView.teamKey(1)),
    );
    expect(lions, isSemantics(isButton: true, hasTapAction: true));
    final String spoken = lions.getSemanticsData().label;
    expect(spoken, startsWith('Löwen'));
    expect(spoken, contains('0 von 3 Stationen'));
    await tapRound(tester, find.byKey(LeadRunView.teamKey(1)));
    await tapRound(tester, find.byKey(LeadRunSheet.pointsKey));
    expect(
      tester.getSemantics(find.byKey(PointsStepper.moreKey)),
      isSemantics(label: '25 mehr', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  group('beim Team', () {
    testWidgets('steht alles Neue auf einer Karte und verschwindet mit einem '
        'Tipp, auch ohne Netz', (tester) async {
      final List<RallyPlayer> teams = await running();
      final RallyPlayer lions = teams.first;
      final RoundStation far = (await lions.look()).stations.last;
      await tom.act(const SendMessage.text('Treffpunkt ist der Brunnen'));
      await tom.act(const ExtendTime(1));
      await tom.act(const ExtendTime(2));
      await tom.act(CloseStation(far.no));
      await tom.act(
        const AdjustPoints(1, PointsAdjustment(50, 'Beste Verkleidung')),
      );
      await tom.act(const SetExcluded(1, isExcluded: true));
      await tom.act(const AdjustPoints(2, PointsAdjustment(-25, 'Taxi')));

      // Die App war die ganze Zeit zu.
      PagePhone page = await PagePhone.open(tester, lions);
      expect(find.text('Nachricht von Tom'), findsOneWidget);
      expect(find.text('Treffpunkt ist der Brunnen'), findsOneWidget);
      // Von zwei Verlängerungen zählt die letzte.
      expect(find.text('Ihr habt mehr Zeit'), findsOneWidget);
      expect(
        find.text('${far.place} ist geschlossen und zählt für niemanden.'),
        findsOneWidget,
      );
      expect(find.text('50 Punkte dazu'), findsOneWidget);
      expect(find.text('Ihr spielt außer Wertung'), findsOneWidget);
      expect(find.text('Taxi'), findsNothing);
      expect(find.text('0 von 2 Stationen'), findsOneWidget);

      lions.fake.isOnline = false;
      await page.tap(RoundNewsCard.readKey);
      expect(find.byType(RoundNewsCard), findsNothing);
      await page.close();
      lions.fake.isOnline = true;

      // Der Server hat es nicht mehr erfahren, also steht es wieder da.
      page = await PagePhone.open(tester, lions);
      lions.fake.isOnline = false;
      await page.tap(RoundNewsCard.readKey);
      // Diesmal kommt das Netz wieder, solange die App offen ist.
      lions.fake.isOnline = true;
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(await newsOf(lions), isEmpty);
      await page.close();
    });

    testWidgets('meldet sich, wenn während des Spielens etwas kommt', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      final PagePhone page = await PagePhone.open(tester, teams.first);
      expect(find.byType(RoundNewsCard), findsNothing);
      await tom.act(const SendMessage.phrase(LeadPhrase.takeBreak));
      await tester.pumpAndSettle();
      expect(find.text('Neues von der Spielleitung'), findsOneWidget);
      expect(find.text('Macht ruhig Pause, die Zeit reicht'), findsOneWidget);
      await page.close();
    });

    testWidgets('schließt die Leitung die Station vor ihm, geht es zur '
        'nächsten weiter, ohne ein Ergebnis zu zeigen', (tester) async {
      final List<RallyPlayer> teams = await running();
      final RallyPlayer lions = teams.first;
      final RoundSnapshot before = await lions.look();
      final PagePhone page = await PagePhone.open(tester, lions);
      await page.reportArrival();
      await tom.act(CloseStation(before.stations.first.no));
      await tester.pumpAndSettle();
      expect(find.byKey(RoundPageKeys.next), findsNothing);
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
      expect(find.text(before.stations[1].place), findsWidgets);
      await page.tap(RoundPageKeys.score);
      expect(find.text('Geschlossen'), findsOneWidget);
      expect(find.textContaining('seht ihr im Finale'), findsOneWidget);
      await page.close();
    });

    testWidgets('auch ein Ergebnis, das gerade dasteht, geht mit der Station', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      final RallyPlayer lions = teams.first;
      final RoundSnapshot before = await lions.look();
      final int no = before.stations.first.no;
      await lions.act(ReportArrival(no, ArrivalKind.located));
      final PagePhone page = await PagePhone.open(tester, lions);
      await lions.act(lions.answerOf(no));
      await tester.pumpAndSettle();
      expect(find.byKey(RoundPageKeys.next), findsOneWidget);
      await tom.act(CloseStation(no));
      await tester.pumpAndSettle();
      expect(find.byKey(RoundPageKeys.next), findsNothing);
      await page.close();
    });

    testWidgets('T129: eine Antwort ohne Netz an einer Station, die '
        'inzwischen zu ist, wird erklärt', (tester) async {
      final List<RallyPlayer> teams = await running();
      final RallyPlayer lions = teams.first;
      final RoundStation first = (await lions.look()).stations.first;
      final PagePhone page = await PagePhone.open(tester, lions);
      await page.reportArrival();
      lions.fake.isOnline = false;
      await page.send('irgendwas');
      await tom.act(CloseStation(first.no));
      lions.fake.isOnline = true;
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('${first.place} ist geschlossen. Eure Antwort'),
        findsOneWidget,
      );
      await page.close();
    });

    testWidgets('eine Leitung mit eigenem Team wechselt zwischen Spiel und '
        'Leitung', (tester) async {
      await running(plays: true);
      final PagePhone page = await PagePhone.open(tester, tom);
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
      await page.tap(RoundPageKeys.lead);
      expect(find.byType(LeadRunView), findsOneWidget);
      await page.tap(LeadRunView.messageKey);
      await page.tap(LeadRunSheet.phraseKey(LeadPhrase.hurryUp));
      expect((await sight1(tom)).message, isNotNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
      // Was man selbst schickt, muss man nicht lesen.
      expect(find.byType(RoundNewsCard), findsNothing);
      await page.close();
    });
  });

  group('das Ergebnis', () {
    testWidgets('zeigt Änderungen mit Grund und wer außer Wertung spielt', (
      tester,
    ) async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll(count: 1);
      await tom.act(
        const AdjustPoints(1, PointsAdjustment(-25, 'Mit dem Taxi gefahren')),
      );
      await tom.act(const SetExcluded(2, isExcluded: true));
      await tom.closeRally();
      final PagePhone page = await PagePhone.open(tester, teams.last);
      expect(find.text('25 Punkte weg: Mit dem Taxi gefahren'), findsOneWidget);
      expect(find.text('Außer Wertung'), findsNWidgets(2));
      expect(find.byKey(RoundPageKeys.erase), findsNothing);
      await page.close();
    });

    testWidgets('T148: die Leitung löscht die Rallye für alle', (tester) async {
      final List<RallyPlayer> teams = await running();
      await tom.closeRally();
      final PagePhone page = await PagePhone.open(tester, tom);
      // Wer nur geleitet hat, hat keine null Punkte. Die zeigt nur das
      // Siegerteam.
      expect(find.text('0 Punkte'), findsOneWidget);
      await page.tap(RoundPageKeys.erase);
      expect(find.textContaining('Die Coins bleiben'), findsOneWidget);
      expect(await teams.first.phone.current(), isNotNull);
      await page.tap(RoundPageKeys.confirm);
      expect(page.closed, 1);
      expect(await teams.first.phone.current(), isNull);
      await page.close();
    });
  });
}

/// Der Blick einer Leitung, die selbst spielt.
Future<LeadSight> sight1(RallyPlayer lead) async =>
    (await lead.look()).planned!.lead!;

const List<PhoneLook> _looks = <PhoneLook>[
  PhoneLook(),
  PhoneLook.worst,
  PhoneLook(size: Size(320, 568), textScale: 3),
  PhoneLook(size: Size(1194, 834), isDark: true),
];

String _nameOf(PhoneLook look) => <String>[
  if (look.language == AppLanguage.en) 'en' else 'de',
  if (look.isDark) 'dunkel' else 'hell',
  '${look.size.width.round()} × ${look.size.height.round()}',
  '${look.textScale}',
].join(', ');
