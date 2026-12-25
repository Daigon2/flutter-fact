/// Der Vertrag der geplanten Runde unterwegs (R17, `nv1-rallye.md` 6.11): Die
/// Leitung handelt, die Teams sehen es. Läuft gegen die Attrappe und ab R19
/// gegen die lokale Datenbank.
///
/// Die Nummern T und S stehen in `nv1-rallye-faelle.md` 2.5 und 2.11.
library;

import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';
import 'planned_game.dart';
import 'rally_game.dart';
import 'rally_world.dart';

const RoundSettings _phones = RoundSettings(
  title: 'Geburtstag',
  teamCount: 2,
  limit: Duration(minutes: 60),
);
const RoundSettings _people = RoundSettings(
  title: 'Geburtstag',
  teamCount: 2,
  naming: RoundNaming.people,
);
const PointsAdjustment _taxi = PointsAdjustment(-50, 'Mit dem Taxi gefahren');

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void plannedLeadContract(FutureOr<PlanWorld> Function() world) {
  late PlannedGame g;
  late RallyPlayer tom;

  setUp(() async {
    g = PlannedGame(await world());
    tom = await g.account('Tom');
  });

  /// Tom leitet ohne Team, je Team spielt ein Handy, das erste zuerst.
  Future<List<RallyPlayer>> running({
    int teams = 2,
    int stations = 3,
    Duration? limit = const Duration(minutes: 60),
  }) async {
    final RoundSnapshot planned = await g.openPlanned(
      tom,
      settings: RoundSettings(
        title: 'Geburtstag',
        teamCount: teams,
        limit: limit,
      ),
      stations: stations,
    );
    final List<RallyPlayer> phones = <RallyPlayer>[
      for (int no = 1; no <= teams; no++) await g.joined('Handy $no', planned),
    ];
    for (final (int i, RallyPlayer phone) in phones.indexed) {
      await phone.act(ChooseTeam(i + 1));
    }
    await tom.start();
    return phones;
  }

  Future<LeadSight> sight() async => (await tom.appointment()).planned!.lead!;

  Future<List<RoundNews>> newsOf(RallyPlayer player) async =>
      (await player.look()).planned!.news;

  group('T126, T127: was die Leitung sieht:', () {
    test('Fortschritt, nächste Station und Lebenszeichen, keine Punkte und '
        'keine Antworten', () async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll(count: 1);
      final RoundSnapshot seen = await tom.appointment();
      expect(seen.stations, isEmpty);
      expect(seen.teams.map((RoundTeam t) => t.done), <int>[1, 0]);
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[null, null]);
      final LeadSight lead = seen.planned!.lead!;
      expect(lead.stations, hasLength(3));
      expect(lead.team(1)!.open, hasLength(2));
      expect(
        lead.team(1)!.open.first,
        (await teams.first.look()).currentStation!.no,
      );
      expect(lead.team(1)!.lastSeen, isNotNull);
      expect(lead.message, isNull);
    });

    test('ein Team sieht seine Punkte, die der anderen erst im Finale, und '
        'den Blick der Leitung nie', () async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll();
      RoundSnapshot seen = await teams.last.look();
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[null, 0]);
      expect(seen.planned!.lead, isNull);
      expect((await teams.first.look()).teams.first.points, 300);
      await teams.last.playAll();
      seen = await teams.last.look();
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[null, 300]);
      await tom.act(const EndRound());
      seen = await teams.last.look();
      expect(seen.state, RoundState.finished);
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[300, 300]);
    });

    test('eine Leitung mit Team spielt und leitet zugleich', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: _phones);
      final RallyPlayer eva = await g.joined('Eva', planned);
      await tom.act(const ChooseTeam(1));
      await eva.act(const ChooseTeam(2));
      await tom.start();
      await eva.playAll(count: 2);
      final RoundSnapshot seen = await tom.look();
      expect(seen.currentStation, isNotNull);
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[0, null]);
      expect(seen.planned!.lead!.team(2)!.open, hasLength(1));
      await tom.act(const SendMessage.phrase(LeadPhrase.toFinish));
    });

    test('T127 geändert: Die Leitung darf mit ihrem Handy für ein Team '
        'einspringen, sie hat ja nichts gesehen', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(MoveMember((await teams.first.look()).me.id, null));
      await tom.act(const ChooseTeam(1));
      expect((await tom.look()).myTeam, 1);
      expect((await tom.look()).planned!.lead, isNotNull);
    });

    test('T134: Wann ein Team zuletzt da war', () async {
      final List<RallyPlayer> teams = await running();
      await g.pass(const Duration(minutes: 19));
      await teams.last.look();
      LeadSight lead = await sight();
      DateTime now = (await tom.appointment()).serverNow;
      expect(lead.team(1)!.isSilentAt(now), isFalse);
      await g.pass(const Duration(minutes: 1));
      lead = await sight();
      now = (await tom.appointment()).serverNow;
      expect(lead.team(1)!.isSilentAt(now), isTrue);
      expect(lead.team(2)!.isSilentAt(now), isFalse);
      await teams.first.look();
      expect((await sight()).team(1)!.isSilentAt(now), isFalse);
    });

    test('ohne Handy gibt es kein letztes Zeichen', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(MoveMember((await teams.first.look()).me.id, null));
      expect((await sight()).team(1)!.lastSeen, isNull);
    });

    test('wer zuhört, erfährt auch ein Lebenszeichen', () async {
      final List<RallyPlayer> teams = await running();
      final List<DateTime?> seen = <DateTime?>[];
      final StreamSubscription<RoundUpdate> watching = tom.phone
          .watch(tom.round)
          .listen(
            (RoundUpdate update) =>
                seen.add(update.snapshot!.planned!.lead!.team(1)!.lastSeen),
          );
      addTearDown(watching.cancel);
      await pumpEventQueue();
      await g.pass(const Duration(minutes: 5));
      await teams.first.look();
      await pumpEventQueue();
      expect(seen.last!.difference(seen.first!).inMinutes, 5);
    });
  });

  group('eine Nachricht:', () {
    test('jedes Team liest sie, auch später, und die Leitung sieht, welches '
        'sie gelesen hat', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SendMessage.phrase(LeadPhrase.toFinish));
      final LeadMessage first =
          (await newsOf(teams.first)).single as LeadMessage;
      expect(first.phrase, LeadPhrase.toFinish);
      expect(first.text, isNull);
      expect((await sight()).message!.readBy, isEmpty);

      expect(
        (await teams.first.act(ReadNews(first.no))).outcome,
        isA<Applied>(),
      );
      expect(
        (await teams.first.act(ReadNews(first.no))).outcome,
        isA<Superseded>(),
      );
      expect(await newsOf(teams.first), isEmpty);
      expect(await newsOf(teams.last), hasLength(1));
      expect((await sight()).message!.readBy, <int>{1});

      await tom.act(const SendMessage.text('  Pizza   ist da  '));
      final LeadMessage second =
          (await newsOf(teams.first)).single as LeadMessage;
      expect(second.text, 'Pizza ist da');
      expect((await sight()).message!.message.no, second.no);
      expect((await sight()).message!.readBy, isEmpty);
      expect(await newsOf(teams.last), hasLength(2));
      expect(
        (await tom.appointment()).planned!.news,
        isEmpty,
        reason: 'die eigene muss niemand lesen',
      );
    });

    test('wer leitet und mitspielt, wartet nicht auf das eigene Team '
        '(P146)', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(MoveMember((await teams.last.look()).me.id, null));
      await tom.act(const ChooseTeam(2));
      Future<Set<int>> readBy() async =>
          (await tom.look()).planned!.lead!.message!.readBy;
      await tom.act(const SendMessage.text('Bis gleich'));
      expect(await readBy(), <int>{2});
      await teams.first.act(ReadNews((await newsOf(teams.first)).single.no));
      expect(await readBy(), <int>{1, 2});
    });

    test('160 Zeichen, keine verbotenen Wörter, nicht leer, höchstens '
        'fünfzig', () async {
      await running();
      for (final String text in <String>['', '  ', 'a' * 161, 'fuck off']) {
        await expectLater(
          tom.act(SendMessage.text(text)),
          throwsA(isA<TextNotAllowed>()),
          reason: text,
        );
      }
      await tom.act(SendMessage.text('ä' * 160));
      for (int i = 1; i < PlanRules.maxMessages; i++) {
        await tom.act(const SendMessage.phrase(LeadPhrase.hurryUp));
      }
      await expectLater(
        tom.act(const SendMessage.phrase(LeadPhrase.hurryUp)),
        throwsA(isA<EntryLimit>()),
      );
    });

    test('dieselbe Kennung sagt es einmal', () async {
      final List<RallyPlayer> teams = await running();
      final String operation = newOperationId();
      const RoundAction message = SendMessage.text('Bis gleich');
      await tom.act(message, operation);
      await tom.act(message, operation);
      expect(await newsOf(teams.first), hasLength(1));
      await expectLater(
        tom.act(const SendMessage.text('Bis morgen'), operation),
        throwsA(isA<OperationConflict>()),
      );
    });

    test('ein Ersatzhandy zeigt, was sein Team noch nicht gelesen hat, und '
        'nicht mehr', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SendMessage.text('Eins'));
      await teams.first.act(ReadNews((await newsOf(teams.first)).single.no));
      await tom.act(const SendMessage.text('Zwei'));
      await tom.act(MoveMember((await teams.first.look()).me.id, null));
      final RallyPlayer spare = await g.joined(
        'Ersatz',
        await tom.appointment(),
      );
      await spare.act(const ChooseTeam(1));
      expect(
        (await newsOf(spare)).map((RoundNews n) => (n as LeadMessage).text),
        <String>['Zwei'],
      );
    });

    test('am Ende ist nichts mehr zu lesen', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SendMessage.text('Eins'));
      await tom.act(const StartReveal());
      expect(await newsOf(teams.first), isEmpty);
    });
  });

  group('verlängern (J243):', () {
    test('zweimal um 15 Minuten, und jedes Team erfährt das neue '
        'Ende', () async {
      final List<RallyPlayer> teams = await running();
      final DateTime before = (await teams.first.look()).endsAt!;
      await tom.act(const ExtendTime(1));
      final RoundSnapshot seen = await teams.first.look();
      expect(seen.endsAt, before.add(const Duration(minutes: 15)));
      expect((seen.planned!.news.single as TimeExtended).endsAt, seen.endsAt);
      expect((await sight()).extensions, 1);
      await tom.act(const ExtendTime(2));
      await expectLater(
        tom.act(const ExtendTime(3)),
        throwsA(isA<RoundRequestRejected>()),
      );
      await g.pass(const Duration(minutes: 90));
      expect((await teams.first.look()).state, RoundState.running);
      await g.pass(RoundRules.overtime + const Duration(seconds: 1));
      expect((await teams.first.look()).closedBecause, RoundClosing.timeUp);
    });

    test('zwei Leitungen zugleich verlängern einmal', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(AppointLead((await teams.first.look()).me.id));
      await tom.act(const ExtendTime(1));
      expect(
        (await teams.first.act(const ExtendTime(1))).outcome,
        isA<Superseded>(),
      );
      expect((await sight()).extensions, 1);
    });

    test('auch in der letzten Minute nach dem Ende, ohne Zeitlimit '
        'nie', () async {
      List<RallyPlayer> teams = await running();
      await g.pass(const Duration(minutes: 60, seconds: 30));
      await tom.act(const ExtendTime(1));
      await g.pass(const Duration(minutes: 5));
      expect((await teams.first.look()).state, RoundState.running);

      teams = await running(limit: null);
      await expectLater(
        tom.act(const ExtendTime(1)),
        throwsA(isA<RoundRequestRejected>()),
      );
    });
  });

  group('eine Station schließen:', () {
    test('T129: Punkte weg, wer davor steht, geht weiter, und eine wartende '
        'Antwort sagt warum', () async {
      final List<RallyPlayer> teams = await running(teams: 3, stations: 6);
      // Team 1 hat sie, Team 2 steht davor, Team 3 hat sie noch vor sich.
      final int shut = (await teams.first.look()).stations.first.no;
      await teams.first.playAll(count: 1);
      while ((await teams[1].look()).currentStation!.no != shut) {
        await teams[1].playAll(count: 1);
      }
      await teams[1].arrive(shut);
      final int done = (await teams[1].look()).teams[1].done;

      final RoundReply reply = await tom.act(CloseStation(shut));
      expect(reply.outcome, isA<Applied>());
      final LeadSight lead = reply.snapshot!.planned!.lead!;
      expect(lead.station(shut)!.isClosed, isTrue);
      expect(lead.teams.where((LeadTeam t) => t.open.contains(shut)), isEmpty);

      final RoundSnapshot first = await teams.first.look();
      expect(first.stations.first.state, StationState.closed);
      expect(first.stations.first.points, 0);
      expect(first.teams.first.points, 0);
      expect(first.teams.first.done, 0);
      expect(first.teams.first.total, 5);
      expect(first.stationCount, 5);
      final StationWasClosed news =
          first.planned!.news.single as StationWasClosed;
      expect((news.station, news.place), (shut, first.stations.first.place));

      final RoundSnapshot second = await teams[1].look();
      expect(second.currentStation!.no, isNot(shut));
      expect(second.teams[1].done, done);

      for (final RoundAction late in <RoundAction>[
        ReportArrival(shut, ArrivalKind.located),
        teams.last.answerOf(shut),
        SkipStation(shut),
      ]) {
        expect((await teams.last.act(late)).outcome, isA<StationClosed>());
      }
      expect((await tom.act(CloseStation(shut))).outcome, isA<Superseded>());
    });

    test('wer ohne Netz an ihr vorbei weitergegangen ist, bleibt nicht '
        'hängen', () async {
      final RallyPlayer eva = (await running(stations: 4)).first;
      final List<int> order = <int>[
        for (final RoundStation s in (await eva.look()).stations) s.no,
      ];
      await eva.arrive(order[0]);
      await tom.act(CloseStation(order[1]));
      // Aus der Reihe: erst die geschlossene, dann die danach.
      await eva.arrive(order[1]);
      await eva.answer(order[1]);
      expect((await eva.arrive(order[2])).outcome, isA<Applied>());
      final RoundSnapshot seen = await eva.look();
      expect(seen.stations.first.state, StationState.skipped);
      expect(seen.currentStation!.no, order[2]);
    });

    test('T130: Ist danach kein Team mehr unterwegs, ist die Rallye zu '
        'Ende', () async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll(count: 2);
      await teams.last.playAll(count: 1);
      final List<int> left = <int>[
        for (final int no in <int>[1, 2, 3])
          if ((await sight()).teams.any((LeadTeam t) => t.open.contains(no)))
            no,
      ];
      for (final int no in left.skip(1)) {
        expect((await sight()).wouldEnd(no), isFalse);
        await tom.act(CloseStation(no));
        expect((await teams.first.look()).state, RoundState.running);
      }
      expect((await sight()).wouldEnd(left.first), isTrue);
      await tom.act(CloseStation(left.first));
      expect(
        (await teams.first.look()).closedBecause,
        RoundClosing.everyoneFinished,
      );
    });

    test('es gibt sie, sie zählt weiter für die Coins, und den freien '
        'Auslasser verbraucht sie nicht', () async {
      final List<RallyPlayer> teams = await running(stations: 5);
      await expectLater(
        tom.act(const CloseStation(6)),
        throwsA(isA<RoundRequestRejected>()),
      );
      final List<int> order = <int>[
        for (final RoundStation s in (await teams.first.look()).stations) s.no,
      ];
      await g.pass(const Duration(minutes: 20));
      await teams.first.playAll(count: 3);
      await tom.act(CloseStation(order[0]));
      await teams.first.skip(order[3]);
      await tom.act(CloseStation(order[4]));
      await teams.last.playAll();
      await tom.act(const EndRound());
      final RoundSnapshot over = await teams.first.look();
      expect(over.state, RoundState.finished);
      expect(over.reward, isA<RewardWaiting>(), reason: 'drei beantwortet');
      final RoundRank mine = over.ranking.firstWhere(
        (RoundRank r) => r.team == 1,
      );
      expect(mine.speedRefused, isNull);
      expect(mine.points.answers, 200);
    });
  });

  group('Punkte ändern:', () {
    for (final PlannedCase c in plannedCases) {
      test('T131: ${c.no}, ${c.title}', () => _playPlanned(g, tom, c));
    }

    test('T132: dieselbe Kennung bucht einmal, zwei buchen zweimal', () async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll(count: 2);
      final String operation = newOperationId();
      const RoundAction action = AdjustPoints(1, _taxi);
      await tom.act(action, operation);
      await tom.act(action, operation);
      expect((await teams.first.look()).teams.first.points, 150);
      await tom.act(action);
      expect((await teams.first.look()).teams.first.points, 100);
      expect((await sight()).team(1)!.adjustments, <PointsAdjustment>[
        _taxi,
        _taxi,
      ]);
    });

    test('das Team erfährt es sofort mit Grund, die anderen erst in der '
        'Auswertung', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const AdjustPoints(1, _taxi));
      final PointsAdjusted news =
          (await newsOf(teams.first)).single as PointsAdjusted;
      expect((news.team, news.adjustment), (1, _taxi));
      expect(await newsOf(teams.last), isEmpty);
      await tom.closeRally();
      final RoundSnapshot over = await teams.last.look();
      expect(
        over.ranking.firstWhere((RoundRank r) => r.team == 1).adjustments,
        <PointsAdjustment>[_taxi],
      );
    });

    test('1 bis 500 mit einem Grund, höchstens hundert, und nur solange '
        'gespielt wird', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: _phones);
      await expectLater(
        tom.act(const AdjustPoints(1, _taxi)),
        throwsA(isA<NotStarted>()),
      );
      expect(planned.planned!.lead, isNull);
      final List<RallyPlayer> teams = await running();
      for (final int points in <int>[0, 501, -501]) {
        await expectLater(
          tom.act(AdjustPoints(1, PointsAdjustment(points, 'Grund'))),
          throwsA(isA<RoundRequestRejected>()),
        );
      }
      for (final String reason in <String>['', 'a' * 81, 'fuck']) {
        await expectLater(
          tom.act(AdjustPoints(1, PointsAdjustment(5, reason))),
          throwsA(isA<TextNotAllowed>()),
          reason: reason,
        );
      }
      await expectLater(
        tom.act(const AdjustPoints(3, _taxi)),
        throwsA(isA<RoundRequestRejected>()),
      );
      for (int i = 0; i < PlanRules.maxAdjustments; i++) {
        await tom.act(const AdjustPoints(2, PointsAdjustment(1, 'Nett')));
      }
      await expectLater(
        tom.act(const AdjustPoints(1, _taxi)),
        throwsA(isA<EntryLimit>()),
      );
      await tom.closeRally();
      expect((await teams.first.look()).state, RoundState.finished);
      for (final RoundAction late in <RoundAction>[
        const AdjustPoints(1, _taxi),
        const SetExcluded(1, isExcluded: true),
      ]) {
        await expectLater(tom.act(late), throwsA(isA<ResultIsFinal>()));
      }
    });
  });

  group('T133, außer Wertung:', () {
    test('das Team spielt weiter, weiß es und bekommt seine Coins', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SetExcluded(1, isExcluded: true));
      expect(
        (await tom.act(const SetExcluded(1, isExcluded: true))).outcome,
        isA<Superseded>(),
      );
      final ScoringChanged news =
          (await newsOf(teams.first)).single as ScoringChanged;
      expect((news.team, news.isExcluded), (1, true));
      expect(await newsOf(teams.last), isEmpty);
      expect((await sight()).team(1)!.isExcluded, isTrue);

      await g.pass(const Duration(minutes: 20));
      await teams.last.playAll();
      await teams.first.playAll();
      await tom.act(const EndRound());
      final RoundSnapshot over = await teams.first.look();
      final RoundRank mine = over.ranking.last;
      expect((mine.team, mine.isExcluded, mine.rank), (1, true, null));
      expect(over.reward, isA<RewardWaiting>());
      await teams.first.act(const ClaimReward());
      expect((await teams.first.look()).reward, isA<RewardPaid>());
    });

    test('auch das einzige andere Team behält seinen Platz', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const SetExcluded(1, isExcluded: true));
      await tom.closeRally();
      final RoundSnapshot over = await teams.last.look();
      expect(over.ranking.first.team, 2);
      expect(over.ranking.first.rank, 1);
    });
  });

  group('T128, weitere Leitungen:', () {
    test('drei mit Konto, und die erste setzt niemand ab', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: _people);
      final List<RallyPlayer> others = <RallyPlayer>[
        for (final String name in <String>['Ben', 'Clara', 'Dana'])
          await g.joined(name, planned),
      ];
      final RallyPlayer guest = await g.guest('Gast');
      await guest.join(planned);
      Future<MemberId> idOf(RallyPlayer player) async =>
          (await player.appointment()).me.id;
      final RallyPlayer ben = others[0];
      final RallyPlayer clara = others[1];

      await expectLater(
        ben.act(AppointLead(await idOf(ben))),
        throwsA(isA<LeadRequired>()),
      );
      await tom.act(AppointLead(await idOf(ben)));
      expect(
        (await tom.act(AppointLead(await idOf(ben)))).outcome,
        isA<Superseded>(),
      );
      await ben.act(AppointLead(await idOf(clara)));
      await expectLater(
        tom.act(AppointLead(await idOf(others[2]))),
        throwsA(isA<LeadLimit>()),
      );
      await expectLater(
        tom.act(AppointLead(await idOf(guest))),
        throwsA(isA<LeadNeedsAccount>()),
      );
      final MemberId first = await idOf(tom);
      for (final RoundAction wrong in <RoundAction>[
        DismissLead(first),
        RemoveMember(first),
      ]) {
        await expectLater(ben.act(wrong), throwsA(isA<RoundRequestRejected>()));
      }
      final RoundSnapshot seen = await tom.appointment();
      expect(
        <String?>[
          for (final RoundMember m in seen.present)
            if (m.isLead) m.name,
        ],
        <String>['Tom', 'Ben', 'Clara'],
      );
      expect(seen.me.isHost, isTrue);
      expect(seen.named('Ben').isHost, isFalse);

      // Absetzen geht, und jeder darf selbst aufhören.
      await tom.act(DismissLead(await idOf(clara)));
      await ben.act(DismissLead(await idOf(ben)));
      await expectLater(
        ben.act(const RenewCode()),
        throwsA(isA<LeadRequired>()),
      );
    });

    test('J294: Fällt die erste aus, startet die Vertretung, und die '
        'Gästeliste bleibt', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: _people,
        guests: <String>['Ben', 'Mia'],
      );
      final RallyPlayer ben = await g.joined('Ben', planned);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await tom.act(AppointLead((await ben.appointment()).me.id));
      expect((await ben.appointment()).planned!.guests, hasLength(2));
      expect((await mia.appointment()).planned!.guests, isEmpty);
      await tom.leave();
      final RoundSnapshot heired = await ben.appointment();
      expect(heired.me.isHost, isTrue);
      expect(heired.planned!.guests, hasLength(2));
      await ben.start();
      expect(
        (await ben.look()).myTeam,
        isNotNull,
        reason: 'wer mitspielen wollte, spielt mit',
      );
    });

    test('eine weitere Leitung mit eigenem Handy spielt mit wie '
        'zuvor', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: _people);
      final RallyPlayer ben = await g.joined('Ben', planned);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await tom.act(AppointLead((await ben.appointment()).me.id));
      await ben.start();
      expect((await ben.look()).myTeam, isNotNull);
      expect((await mia.look()).myTeam, isNotNull);
      expect((await tom.appointment()).me.team, isNull);
      await ben.act(const SendMessage.text('Los'));
      expect(
        (await tom.appointment()).planned!.news.single.by,
        (await ben.look()).me.id,
        reason: 'die andere Leitung liest es auch',
      );
    });

    test('entfernt ist man auch keine Leitung mehr', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: _people);
      final RallyPlayer ben = await g.joined('Ben', planned);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await tom.act(AppointLead((await ben.appointment()).me.id));
      await tom.act(RemoveMember((await ben.appointment()).me.id));
      await expectLater(
        ben.act(const RenewCode()),
        throwsA(isA<RemovedFromRound>()),
      );
      expect(
        (await mia.appointment()).members.where((RoundMember m) => m.isLead),
        hasLength(1),
      );
    });

    test('wie viele Verabredungen man selbst anlegt, hängt nicht daran, wo '
        'man aushilft', () async {
      final RallyPlayer ben = await g.account('Ben');
      for (int i = 0; i < PlanRules.maxAppointments; i++) {
        final RoundSnapshot planned = await g.openPlanned(
          tom,
          settings: _people,
        );
        await ben.join(planned);
        await tom.act(AppointLead((await ben.appointment()).me.id));
        await g.pass(RoundRules.openWindow);
      }
      await g.openPlanned(ben, settings: _people);
    });
  });

  test('nur die Leitung darf, und nur zur richtigen Zeit', () async {
    final List<RallyPlayer> teams = await running();
    final MemberId other = (await teams.last.look()).me.id;
    final List<RoundAction> all = <RoundAction>[
      const SendMessage.phrase(LeadPhrase.takeBreak),
      const ExtendTime(1),
      const CloseStation(1),
      const AdjustPoints(1, _taxi),
      const SetExcluded(1, isExcluded: true),
      AppointLead(other),
      DismissLead(other),
    ];
    for (final RoundAction action in <RoundAction>[
      ...all,
      const EraseRound(),
    ]) {
      await expectLater(
        teams.first.act(action),
        throwsA(isA<LeadRequired>()),
        reason: '$action',
      );
    }
    await expectLater(
      tom.act(const EraseRound()),
      throwsA(isA<AlreadyRunning>()),
    );
    await g.openPlanned(tom, settings: _phones);
    for (final RoundAction action in all.take(5)) {
      await expectLater(
        tom.act(action),
        throwsA(isA<NotStarted>()),
        reason: '$action',
      );
    }
  });

  test('T148: gelöscht ist sie für alle weg, und keine Coins gehen '
      'verloren', () async {
    final List<RallyPlayer> teams = await running();
    await g.pass(const Duration(minutes: 20));
    await teams.first.playAll();
    await teams.last.playAll();
    await tom.act(const EndRound());
    expect((await teams.first.look()).reward, isA<RewardWaiting>());
    final String operation = newOperationId();
    final RoundReply gone = await tom.act(const EraseRound(), operation);
    expect(gone.outcome, isA<Applied>());
    expect(gone.snapshot, isNull);
    expect(
      (await tom.act(const EraseRound(), operation)).outcome,
      isA<Applied>(),
      reason: 'die Antwort kann verloren gegangen sein',
    );
    expect(await teams.first.phone.current(), isNull);
    await expectLater(
      teams.first.act(const ClaimReward()),
      throwsA(isA<RoundNotFound>()),
    );

    // Der Bonus von heute ist gebucht, also gibt es ihn nicht noch einmal.
    final List<RallyPlayer> again = <RallyPlayer>[
      teams.first,
      await g.account('Neu'),
    ];
    final RoundSnapshot opened = await g.open(again.first);
    await again.last.join(opened);
    await again.first.start();
    await again.first.playAll();
    expect(
      ((await again.first.look()).reward! as RewardRefused).reason,
      RewardRefusal.alreadyToday,
    );
  });
}

