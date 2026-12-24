/// Der Vertrag der geplanten Runde (R16, `nv1-rallye.md` 6.10). Läuft gegen die
/// Attrappe und ab R19 gegen die lokale Datenbank.
///
/// Die Nummern T stehen in `nv1-rallye-faelle.md` 2.11.
library;

import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planned_game.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void plannedRoundContract(FutureOr<PlanWorld> Function() world) {
  late PlannedGame g;
  late RallyPlayer tom;

  setUp(() async {
    g = PlannedGame(await world());
    tom = await g.account('Tom');
  });

  const RoundSettings people = RoundSettings(
    title: 'Geburtstag',
    teamCount: 2,
    naming: RoundNaming.people,
  );
  const RoundSettings phones = RoundSettings(title: 'Geburtstag', teamCount: 2);

  group('anlegen:', () {
    test('T104, T125: nur aus dem eigenen Plan und in der Fassung, die man '
        'sieht. Danach ist die Runde vom Plan unabhängig', () async {
      final SavedPlan plan = await g.plan(tom);
      final RallyPlayer eve = await g.account('Eve');
      await expectLater(
        g.openPlan(eve, plan, phones),
        throwsA(isA<PlanNotFound>()),
      );
      final RallyPlans plans = await g.world.plans(tom.person);
      final SavedPlan changed = await plans.save(
        plan.id,
        g.planFor(g.stations, title: 'Neu'),
        newOperationId(),
        basedOn: plan.version,
      );
      await expectLater(
        g.openPlan(tom, plan, phones),
        throwsA(isA<PlanConflict>()),
      );

      final RoundSnapshot opened = await g.openPlan(tom, changed, phones);
      await plans.save(
        plan.id,
        g.planFor(g.stations.take(1).toList(), title: 'Kurz'),
        newOperationId(),
        basedOn: changed.version,
      );
      await plans.delete(plan.id, newOperationId());
      final RoundSnapshot now = await tom.appointment();
      expect(now.id, opened.id);
      expect(now.stationCount, 3);
      expect(now.planned!.settings, phones);
      expect(now.planned!.place, 'Marienplatz');
    });

    test('ein unfertiger Plan nennt seine Fehler, ein verbotener Titel und '
        'krumme Zahlen gehen nicht', () async {
      final SavedPlan empty = await g.plan(tom, stations: 0);
      await expectLater(
        g.openPlan(tom, empty, phones),
        throwsA(
          isA<PlanHasErrors>().having(
            (PlanHasErrors e) => e.issues,
            'issues',
            isNotEmpty,
          ),
        ),
      );
      final SavedPlan plan = await g.plan(tom);
      for (final String title in <String>['', '???', 'fuck', 'a' * 61]) {
        await expectLater(
          g.openPlan(tom, plan, phones.copyWith(title: title)),
          throwsA(isA<NameNotAllowed>()),
          reason: title,
        );
      }
      for (final int teams in <int>[1, 9]) {
        await expectLater(
          g.openPlan(tom, plan, phones.copyWith(teamCount: teams)),
          throwsA(isA<RoundRequestRejected>()),
        );
      }
      await expectLater(
        g.openPlan(tom, plan, phones, guests: <String>['Jana', ' jana ']),
        throwsA(isA<RoundRequestRejected>()),
      );
    });

    test('zweimal gesendet ist eine Runde, anderer Inhalt ein Fehler. '
        'Gäste ohne Konto legen keine an', () async {
      final SavedPlan plan = await g.plan(tom);
      final String operation = newOperationId();
      final RoundSnapshot first = await g.openPlan(
        tom,
        plan,
        phones,
        operation: operation,
        guests: <String>['Mia'],
      );
      final RoundSnapshot again = await g.openPlan(
        tom,
        plan,
        phones,
        operation: operation,
        guests: <String>['Mia'],
      );
      expect(again.id, first.id);
      expect(await tom.phone.appointments(), hasLength(1));
      await expectLater(
        g.openPlan(
          tom,
          plan,
          phones,
          operation: operation,
          guests: <String>['Paul'],
        ),
        throwsA(isA<OperationConflict>()),
      );
      final RallyPlayer guest = await g.guest('Gast');
      await expectLater(
        g.openPlan(guest, plan, phones),
        throwsA(isA<AccountRequired>()),
      );
    });

    test('mehr als zehn offene leitet niemand', () async {
      final SavedPlan plan = await g.plan(tom);
      for (int i = 0; i < PlanRules.maxAppointments; i++) {
        await g.openPlan(tom, plan, phones);
      }
      await expectLater(
        g.openPlan(tom, plan, phones),
        throwsA(isA<RoundLimit>()),
      );
      await tom.act(const CancelRound());
      await g.openPlan(tom, plan, phones);
    });
  });

  group('T115, T116: Verabredungen stören nicht:', () {
    test('ein Schnellstart und zwei Verabredungen gehen nebeneinander, die '
        'nächste steht zuerst', () async {
      final RoundSnapshot later = await g.openPlanned(
        tom,
        settings: phones.at(g.inDays(9)),
      );
      final RoundSnapshot open = await g.openPlanned(tom, settings: phones);
      final RoundSnapshot soon = await g.openPlanned(
        tom,
        settings: phones.at(g.inDays(2, minute: 14 * 60)),
      );
      final RoundSnapshot sooner = await g.openPlanned(
        tom,
        settings: phones.at(g.inDays(2, minute: 9 * 60)),
      );
      expect(await tom.phone.current(), isNull);
      final RoundSnapshot quick = await g.open(tom);
      expect((await tom.look()).id, quick.id);
      expect(
        (await tom.phone.appointments()).map((RoundSnapshot r) => r.id),
        <Object>[sooner.id, soon.id, later.id, open.id],
      );
    });

    test('wer gerade woanders spielt, gilt als nicht da und muss erst dort '
        'heraus', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await g.joined('Paul', planned);
      await g.joined('Lea', planned);
      final RoundSnapshot quick = await g.open(mia);
      await mia.start();

      expect((await tom.appointment()).named('Mia').isThere, isFalse);
      tom.round = planned.id;
      await tom.start();
      final RoundSnapshot running = (await mia.phone.appointments()).single;
      expect(running.state, RoundState.running);
      expect(running.isAppointment, isTrue);
      expect(running.me.team, isNull);
      expect((await mia.look()).id, quick.id);

      mia.round = planned.id;
      await expectLater(
        mia.act(const EnterRound()),
        throwsA(
          isA<AlreadyInRound>().having(
            (AlreadyInRound e) => e.round,
            'round',
            quick.id,
          ),
        ),
      );
      mia.round = quick.id;
      await mia.leave();
      mia.round = planned.id;
      await mia.act(const EnterRound());
      expect((await mia.look()).id, planned.id);
      expect((await mia.look()).me.team, isNotNull);
    });
  });

  group('mit eigenen Handys:', () {
    test('T117: vier von sechs sind da, das Los macht 2 und 2, die fünfte '
        'kommt ins kleinste', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final List<RallyPlayer> all = <RallyPlayer>[
        for (final String name in <String>['A', 'B', 'C', 'D', 'E', 'F'])
          await g.joined(name, planned),
      ];
      await g.pass(const Duration(hours: 13));
      for (final RallyPlayer player in all.take(4)) {
        await player.act(const EnterRound());
      }
      await tom.start();
      final RoundSnapshot running = (await tom.phone.appointments()).single;
      expect(running.teamSizes, <int, int>{1: 2, 2: 2});
      expect(running.named('E').team, isNull);
      expect(running.me.team, isNull, reason: 'die Leitung spielt nicht mit');

      await all[0].leave();
      final RoundReply entered = await all[4].act(const EnterRound());
      expect(entered.snapshot!.teamSizes, <int, int>{1: 2, 2: 2});
    });

    test('T118: von Hand Gesetztes bleibt, wer kein Team hat, kommt ins '
        'kleinste, und weniger Teams machen Leute frei', () async {
      for (final TeamAssignment assignment in TeamAssignment.values) {
        final RoundSnapshot planned = await g.openPlanned(
          tom,
          settings: people.copyWith(teamCount: 3, assignment: assignment),
        );
        final RallyPlayer mia = await g.joined('Mia', planned);
        final RallyPlayer paul = await g.joined('Paul', planned);
        final RallyPlayer lea = await g.joined('Lea', planned);
        final RallyPlayer ben = await g.joined('Ben', planned);
        final RoundSnapshot before = await tom.appointment();
        await tom.act(MoveMember(before.named('Mia').id, 1));
        await tom.act(MoveMember(before.named('Paul').id, 1));
        await tom.act(MoveMember(before.named('Lea').id, 3));
        await tom.act(ChangeSettings(before.planned!.settings.with2Teams));
        final RoundSnapshot fewer = await tom.appointment();
        expect(fewer.teamCount, 2);
        expect(fewer.named('Lea').team, isNull);
        expect(fewer.named('Mia').team, 1);

        await tom.start();
        expect((await mia.look()).me.team, 1);
        expect((await paul.look()).me.team, 1);
        expect((await lea.look()).me.team, 2);
        expect((await ben.look()).me.team, 2);
        await tom.closeRally();
        g = PlannedGame(await world());
        tom = await g.account('Tom');
      }
    });

    test('nur bei „selbst wählen“ sucht man sich sein Team aus', () async {
      final RoundSnapshot drawn = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', drawn);
      await expectLater(
        mia.act(const ChooseTeam(2)),
        throwsA(isA<RoundRequestRejected>()),
      );
      await tom.act(
        ChangeSettings(people.copyWith(assignment: TeamAssignment.choose)),
      );
      final RoundReply chosen = await mia.act(const ChooseTeam(2));
      expect(chosen.snapshot!.me.team, 2);
      expect(chosen.snapshot!.planned!.canChooseTeam, isTrue);
    });

    test('die Leitung bekommt nur ein Team, wenn sie mitspielt', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await expectLater(tom.start(), throwsA(isA<TeamEmpty>()));
      await expectLater(
        mia.act(const SetLeadPlays(plays: true)),
        throwsA(isA<LeadRequired>()),
      );
      await tom.act(const SetLeadPlays(plays: true));
      await tom.start();
      expect((await tom.look()).me.team, isNotNull);
    });

    test('T119: ein genauer Name verdrängt einen ähnlichen', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: people,
        guests: <String>['Jane'],
      );
      await tom.act(const PlaceGuest('Jane', 2));
      final RallyPlayer jana = await g.joined('Jana', planned);
      expect((await jana.appointment()).me.team, 2);
      final RallyPlayer jane = await g.joined('Jane', planned);
      expect((await jane.appointment()).me.team, 2);
      expect((await jana.appointment()).me.team, isNull);
      expect((await tom.appointment()).present, hasLength(3));
    });

    test('T120: wer gemeint ist. Die Liste sieht nur die Leitung', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: people,
        guests: <String>['Lisa Müller', 'Lisa Maier', 'Tom B', 'Ann'],
      );
      Future<List<String>> matched() async => <String>[
        for (final RoundGuest guest
            in (await tom.appointment()).planned!.guests)
          if (guest.hasJoined) guest.name,
      ];
      final RallyPlayer lisa = await g.joined('Lisa', planned);
      expect(await matched(), isEmpty);
      await g.joined('Anx', planned);
      expect(await matched(), isEmpty, reason: 'zu kurz für einen Tippfehler');
      await g.joined('lisa  MULLER', planned);
      expect(await matched(), <String>['Lisa Müller']);
      await g.joined('Lisa Maierr', planned);
      expect(await matched(), <String>['Lisa Müller', 'Lisa Maier']);

      final RoundSnapshot seen = await lisa.appointment();
      expect(seen.planned!.guests, isEmpty);
      expect(seen.present.map((RoundMember m) => m.name), <String>[
        'Tom',
        'Lisa',
        'Anx',
        'lisa MULLER',
        'Lisa Maierr',
      ]);
    });

    test('T121: nur von der Liste. Falsche und vergebene Namen zählen wie '
        'falsche Codes', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: people.copyWith(onlyGuests: true),
        guests: <String>['Mia', 'Paul'],
      );
      await g.joined('Mia', planned);
      final RallyPlayer eve = await g.account('Eve');
      for (int i = 0; i < RoundRules.maxWrongCodes; i++) {
        await expectLater(
          eve.join(planned, as: i.isEven ? 'Eve' : 'Mia'),
          throwsA(isA<NotOnGuestList>()),
        );
      }
      await expectLater(
        eve.join(planned, as: 'Paul'),
        throwsA(isA<TooManyAttempts>()),
      );
    });

    test('wer entfernt wird, gibt seinen Eintrag frei und kommt nicht '
        'wieder', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: people,
        guests: <String>['Mia'],
      );
      final RallyPlayer mia = await g.joined('Mia', planned);
      final RoundSnapshot seen = await tom.appointment();
      await tom.act(RemoveMember(seen.named('Mia').id));
      expect(
        (await tom.appointment()).planned!.guests.single.hasJoined,
        isFalse,
      );
      await expectLater(mia.join(planned), throwsA(isA<RemovedFromRound>()));
      await g.joined('Mia', planned);
      expect(
        (await tom.appointment()).planned!.guests.single.hasJoined,
        isTrue,
      );
    });

    test('die Leitung hakt von Hand ab, und wer öffnet, ist wieder '
        'da', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', planned);
      final RoundSnapshot seen = await tom.appointment();
      await tom.act(MarkMember(seen.named('Mia').id, isThere: false));
      expect((await tom.appointment()).named('Mia').isThere, isFalse);
      await mia.act(const EnterRound());
      expect((await tom.appointment()).named('Mia').isThere, isTrue);
      await g.pass(const Duration(hours: 13));
      expect((await tom.appointment()).named('Mia').isThere, isFalse);
      await tom.act(MarkMember(seen.named('Mia').id, isThere: true));
      expect((await tom.appointment()).named('Mia').isThere, isTrue);
    });
  });

  group('ein Handy je Team:', () {
    const List<String> names = <String>['Mia', 'Paul', 'Lea', 'Ben', 'Aylin'];

    test('T144: jedes Team hat genau ein Handy, und kein Handy hat einen '
        'Namen', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: phones);
      final RallyPlayer first = await g.joined('Mia', planned);
      final RallyPlayer second = await g.joined('Paul', planned);
      await first.act(const ChooseTeam(1));
      await expectLater(
        second.act(const ChooseTeam(1)),
        throwsA(
          isA<TeamTaken>().having(
            (TeamTaken e) => e.isSilent,
            'isSilent',
            false,
          ),
        ),
      );
      await second.act(const ChooseTeam(2));
      await tom.start();
      for (final RoundSnapshot seen in <RoundSnapshot>[
        await first.look(),
        await second.look(),
        (await tom.phone.appointments()).single,
      ]) {
        expect(
          <String?>[
            for (final RoundMember m in seen.members)
              if (!m.isLead) m.name,
          ],
          <String?>[null, null],
        );
      }
      await first.playAll();
      await second.playAll();
      expect((await first.look()).state, RoundState.revealing);
    });

    test('streichen, losen, zurückholen. Jedes Handy sieht nur die Namen '
        'seines Teams', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: phones,
        guests: names,
      );
      final RallyPlayer phone = await g.joined('egal', planned);
      expect((await phone.appointment()).planned!.canChooseTeam, isFalse);
      await expectLater(
        phone.act(const ChooseTeam(1)),
        throwsA(isA<RoundRequestRejected>()),
        reason: 'noch nicht gelost',
      );
      await tom.act(const MarkGuest('Aylin', isThere: false));
      await tom.act(const DrawTeams());
      PlannedRound seen = (await tom.appointment()).planned!;
      expect(seen.guestsOf(1), hasLength(2));
      expect(seen.guestsOf(2), hasLength(2));
      expect(seen.guestsOf(null).single.name, 'Aylin');

      final RoundReply chosen = await phone.act(const ChooseTeam(2));
      expect(
        chosen.snapshot!.planned!.guests.map((RoundGuest e) => e.name),
        seen.guestsOf(2).map((RoundGuest e) => e.name),
      );

      await tom.act(const MarkGuest('Aylin', isThere: true));
      seen = (await tom.appointment()).planned!;
      expect(seen.guestsOf(null), isEmpty, reason: 'gleich ins kleinste');
      await tom.act(const PlaceGuest('Aylin', 2));
      expect((await phone.appointment()).planned!.guests, hasLength(3));
    });

    test('bei Kindern sieht nur die Leitung Namen', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: phones,
        audience: RallyAudience.kids,
        guests: names,
      );
      final RallyPlayer phone = await g.joined('egal', planned);
      await tom.act(const DrawTeams());
      final RoundReply chosen = await phone.act(const ChooseTeam(1));
      expect(chosen.snapshot!.planned!.guests, isEmpty);
      expect((await tom.appointment()).planned!.guests, hasLength(5));
    });

    test('ein leeres Team hält den Start auf, oder die Runde geht ohne es '
        'los', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: phones.copyWith(teamCount: 3),
        guests: names,
      );
      await tom.act(const DrawTeams());
      final RallyPlayer lions = await g.joined('1', planned);
      final RallyPlayer owls = await g.joined('3', planned);
      await lions.act(const ChooseTeam(1));
      await expectLater(
        tom.act(const StartRound(withoutEmpty: true)),
        throwsA(isA<TeamEmpty>()),
        reason: 'eins allein ist keine Rallye',
      );
      await owls.act(const ChooseTeam(3));
      await expectLater(
        tom.start(),
        throwsA(
          isA<TeamEmpty>().having(
            (TeamEmpty e) => e.teams,
            'teams',
            const <int>[2],
          ),
        ),
      );
      await tom.act(const StartRound(withoutEmpty: true));
      final RoundSnapshot running = (await tom.phone.appointments()).single;
      expect(running.teams.map((RoundTeam t) => t.no), <int>[1, 3]);
      expect(running.teamCount, 2);
      expect(running.planned!.guestsOf(2), isEmpty);
      expect(running.planned!.guests, hasLength(5));
      expect((await owls.look()).me.team, 3);
    });

    test('fällt ein Handy aus, übernimmt ein anderes mit allem, was das Team '
        'schon hat', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: phones);
      final RallyPlayer old = await g.joined('alt', planned);
      final RallyPlayer other = await g.joined('zwei', planned);
      await old.act(const ChooseTeam(1));
      await other.act(const ChooseTeam(2));
      await tom.start();
      await old.playAll(count: 2);

      final RallyPlayer spare = await g.account('neu');
      final RoundSnapshot joined = await spare.join(planned);
      expect(joined.me.team, isNull);
      expect(joined.planned!.canChooseTeam, isTrue);
      await expectLater(
        spare.act(const ChooseTeam(1, takeOver: true)),
        throwsA(isA<TeamTaken>()),
        reason: 'das alte war gerade noch da',
      );
      await g.pass(RoundRules.leadSilence);
      await expectLater(
        spare.act(const ChooseTeam(1)),
        throwsA(
          isA<TeamTaken>().having((TeamTaken e) => e.isSilent, 'silent', true),
        ),
      );
      await spare.act(const ChooseTeam(1, takeOver: true));
      expect((await spare.look()).stations.first.state, StationState.right);

      await expectLater(
        old.arrive(3),
        throwsA(isA<NotTheCurrentStation>()),
        reason: 'das alte darf nichts mehr abgeben',
      );
      expect((await old.phone.appointments()).single.me.team, isNull);

      await other.playAll();
      expect((await other.look()).state, RoundState.running);
      await spare.playAll();
      await tom.act(const EndRound());
      final RoundSnapshot done = await spare.look();
      expect(done.state, RoundState.finished);
      expect(done.reward, isA<RewardWaiting>());
    });

    test('ein Team ohne Handy hält die Runde offen, bis die Leitung sie '
        'beendet', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: phones);
      final RallyPlayer one = await g.joined('1', planned);
      final RallyPlayer two = await g.joined('2', planned);
      await one.act(const ChooseTeam(1));
      await two.act(const ChooseTeam(2));
      await tom.start();
      final RoundSnapshot seen = (await tom.phone.appointments()).single;
      await tom.act(MoveMember(seen.phoneOf(2)!.id, null));
      await one.playAll();
      expect((await one.look()).state, RoundState.running);
      await tom.act(const StartReveal());
      expect((await one.look()).state, RoundState.revealing);
    });

    test('umstellen geht nur, solange noch niemand beigetreten ist', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: phones);
      await tom.act(const ChangeSettings(people));
      await tom.act(const ChangeSettings(phones));
      await g.joined('1', planned);
      await expectLater(
        tom.act(const ChangeSettings(people)),
        throwsA(isA<RoundRequestRejected>()),
      );
    });
  });

  group('wer was wann darf:', () {
    test('eine Verabredung startet nur die Leitung, auch nach langer '
        'Stille', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await g.pass(const Duration(hours: 5));
      final RoundSnapshot seen = await mia.appointment();
      expect(seen.state, RoundState.open, reason: 'kein Verfall nach 3 h');
      expect(seen.mayStart(seen.serverNow), isFalse);
      for (final RoundAction action in <RoundAction>[
        const StartRound(),
        const ChangeSettings(people),
        const SetGuests(<String>['Mia']),
        const DrawTeams(),
      ]) {
        await expectLater(mia.act(action), throwsA(isA<LeadRequired>()));
      }
    });

    test('nach dem Start stehen Einstellungen und Liste fest', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      await g.joined('Mia', planned);
      await g.joined('Paul', planned);
      await tom.start();
      for (final RoundAction action in <RoundAction>[
        const ChangeSettings(people),
        const SetGuests(<String>['Mia']),
        const PlaceGuest('Mia', 1),
        const DrawTeams(),
        const SetLeadPlays(plays: true),
      ]) {
        await expectLater(tom.act(action), throwsA(isA<AlreadyRunning>()));
      }
    });

    test('die Liste ersetzen behält Teams, und am Ende ist sie weg', () async {
      await g.openPlanned(
        tom,
        settings: phones,
        guests: <String>['Mia', 'Paul'],
      );
      await tom.act(const DrawTeams());
      final int team = (await tom.appointment()).planned!.guests.first.team!;
      await tom.act(const SetGuests(<String>['Lea', 'mia', 'Paul']));
      final List<RoundGuest> guests = (await tom.appointment()).planned!.guests;
      expect(guests.map((RoundGuest e) => e.name), <String>[
        'Lea',
        'mia',
        'Paul',
      ]);
      expect(guests[1].team, team);
      expect(guests[0].team, isNotNull, reason: 'gelost ist gelost');
      final RoundReply over = await tom.act(const CancelRound());
      expect(over.snapshot!.planned!.guests, isEmpty);
    });

    test('geht die Leitung, erbt jemand mit Konto die Runde ohne Liste, sonst '
        'ist sie abgesagt', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: people,
        guests: <String>['Mia'],
      );
      final RallyPlayer mia = await g.joined('Mia', planned);
      await tom.leave();
      final RoundSnapshot heired = await mia.appointment();
      expect(heired.me.isLead, isTrue);
      expect(heired.planned!.guests, isEmpty);

      final RoundSnapshot second = await g.openPlanned(tom, settings: people);
      final RallyPlayer guest = await g.guest('Gast');
      await guest.join(second);
      await tom.leave();
      expect(await guest.phone.appointments(), isEmpty);
      expect((await guest.look()).state, RoundState.cancelled);
    });

    test('60 passen hinein, die Vorschau sagt, was es ist', () async {
      final RoundAppointment day = g.inDays(3, minute: 14 * 60);
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: phones.at(day),
      );
      final RallyPlayer mia = await g.account('Mia');
      final RoundPreview preview = await mia.phone.preview(planned.code!);
      expect(preview.planned!.title, 'Geburtstag');
      expect(preview.planned!.place, 'Marienplatz');
      expect(preview.planned!.appointment, day);
      expect(preview.planned!.naming, RoundNaming.teams);
      expect(preview.limit, isNull);
      expect(preview.maxPeople, 60);
      for (int i = 1; i < PlanRules.maxPeople; i++) {
        await g.joined('$i', planned);
      }
      await expectLater(
        mia.join(planned),
        throwsA(isA<RoundFull>().having((RoundFull e) => e.most, 'most', 60)),
      );
    });

    test('der Code zählt auch nach der Hälfte noch', () async {
      final RoundSnapshot planned = await g.openPlanned(
        tom,
        settings: const RoundSettings(
          title: 'Kurz',
          teamCount: 2,
          naming: RoundNaming.people,
          limit: Duration(minutes: 60),
        ),
      );
      await g.joined('Mia', planned);
      await g.joined('Paul', planned);
      await tom.start();
      await g.pass(const Duration(minutes: 45));
      final RallyPlayer lea = await g.joined('Lea', planned);
      expect((await lea.look()).me.team, isNotNull);
      await g.pass(const Duration(minutes: 20));
      expect((await lea.look()).closedBecause, RoundClosing.timeUp);
    });

    test('ein falscher Code ist auch hier einfach falsch', () async {
      await expectLater(
        tom.phone.preview(RoundCode('AAAAA')),
        throwsA(isA<RoundNotFound>()),
      );
    });
  });

  group('T123, T124: der Termin:', () {
    test('gestern geht nicht, heute schon, und ein verstrichener bleibt '
        'stehen', () async {
      final SavedPlan plan = await g.plan(tom);
      await expectLater(
        g.openPlan(tom, plan, phones.at(g.inDays(-1))),
        throwsA(isA<AppointmentPast>()),
      );
      await g.openPlan(tom, plan, phones.at(g.inDays(0)));
      await g.pass(const Duration(days: 2));
      final RoundSnapshot late = await tom.appointment();
      final PlannedRound planned = late.planned!;
      expect(
        planned.settings.appointment!.daysFrom(planned.todayAt(late.serverNow)),
        -2,
      );
      // Nur den Titel zu ändern verlangt keinen neuen Termin.
      final RoundSettings renamed = planned.settings.copyWith(title: 'Neu');
      await tom.act(ChangeSettings(renamed));
      await expectLater(
        tom.act(ChangeSettings(renamed.at(g.inDays(1)))),
        throwsA(isA<AppointmentPast>()),
      );
      await tom.act(ChangeSettings(renamed.at(null)));
    });

    test('E-869: heute zählt auch die Uhrzeit, in der Stadt und nicht in '
        'UTC', () async {
      // Alle Welten beginnen um 15 Uhr in der Stadt, das ist 14 Uhr UTC.
      final SavedPlan plan = await g.plan(tom);
      expect(plan.cityOffset, const Duration(hours: 1));
      for (final int minute in <int>[10 * 60, 14 * 60 + 30, 15 * 60]) {
        await expectLater(
          g.openPlan(tom, plan, phones.at(g.inDays(0, minute: minute))),
          throwsA(isA<AppointmentPast>()),
          reason: '$minute',
        );
      }
      await g.openPlan(tom, plan, phones.at(g.inDays(0, minute: 16 * 60)));

      // Beim Ändern gilt dasselbe, und der eigene Termin darf verstreichen.
      await expectLater(
        tom.act(ChangeSettings(phones.at(g.inDays(0, minute: 14 * 60)))),
        throwsA(isA<AppointmentPast>()),
      );
      await g.pass(const Duration(hours: 2));
      final RoundSettings kept = (await tom.appointment()).planned!.settings;
      await tom.act(ChangeSettings(kept.copyWith(title: 'Neu')));
    });

    test('dreißig Tage danach ist die Runde abgesagt', () async {
      await g.openPlanned(tom, settings: phones.at(g.inDays(5)));
      await g.pass(const Duration(days: 34));
      expect(await tom.phone.appointments(), hasLength(1));
      await g.pass(const Duration(days: 1));
      expect(await tom.phone.appointments(), isEmpty);
      final RoundSnapshot over = await tom.look();
      expect(over.state, RoundState.cancelled);
      expect(over.closedBecause, RoundClosing.expired);
      expect(over.planned!.guests, isEmpty);
    });

    test('ohne Termin nach neunzig', () async {
      await g.openPlanned(tom, settings: phones);
      await g.pass(const Duration(days: 89));
      expect(await tom.phone.appointments(), hasLength(1));
      await g.pass(const Duration(days: 1));
      expect(await tom.phone.appointments(), isEmpty);
    });

    test('ohne Zeitlimit ist nach zwölf Stunden Schluss', () async {
      final RoundSnapshot planned = await g.openPlanned(tom, settings: people);
      final RallyPlayer mia = await g.joined('Mia', planned);
      await g.joined('Paul', planned);
      await tom.start();
      expect((await mia.look()).endsAt, isNull);
      await g.pass(const Duration(hours: 11, minutes: 59));
      expect((await mia.look()).state, RoundState.running);
      await g.pass(const Duration(minutes: 1));
      expect((await mia.look()).closedBecause, RoundClosing.timeUp);
    });
  });
}