/// Spielt S24 bis S29: jeder Schritt zu seiner Minute, die Leitung greift kurz
/// vor dem letzten ein.
Future<void> _playPlanned(PlannedGame g, RallyPlayer tom, PlannedCase c) async {
  final RoundSnapshot planned = await g.openPlan(
    tom,
    await g.plan(
      tom,
      stations: PlannedCase.stationCount,
      legMeters: PlannedCase.legMeters,
    ),
    RoundSettings(title: 'Geburtstag', teamCount: PlannedCase.steps.length),
  );
  final List<RallyPlayer> teams = <RallyPlayer>[
    for (int no = 1; no <= PlannedCase.steps.length; no++)
      await g.joined('Handy $no', planned),
  ];
  for (final (int i, RallyPlayer phone) in teams.indexed) {
    await phone.act(ChooseTeam(i + 1));
  }
  await tom.start();
  final List<({Duration at, int team, int step})> events =
      <({Duration at, int team, int step})>[
        for (final (int t, List<({Duration at, StationDeed deed})> steps)
            in PlannedCase.steps.indexed)
          for (int s = 0; s < steps.length; s++)
            (at: steps[s].at, team: t, step: s),
      ]..sort((a, b) => a.at.compareTo(b.at));
  Duration passed = Duration.zero;
  for (final (:Duration at, :int team, :int step) in events) {
    if (identical(events.last.at, at)) {
      for (final LeadDeed deed in c.deeds) {
        await tom.act(switch (deed.deed) {
          'adjust' => AdjustPoints(
            deed.team,
            PointsAdjustment(deed.points, 'Grund'),
          ),
          'exclude' => SetExcluded(deed.team, isExcluded: true),
          'readmit' => SetExcluded(deed.team, isExcluded: false),
          _ => CloseStation(deed.station),
        });
      }
    }
    await g.pass(at - passed);
    passed = at;
    final RallyPlayer player = teams[team];
    final int no = (await player.look()).stations[step].no;
    final bool isRight =
        PlannedCase.steps[team][step].deed == StationDeed.right;
    await player.arrive(no);
    await player.answer(no, right: isRight);
    if (!isRight) {
      await player.answer(no, attempt: 2, right: false);
    }
  }
  await tom.act(const EndRound());
  final RoundSnapshot round = await teams.last.look();
  expect(round.state, RoundState.finished);
  for (final (int t, row) in c.expected.indexed) {
    final RoundRank rank = round.ranking.singleWhere(
      (RoundRank r) => r.team == t + 1,
    );
    expect(
      (rank.points.answers, rank.points.speed, rank.points.total, rank.rank),
      (row.answers, row.speed, row.total, row.rank),
      reason: 'Team ${t + 1}',
    );
  }
}
