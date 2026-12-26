/// Der Vertrag der Runde. Läuft gegen die Attrappe in jedem `flutter test` und
/// ab R10 gegen die lokale Datenbank in `test/server_contract/`.
///
/// Die Nummern T und S stehen in `nv1-rallye-faelle.md` 1.12 und 1.5. Jeder
/// Test bekommt eine frische Welt und sieht nur, was ein Handy sieht.
library;

import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void rallyContract(FutureOr<RallyWorld> Function() world, {Timeout? timeout}) {
  void scenario(
    String title,
    Future<void> Function(RallyGame game) body, {
    Set<RallyAbility> needs = const <RallyAbility>{},
    bool needsExactTime = false,
  }) {
    test(title, () async {
      final RallyWorld w = await world();
      for (final RallyAbility ability in needs) {
        if (w.whyNot(ability) case final String reason) {
          markTestSkipped('${ability.name}: $reason');
          return;
        }
      }
      if (needsExactTime && w.blur > Duration.zero) {
        markTestSkipped('braucht eine gestellte Uhr');
        return;
      }
      await body(RallyGame(w));
    }, timeout: timeout);
  }

  const Set<RallyAbility> time = <RallyAbility>{RallyAbility.time};
  const Set<RallyAbility> guests = <RallyAbility>{RallyAbility.guests};
  const Set<RallyAbility> rewards = <RallyAbility>{RallyAbility.rewards};

  group('Punkte:', () {
    for (final StationCase c in stationCases) {
      scenario('T7: ${c.no}, ${c.kind}', (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        await g.open(
          anna,
          stations: await g.world.stations(
            3,
            kind: StationKind.values.byName(c.kind),
          ),
        );
        await anna.start();
        if (c.answers.isEmpty) {
          await anna.skip(1);
        } else {
          await anna.arrive(1);
          if (c.takesHint) {
            await anna.act(const TakeHint(1));
          }
          for (final (int i, bool right) in c.answers.indexed) {
            await anna.answer(1, right: right, attempt: i + 1);
          }
        }
        final RoundSnapshot round = await anna.look();
        expect(round.stations.first.points, c.points);
        expect(round.stations.first.state.name, c.state);
        expect(round.teams.single.points, c.points);
      });
    }

    for (final RoundCase c in roundCases) {
      scenario(
        'T7: ${c.no}, ${c.title}',
        (RallyGame g) => _playRound(g, c),
        needs: time,
        needsExactTime: c.needsExactTime,
      );
    }
  });

  group('Warteraum:', () {
    scenario('T8: beide sehen dieselbe Runde', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot opened = await g.open(anna, teams: 2);
      expect(opened.state, RoundState.open);
      expect(opened.me.isLead, isTrue);
      expect(opened.stationCount, 3);
      expect(opened.stations, isEmpty, reason: 'Fragen erst mit dem Start');
      expect(opened.teams, isEmpty);

      final RoundPreview preview = await ben.phone.preview(opened.code!);
      expect(preview.cityId, g.world.city);
      expect(preview.startPoint, g.world.start);
      expect(preview.memberCount, 1);
      expect(preview.teamCount, 2);
      expect(preview.stationCount, 3);
      expect(preview.limit, const Duration(minutes: 60));
      expect(preview.isRunning, isFalse);

      final RoundSnapshot joined = await ben.join(opened);
      final RoundSnapshot seen = await anna.look();
      expect(seen.version, joined.version);
      expect(seen.version, greaterThan(opened.version));
      for (final RoundSnapshot round in <RoundSnapshot>[joined, seen]) {
        expect(round.members.map((RoundMember m) => m.name), <String>[
          'Anna',
          'Ben',
        ]);
      }
      expect(joined.me.name, 'Ben');
      expect(joined.me.isLead, isFalse);
    });

    scenario('T9: zwei Teams brauchen zwei Personen', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      await g.open(anna, teams: 2);
      await expectLater(
        anna.start(),
        throwsA(
          isA<TeamEmpty>().having((TeamEmpty e) => e.missing, 'fehlen', 1),
        ),
      );
      expect((await anna.look()).state, RoundState.open);
    });

    scenario('T10: aus zwei Teams wird mit einem Tipp eins', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.openWith(3, teams: 2);
      expect(
        (await all.first.act(const SetTeamCount(1))).snapshot!.teamCount,
        1,
      );
      final RoundSnapshot round = (await all.first.start()).snapshot!;
      expect(round.teams, hasLength(1));
      expect(round.members.map((RoundMember m) => m.team), <int>[1, 1, 1]);
    });

    scenario('zwei Teams werden so gleich wie möglich', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(5, teams: 2);
      final RoundSnapshot round = (await all.first.start()).snapshot!;
      final List<int> sizes = <int>[
        for (final int team in <int>[1, 2])
          round.members.where((RoundMember m) => m.team == team).length,
      ]..sort();
      expect(sizes, <int>[2, 3]);
    });

    scenario('T11: acht passen hinein', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(8);
      final RallyPlayer ninth = await g.account('Neun');
      final RoundSnapshot round = await all.first.look();
      expect((await ninth.phone.preview(round.code!)).isFull, isTrue);
      await expectLater(ninth.join(round), throwsA(isA<RoundFull>()));
      await all[3].leave();
      expect((await ninth.join(round)).present, hasLength(8));
      await expectLater(all[3].join(round), throwsA(isA<RoundFull>()));
    });

    scenario('höchstens 24 verschiedene Personen je Runde', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final RoundSnapshot round = await g.open(anna);
      late RallyPlayer last;
      for (int i = 2; i <= RoundRules.maxDifferentPeople; i++) {
        last = await g.account('Nr $i');
        await last.join(round);
        await last.leave();
      }
      await expectLater(
        (await g.account('Zu viel')).join(round),
        throwsA(isA<RoundFull>()),
      );
      expect((await last.join(round)).present, hasLength(2));
    });

    scenario(
      'T31: das älteste Konto übernimmt, kein Gast',
      (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final RallyPlayer ben = await g.guest('Ben');
        final RallyPlayer caro = await g.account('Caro');
        final RoundSnapshot round = await g.open(anna);
        await ben.join(round);
        await g.pass(const Duration(seconds: 30));
        await caro.join(round);
        await g.pass(const Duration(seconds: 30));
        final RoundReply left = await anna.leave();
        expect(left.outcome, isA<Applied>());
        expect(left.snapshot, isNull, reason: 'die Runde ist nicht mehr ihre');
        expect(await anna.phone.current(), isNull);

        final RoundSnapshot seen = await ben.look();
        expect(seen.present.map((RoundMember m) => m.name), <String>[
          'Ben',
          'Caro',
        ]);
        expect(
          seen.present.singleWhere((RoundMember m) => m.isLead).name,
          'Caro',
        );

        final RoundSnapshot back = await anna.join(round);
        expect(back.me.isLead, isFalse, reason: 'jetzt gewöhnlich dabei');
      },
      needs: <RallyAbility>{...guests, ...time},
    );

    scenario('T32: nur Gäste übrig, dann darf jeder starten', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.guest('Ben');
      final RallyPlayer caro = await g.guest('Caro');
      final RoundSnapshot round = await g.open(anna, teams: 2);
      await ben.join(round);
      await caro.join(round);
      await anna.leave();
      final RoundSnapshot seen = await ben.look();
      expect(seen.present.any((RoundMember m) => m.isLead), isFalse);
      expect(seen.mayStart(seen.serverNow), isTrue);
      await expectLater(
        ben.act(RemoveMember(seen.present.last.id)),
        throwsA(isA<LeadRequired>()),
      );
      await caro.leave();
      // „Als ein Team spielen“ bietet die App dem an, der starten wollte.
      await expectLater(ben.start(), throwsA(isA<TeamEmpty>()));
      await ben.act(const SetTeamCount(1));
      expect((await ben.start()).snapshot!.state, RoundState.running);
    }, needs: guests);

    scenario('T33: ein stiller Gastgeber hält niemanden auf', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final RoundSnapshot fresh = await all.last.look();
      expect(fresh.mayStart(fresh.serverNow), isFalse);
      await expectLater(
        all.last.act(const SetTeamCount(2)),
        throwsA(isA<LeadRequired>()),
      );
      final Duration almost =
          RoundRules.leadSilence - const Duration(seconds: 1) - g.world.blur;
      await g.pass(almost);
      await expectLater(all.last.start(), throwsA(isA<LeadRequired>()));
      await g.pass(RoundRules.leadSilence - almost);
      final RoundSnapshot late = await all.last.look();
      expect(late.mayStart(late.serverNow), isTrue);
      expect((await all.last.start()).outcome, isA<Applied>());
    }, needs: time);

    scenario('T34: wer entfernt ist, kommt nicht zurück', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(3);
      final RoundSnapshot round = await all.first.look();
      final RoundReply reply = await all.first.act(
        RemoveMember(round.members[1].id),
      );
      expect(reply.snapshot!.present, hasLength(2));
      expect(
        reply.snapshot!.members.map((RoundMember m) => m.name),
        isNot(contains('Person 2')),
        reason: 'der Name kann der Grund gewesen sein',
      );
      await expectLater(
        all[1].act(const LeaveRound()),
        throwsA(isA<RemovedFromRound>()),
      );
      await expectLater(all[1].join(round), throwsA(isA<RemovedFromRound>()));
      await expectLater(
        all[1].phone.preview(round.code!),
        throwsA(isA<RemovedFromRound>()),
      );
      expect(await all[1].phone.current(), isNull);
      expect(
        (await all.first.act(RemoveMember(round.members[1].id))).outcome,
        isA<Superseded>(),
      );
      await expectLater(
        all.first.act(RemoveMember(round.members[0].id)),
        throwsA(isA<RoundRequestRejected>()),
        reason: 'sich selbst entfernt niemand',
      );
      // Danach ist sie frei für eine andere Runde.
      await g.open(all[1]);
    });

    scenario('T35: ein neuer Code macht den alten ungültig', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final RoundSnapshot before = await all.first.look();
      final RoundSnapshot after = (await all.first.act(
        const RenewCode(),
      )).snapshot!;
      expect(after.code, isNot(before.code));
      final RallyPlayer caro = await g.account('Caro');
      await expectLater(caro.join(before), throwsA(isA<RoundNotFound>()));
      expect((await caro.join(after)).present, hasLength(3));
      expect((await all.last.look()).code, after.code);
    });

    scenario('T45: nach drei Stunden verfällt der Warteraum', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final RoundSnapshot before = await all.first.look();
      final Duration almost =
          RoundRules.waitingRoomLife -
          const Duration(seconds: 1) -
          g.world.blur;
      await g.pass(almost);
      expect((await all.first.look()).state, RoundState.open);
      await g.pass(RoundRules.waitingRoomLife - almost);
      final RoundSnapshot gone = await all.first.look();
      expect(gone.state, RoundState.cancelled);
      expect(gone.closedBecause, RoundClosing.expired);
      expect(
        gone.closedAt,
        gone.createdAt.add(RoundRules.waitingRoomLife),
        reason: 'die fällige Zeit, nicht die des Lesens',
      );
      expect(gone.code, isNull);
      expect(gone.reward, isNull);
      final RallyPlayer caro = await g.account('Caro');
      await expectLater(caro.join(before), throwsA(isA<RoundNotFound>()));
      await expectLater(all.first.start(), throwsA(isA<RoundOver>()));
      await g.open(all.first);
    }, needs: time);

    scenario('absagen geht nur vor dem Start', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(2);
      await expectLater(
        all.last.act(const CancelRound()),
        throwsA(isA<LeadRequired>()),
      );
      await expectLater(
        all.first.act(const EndRound()),
        throwsA(isA<NotStarted>()),
      );
      final RoundSnapshot gone = (await all.first.act(
        const CancelRound(),
      )).snapshot!;
      expect(gone.state, RoundState.cancelled);
      expect(gone.closedBecause, RoundClosing.cancelledByLead);
      expect((await all.last.look()).state, RoundState.cancelled);
      expect(
        (await all.last.act(const CancelRound())).outcome,
        isA<Superseded>(),
      );

      final List<RallyPlayer> others = await g.openWith(2);
      await others.first.start();
      await expectLater(
        others.first.act(const CancelRound()),
        throwsA(isA<AlreadyRunning>()),
      );
      await expectLater(
        others.first.act(const SetTeamCount(2)),
        throwsA(isA<AlreadyRunning>()),
      );
      expect((await others.last.start()).outcome, isA<Superseded>());
    });
  });

  group('Beitreten:', () {
    scenario('T6: die Namen aus name_cases.json', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Gastgeberin');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot round = await g.open(anna);
      for (final NameCase c in nameCases) {
        if (c.problem != null || c.isBlockedWord) {
          await expectLater(
            ben.join(round, as: c.input),
            throwsA(isA<NameNotAllowed>()),
            reason: c.title,
          );
        } else {
          // Wer wiederkommt, darf sich anders nennen.
          expect(
            (await ben.join(round, as: c.input)).me.name,
            c.saved,
            reason: c.title,
          );
          await ben.leave();
        }
      }
      expect((await anna.look()).members, hasLength(2));
      await expectLater(
        g.open(ben, name: 'Fuck'),
        throwsA(isA<NameNotAllowed>()),
      );
    });

    scenario('T51: die zweite Lea heißt „Lea 2“', (RallyGame g) async {
      final RallyPlayer first = await g.account('Lea');
      final RoundSnapshot round = await g.open(first);
      expect((await (await g.account('Lea')).join(round)).me.name, 'Lea 2');
      expect((await (await g.account('lea')).join(round)).me.name, 'lea 3');
      const String long = 'Annemarie Friederike';
      expect((await (await g.account(long)).join(round)).me.name, long);
      expect(
        (await (await g.account(long)).join(round)).me.name,
        'Annemarie Friederi 2',
      );
    });

    scenario('T36: Neue kommen bis zur halben Zeit dazu', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(3, teams: 2);
      final RoundSnapshot started = (await all.first.start()).snapshot!;
      final int smaller = <int>[1, 2].singleWhere(
        (int team) =>
            started.members.where((RoundMember m) => m.team == team).length ==
            1,
      );
      final Duration half = started.limit! ~/ 2 - g.world.blur;
      await g.pass(half);
      final RallyPlayer dora = await g.account('Dora');
      expect((await dora.phone.preview(started.code!)).isRunning, isTrue);
      final RoundSnapshot joined = await dora.join(started);
      expect(joined.myTeam, smaller);
      expect(joined.stations, hasLength(3));

      await g.pass(g.world.blur + const Duration(seconds: 1));
      final RallyPlayer emil = await g.account('Emil');
      await expectLater(
        emil.phone.preview(started.code!),
        throwsA(isA<RoundHalfOver>()),
      );
      await expectLater(emil.join(started), throwsA(isA<RoundHalfOver>()));
    }, needs: time);

    scenario('T37: wer schon dabei war, kommt immer zurück', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.openWith(4, teams: 2);
      final RoundSnapshot started = (await all.first.start()).snapshot!;
      final RoundMember before = (await all[1].look()).me;
      await all[1].leave();
      expect(await all[1].phone.current(), isNull);
      await g.pass(started.limit! * 0.7);
      expect((await all[1].phone.preview(started.code!)).memberCount, 3);
      final RoundSnapshot back = await all[1].join(started);
      expect(back.me.id, before.id);
      expect(back.me.team, before.team);
      expect(back.members, hasLength(4));
    }, needs: time);

    scenario('T38: eine Person, eine Runde', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final RoundSnapshot first = await all.first.look();
      final RallyPlayer caro = await g.account('Caro');
      final RoundSnapshot second = await g.open(caro);
      final Matcher inFirst = throwsA(
        isA<AlreadyInRound>().having(
          (AlreadyInRound e) => e.round,
          'Runde',
          first.id,
        ),
      );
      await expectLater(all.last.join(second), inFirst);
      await expectLater(g.open(all.last), inFirst);
    });

    group('T38a „Dort gehen und hier mitmachen“ in einem Schritt:', () {
      Matcher stays(RoundSnapshot old) => isA<RoundSnapshot>()
          .having((RoundSnapshot r) => r.id, 'Runde', old.id)
          .having((RoundSnapshot r) => r.version, 'Version', old.version)
          .having((RoundSnapshot r) => r.me.isLead, 'Gastgeber', isTrue);

      scenario('die alte Runde geht weiter, als wäre er gegangen', (
        RallyGame g,
      ) async {
        final List<RallyPlayer> old = await g.openWith(3);
        final RoundSnapshot target = await g.open(await g.account('Caro'));
        final RoundSnapshot now = await old.first.join(
          target,
          leaveOther: true,
        );
        expect(now.id, target.id);
        expect(now.me.isLead, isFalse);
        expect((await old.first.look()).id, target.id);
        final RoundSnapshot left = await old[1].look();
        expect(left.present, hasLength(2));
        expect(left.me.isLead, isTrue, reason: 'die Leitung wandert (T31)');
      });

      scenario('war er dort allein, ist sie zu Ende', (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final RoundSnapshot old = await g.open(anna);
        final RoundSnapshot target = await g.open(await g.account('Caro'));
        await anna.join(target, leaveOther: true);
        expect((await anna.look()).id, target.id);
        await expectLater(
          (await g.account('Ben')).join(old),
          throwsA(isA<RoundNotFound>()),
        );
      });

      scenario('voll, falscher Code, verbotener Name: er bleibt', (
        RallyGame g,
      ) async {
        final RallyPlayer anna = await g.account('Anna');
        final RoundSnapshot old = await g.open(anna);
        final RoundSnapshot full = await (await g.openWith(8)).first.look();
        await expectLater(
          anna.join(full, leaveOther: true),
          throwsA(isA<RoundFull>()),
        );
        expect(await anna.look(), stays(old));

        final RoundSnapshot open = await g.open(await g.account('Caro'));
        await expectLater(
          anna.join(open, as: 'Fuck', leaveOther: true),
          throwsA(isA<NameNotAllowed>()),
        );
        expect(await anna.look(), stays(old));

        final RoundCode wrong = RoundCode(
          <String>['AAAAA', 'BBBBB', 'CCCCC', 'DDDDD', 'EEEEE'].firstWhere(
            (String code) => <RoundSnapshot>[
              old,
              full,
              open,
            ].every((RoundSnapshot r) => r.code!.value != code),
          ),
        );
        await expectLater(
          anna.phone.join(wrong, 'Anna', newOperationId(), leaveOther: true),
          throwsA(isA<RoundNotFound>()),
        );
        expect(await anna.look(), stays(old));
      });

      scenario('schon über der Hälfte oder entfernt: er bleibt', (
        RallyGame g,
      ) async {
        final List<RallyPlayer> running = await g.running(2);
        final RoundSnapshot target = await running.first.look();
        await g.pass(target.limit! * 0.7);
        final RallyPlayer anna = await g.account('Anna');
        final RoundSnapshot old = await g.open(anna);
        await expectLater(
          anna.join(target, leaveOther: true),
          throwsA(isA<RoundHalfOver>()),
        );
        expect(await anna.look(), stays(old));

        final RallyPlayer ben = running.last;
        await running.first.act(RemoveMember((await ben.look()).me.id));
        final RoundSnapshot own = await g.open(ben);
        await expectLater(
          ben.join(target, leaveOther: true),
          throwsA(isA<RemovedFromRound>()),
        );
        expect(await ben.look(), stays(own));
      }, needs: time);

      scenario('Antwort verloren, noch einmal: ein Wechsel, ein Platz', (
        RallyGame g,
      ) async {
        final List<RallyPlayer> old = await g.openWith(2);
        final RallyPlayer caro = await g.account('Caro');
        final RoundSnapshot target = await g.open(caro);
        final String operation = newOperationId();
        final RoundSnapshot first = await old.first.join(
          target,
          leaveOther: true,
          operation: operation,
        );
        final RoundSnapshot again = await old.first.join(
          target,
          leaveOther: true,
          operation: operation,
        );
        expect(again.id, target.id);
        expect(again.version, first.version);
        expect(again.me.id, first.me.id);
        expect((await old.last.look()).present, hasLength(1));
        await expectLater(
          old.first.join(target, operation: operation),
          throwsA(isA<OperationConflict>()),
          reason: 'ohne Wechsel ist es ein anderer Inhalt',
        );
      });

      scenario('in die eigene Runde: nichts wird verlassen', (
        RallyGame g,
      ) async {
        final RallyPlayer anna = await g.account('Anna');
        final RoundSnapshot old = await g.open(anna);
        final RoundSnapshot same = await anna.join(old, leaveOther: true);
        expect(same, stays(old));
      });

      scenario('ohne andere Runde ein gewöhnlicher Beitritt', (
        RallyGame g,
      ) async {
        final RoundSnapshot target = await g.open(await g.account('Caro'));
        final RallyPlayer anna = await g.account('Anna');
        expect(
          (await anna.join(target, leaveOther: true)).present,
          hasLength(2),
        );
      });
    });

    scenario('T39: zwei Handys sind eine Person', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RoundSnapshot round = await g.open(anna);
      final RallyPlayer tablet = await g.secondPhone(anna);
      expect((await tablet.look()).id, round.id);
      expect((await tablet.look()).me.id, round.me.id);
      expect((await tablet.join(round)).members, hasLength(1));
    });

    scenario(
      'T40: blockiert sieht aus wie ein falscher Code',
      (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final RallyPlayer ben = await g.account('Ben');
        final RallyPlayer caro = await g.account('Caro');
        final RoundSnapshot round = await g.open(anna);
        await g.world.block(anna.person, ben.person);
        await g.world.block(caro.person, anna.person);
        await expectLater(caro.join(round), throwsA(isA<RoundNotFound>()));
        for (int i = 0; i < RoundRules.maxWrongCodes; i++) {
          await expectLater(
            i.isEven ? ben.phone.preview(round.code!) : ben.join(round),
            throwsA(isA<RoundNotFound>()),
          );
        }
        await expectLater(ben.join(round), throwsA(isA<TooManyAttempts>()));
      },
      needs: <RallyAbility>{RallyAbility.blocking},
    );

    scenario(
      'T41: Mitspieler blockieren einander folgenlos',
      (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final RallyPlayer ben = await g.account('Ben');
        final RallyPlayer caro = await g.account('Caro');
        final RoundSnapshot round = await g.open(anna);
        await g.world.block(ben.person, caro.person);
        await g.world.block(caro.person, ben.person);
        await ben.join(round);
        expect(
          (await caro.join(round)).members.map((RoundMember m) => m.name),
          <String>['Anna', 'Ben', 'Caro'],
        );
      },
      needs: <RallyAbility>{RallyAbility.blocking},
    );

    scenario('T46: zehn falsche Codes, dann ist Pause', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot round = await g.open(anna);
      final List<RoundCode> wrong = <RoundCode>[
        for (final String last in RoundCode.alphabet.split(''))
          if (round.code!.value.substring(0, 4) + last != round.code!.value)
            RoundCode(round.code!.value.substring(0, 4) + last),
      ];
      for (int i = 0; i < RoundRules.maxWrongCodes; i++) {
        if (i == 5) {
          // Ein Treffer setzt nicht zurück.
          await ben.phone.preview(round.code!);
        }
        await expectLater(
          i.isEven
              ? ben.phone.preview(wrong[i])
              : ben.phone.join(wrong[i], 'Ben', newOperationId()),
          throwsA(isA<RoundNotFound>()),
        );
      }
      await expectLater(
        ben.join(round),
        throwsA(
          isA<TooManyAttempts>().having(
            (TooManyAttempts e) => e.until
                .difference(round.serverNow.add(RoundRules.wrongCodeWindow))
                .abs(),
            'bis',
            lessThanOrEqualTo(g.world.blur),
          ),
        ),
      );
      // Andere betrifft das nicht.
      await (await g.account('Caro')).join(round);
    });

    scenario('anlegen verlangt ein Konto, mitspielen nicht', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.guest('Ben');
      await expectLater(g.open(ben), throwsA(isA<AccountRequired>()));
      expect((await ben.join(await g.open(anna))).me.name, 'Ben');
    }, needs: guests);

    scenario(
      'T43: archivierte Stationen nennt der Server',
      (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final List<TestStation> stations = await g.world.stations(4);
        await g.world.archiveFactOf(stations[2]);
        await expectLater(
          g.open(anna, stations: stations),
          throwsA(
            isA<StationsNotEligible>().having(
              (StationsNotEligible e) => e.puzzleVersionIds,
              'Fassungen',
              <String>[stations[2].versionId],
            ),
          ),
        );
        expect(await anna.phone.current(), isNull);
        await g.open(anna, stations: <TestStation>[...stations]..removeAt(2));
      },
      needs: <RallyAbility>{RallyAbility.archiving},
    );

    scenario('was die Oberfläche nicht anbietet, geht nicht', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final List<TestStation> many = await g.world.stations(13);
      final Matcher rejected = throwsA(isA<RoundRequestRejected>());
      await expectLater(
        g.open(anna, stations: many.take(2).toList()),
        rejected,
      );
      await expectLater(g.open(anna, stations: many), rejected);
      await expectLater(g.open(anna, teams: 3), rejected);
      await expectLater(g.open(anna, teams: 0), rejected);
      await expectLater(
        g.open(anna, stations: <TestStation>[...many.take(3), many.first]),
        throwsA(isA<StationsNotEligible>()),
        reason: 'zweimal dieselbe',
      );
      await g.open(anna, stations: many.take(12).toList());
      await expectLater(anna.act(const SetTeamCount(3)), rejected);
    });

    scenario('20 Runden am Tag, mehr nicht', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final List<TestStation> stations = await g.world.stations(3);
      for (int i = 0; i < RoundRules.maxOpened; i++) {
        await g.open(anna, stations: stations);
        await anna.act(const CancelRound());
      }
      await expectLater(
        g.open(anna, stations: stations),
        throwsA(isA<TooManyAttempts>()),
      );
    });
  });

  group('Antworten:', () {
    scenario('T12: zwei richtige zugleich zählen einmal', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2);
      await all.first.arrive(1);
      final List<RoundReply> replies = await Future.wait(<Future<RoundReply>>[
        all.first.answer(1),
        all.last.answer(1),
      ]);
      expect(
        replies.where((RoundReply r) => r.outcome is Applied),
        hasLength(1),
      );
      final int slower = replies.indexWhere(
        (RoundReply r) => r.outcome is Superseded,
      );
      final RoundSnapshot seen = replies[slower].snapshot!;
      expect(
        seen.memberOf((replies[slower].outcome as Superseded).by)!.name,
        'Person ${2 - slower}',
      );
      expect((await all.first.look()).teams.single.points, 100);
    });

    scenario('T13: falsch und richtig zugleich', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2);
      await all.first.arrive(1);
      final List<RoundReply> replies = await Future.wait(<Future<RoundReply>>[
        all.first.answer(1, right: false),
        all.last.answer(1),
      ]);
      expect(
        replies.where((RoundReply r) => r.outcome is Applied),
        hasLength(1),
      );
      final RoundStation station = (await all.first.look()).stations.first;
      if (replies.first.outcome is Applied) {
        expect(station.state, StationState.secondTry);
        await all.last.answer(1, attempt: 2);
        expect((await all.first.look()).stations.first.points, 50);
      } else {
        expect(station.points, 100);
      }
    });

    scenario('T14: eine Auswahl rät man einmal', (RallyGame g) async {
      for (final StationKind kind in <StationKind>[
        StationKind.choice,
        StationKind.compass,
      ]) {
        final List<RallyPlayer> all = await g.running(1, kind: kind);
        await all.first.arrive(1);
        await all.first.answer(1, right: false);
        final RoundReply again = await all.first.answer(1, attempt: 2);
        expect(again.outcome, isA<Superseded>());
        expect(again.snapshot!.stations.first.state, StationState.wrong);
        expect(again.snapshot!.stations.first.points, 0);
      }
    });

    scenario('T15: weitergehen schließt den zweiten Versuch', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = (await g.running(1)).first;
      await anna.arrive(1);
      final RoundSnapshot tried = (await anna.answer(
        1,
        right: false,
      )).snapshot!;
      expect(tried.stations.first.state, StationState.secondTry);
      expect(tried.stations.first.answers.single.isRight, isFalse);
      final RoundSnapshot next = (await anna.arrive(2)).snapshot!;
      expect(next.stations[0].state, StationState.wrong);
      expect(next.stations[1].state, StationState.open);
    });

    scenario('E-461: auch auslassen schließt die Station davor', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = (await g.running(1)).first;
      await anna.arrive(1);
      await anna.answer(1, right: false);
      final RoundSnapshot next = (await anna.skip(2)).snapshot!;
      expect(next.stations[0].state, StationState.wrong);
      expect(next.stations[1].state, StationState.skipped);
      expect(next.currentStation!.no, 3);
    });

    scenario('E-461: eine abgelehnte Antwort hält die Reihe nicht auf', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = (await g.running(
        1,
        kind: StationKind.number,
      )).first;
      await anna.arrive(1);
      await expectLater(
        anna.act(
          const AnswerStation(
            1,
            attempt: 1,
            languageCode: 'de',
            answer: 'viele',
          ),
        ),
        throwsA(isA<AnswerDoesNotFit>()),
      );
      final RoundSnapshot next = (await anna.arrive(2)).snapshot!;
      expect(next.stations[0].state, StationState.skipped);
      expect(next.stations[1].state, StationState.open);
      // Nur die Station direkt davor, nicht zwei auf einmal.
      final RallyPlayer ben = (await g.running(1)).first;
      await ben.arrive(1);
      await expectLater(ben.arrive(3), throwsA(isA<NotTheCurrentStation>()));
    });

    scenario('auf den zweiten Versuch verzichten', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(1)).first;
      await anna.arrive(1);
      await anna.answer(1, right: false);
      final RoundSnapshot next = (await anna.skip(1)).snapshot!;
      expect(next.stations.first.state, StationState.wrong);
    });

    scenario('T16: ein Wort ist keine Zahl', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(
        1,
        kind: StationKind.number,
      )).first;
      await anna.arrive(1);
      for (final String answer in <String>['viele', '', '1,2,3']) {
        await expectLater(
          anna.act(
            AnswerStation(1, attempt: 1, languageCode: 'de', answer: answer),
          ),
          throwsA(isA<AnswerDoesNotFit>()),
          reason: answer,
        );
      }
      expect((await anna.look()).stations.first.answers, isEmpty);
      await anna.answer(1);
      expect((await anna.look()).stations.first.points, 100);
    });

    scenario('T17: dieselbe Kennung zählt einmal', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(1)).first;
      await anna.arrive(1);
      final RoundAction action = anna.answerOf(1, right: false);
      final String operation = newOperationId();
      final RoundReply first = await anna.act(action, operation);
      final RoundReply again = await anna.act(action, operation);
      expect(again.outcome, isA<Applied>());
      expect(again.snapshot!.version, first.snapshot!.version);
      expect(again.snapshot!.stations.first.state, StationState.secondTry);
    });

    scenario('T17: anlegen und beitreten auch', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final List<TestStation> stations = await g.world.stations(3);
      final String operation = newOperationId();
      final RoundSnapshot first = await g.open(
        anna,
        stations: stations,
        operation: operation,
      );
      final RoundSnapshot again = await g.open(
        anna,
        stations: stations,
        operation: operation,
      );
      expect(again.id, first.id);
      expect(again.version, first.version);
      final String joining = newOperationId();
      await ben.join(first, operation: joining);
      expect((await ben.join(first, operation: joining)).members, hasLength(2));
      await expectLater(
        ben.join(first, as: 'Bernd', operation: joining),
        throwsA(isA<OperationConflict>()),
      );
    });

    scenario('T17: gehen auch, und wer weg ist, bleibt weg', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot round = await g.open(anna);
      final String joining = newOperationId();
      final String leaving = newOperationId();
      await ben.join(round, operation: joining);
      await ben.act(const LeaveRound(), leaving);
      final RoundReply again = await ben.act(const LeaveRound(), leaving);
      expect(again.outcome, isA<Applied>());
      expect(again.snapshot, isNull);
      // Ein verspätet wiederholter Beitritt holt ihn nicht zurück.
      await expectLater(
        ben.join(round, operation: joining),
        throwsA(isA<RoundNotFound>()),
      );
      expect((await anna.look()).present, hasLength(1));
    });

    scenario('T18: eine Kennung, zwei Inhalte', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(1)).first;
      final String operation = newOperationId();
      await anna.act(const ReportArrival(1, ArrivalKind.located), operation);
      await expectLater(
        anna.act(const ReportArrival(1, ArrivalKind.reported), operation),
        throwsA(isA<OperationConflict>()),
      );
      await expectLater(
        anna.act(const SkipStation(1), operation),
        throwsA(isA<OperationConflict>()),
      );
    });

    scenario('T19: die Wiederholung zeigt den Stand von heute', (
      RallyGame g,
    ) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot round = await g.open(anna);
      final String operation = newOperationId();
      await anna.act(const SetTeamCount(2), operation);
      await ben.join(round);
      final RoundReply again = await anna.act(const SetTeamCount(2), operation);
      expect(again.outcome, isA<Applied>());
      expect(again.snapshot!.members.last.name, 'Ben');
    });

    scenario('T20, T21: ein Hinweis gilt fürs Team, ein Abzug', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.running(2);
      await all.first.arrive(1);
      RoundQuestion question = (await all.last.look()).stations.first.question!;
      expect(question.hasHint, isTrue);
      expect(question.hint, isNull);
      await all.first.act(const TakeHint(1));
      final RoundReply second = await all.last.act(const TakeHint(1));
      expect(second.outcome, isA<Superseded>());
      question = second.snapshot!.stations.first.question!;
      expect(question.hint, g.stations.first.hint!['de']);
      await all.last.answer(1);
      expect((await all.first.look()).stations.first.points, 75);
    });

    scenario('T22: ohne Hinweis gibt es keinen', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      await g.open(anna, stations: await g.world.stations(3, hasHint: false));
      await anna.start();
      await anna.arrive(1);
      expect((await anna.look()).stations.first.question!.hasHint, isFalse);
      await expectLater(
        anna.act(const TakeHint(1)),
        throwsA(isA<HintNotAvailable>()),
      );
      await expectLater(
        anna.act(const TakeHint(2)),
        throwsA(isA<NotTheCurrentStation>()),
      );
    });

    scenario('T23: eine falsche Antwort verrät nichts', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2, teams: 2);
      final int first = (await all.first.look()).stations.first.no;
      await all.first.arrive(first);
      await all.first.answer(first, right: false);
      await all.first.answer(first, right: false, attempt: 2);
      await all.first.act(const EndRound());
      for (final RallyPlayer player in all) {
        final RoundSnapshot round = await player.look();
        expect(round.state, RoundState.finished);
        for (final RoundStation station in round.stations) {
          expect(station.explanation, isNull);
          final TestStation secret = g.stations[station.no - 1];
          expect(
            _everyText(station),
            isNot(contains(contains(secret.right['de']))),
          );
          expect(
            _everyText(station),
            isNot(contains(secret.explanation['de'])),
          );
          expect(station.question!.hint, isNull);
        }
      }
      expect(
        (await all.last.look()).stations.expand((RoundStation s) => s.answers),
        isEmpty,
        reason: 'Antworten des anderen Teams',
      );
    });

    scenario('T24, T25: jede in ihrer Sprache', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben', languageCode: 'en');
      await ben.join(
        await g.open(
          anna,
          stations: await g.world.stations(3, kind: StationKind.number),
        ),
      );
      await anna.start();
      final String german = (await anna.look()).stations.first.question!.text;
      final String english = (await ben.look()).stations.first.question!.text;
      expect(german, isNot(english));
      for (final (int no, RallyPlayer player) in <(int, RallyPlayer)>[
        (1, anna),
        (2, ben),
      ]) {
        await player.arrive(no);
        await player.answer(no);
      }
      final RoundSnapshot forAnna = await anna.look();
      final RoundSnapshot forBen = await ben.look();
      expect(forAnna.teams.single.points, 200);
      for (final int i in <int>[0, 1]) {
        expect(
          forAnna.stations[i].explanation,
          g.stations[i].explanation['de'],
        );
        expect(forBen.stations[i].explanation, g.stations[i].explanation['en']);
      }
      // Getipptes steht da, wie es getippt wurde.
      expect(
        forAnna.stations[1].answers.single.value,
        g.stations[1].right['en'],
      );
    });

    scenario('eine Auswahl zeigt jeder in seiner Sprache', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben', languageCode: 'en');
      await ben.join(
        await g.open(
          anna,
          stations: await g.world.stations(3, kind: StationKind.choice),
        ),
      );
      await anna.start();
      final List<RoundChoice> german =
          (await anna.look()).stations.first.question!.choices;
      final List<RoundChoice> english =
          (await ben.look()).stations.first.question!.choices;
      expect(
        german.map((RoundChoice c) => c.id),
        english.map((RoundChoice c) => c.id),
      );
      expect(german.first.label, isNot(english.first.label));
      await ben.arrive(1);
      await expectLater(
        ben.act(
          const AnswerStation(
            1,
            attempt: 1,
            languageCode: 'en',
            answer: 'gibt es nicht',
          ),
        ),
        throwsA(isA<AnswerDoesNotFit>()),
      );
      await ben.answer(1);
      expect((await anna.look()).stations.first.points, 100);
    });

    scenario(
      'T42: ein archivierter Fakt bleibt spielbar',
      (RallyGame g) async {
        final RallyPlayer anna = (await g.running(1)).first;
        await g.world.archiveFactOf(g.stations.first);
        await anna.arrive(1);
        await anna.answer(1);
        expect((await anna.look()).stations.first.points, 100);
      },
      needs: <RallyAbility>{RallyAbility.archiving},
    );

    scenario('die Reihenfolge hält der Server ein', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2);
      final Matcher notNow = throwsA(isA<NotTheCurrentStation>());
      final RallyPlayer anna = all.first;
      await expectLater(anna.answer(1), notNow, reason: 'ohne Ankunft');
      await expectLater(anna.act(const TakeHint(1)), notNow);
      await expectLater(anna.arrive(2), notNow);
      await expectLater(anna.skip(3), notNow);
      await expectLater(anna.arrive(9), notNow);
      await anna.arrive(1, reported: true);
      expect((await all.last.arrive(1)).outcome, isA<Superseded>());
      await expectLater(
        anna.answer(1, attempt: 2),
        throwsA(isA<RoundRequestRejected>()),
        reason: 'ein zweiter Versuch vor dem ersten',
      );
      await anna.answer(1);
      for (final Future<RoundReply> late in <Future<RoundReply>>[
        all.last.arrive(1),
        all.last.answer(1, attempt: 2),
        all.last.skip(1),
        all.last.act(const TakeHint(1)),
      ]) {
        final RoundReply reply = await late;
        expect(
          reply.snapshot!.memberOf((reply.outcome as Superseded).by)!.name,
          'Person 1',
        );
      }
      expect((await anna.look()).teams.single.points, 100);
    });

    scenario('zwei Teams laufen versetzt', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(
        2,
        teams: 2,
        stationCount: 6,
      );
      final Map<int?, List<int>> orders = <int?, List<int>>{
        for (final RallyPlayer player in all)
          (await player.look()).myTeam: <int>[
            for (final RoundStation s in (await player.look()).stations) s.no,
          ],
      };
      expect(orders, <int?, List<int>>{
        1: <int>[1, 2, 3, 4, 5, 6],
        2: <int>[4, 5, 6, 1, 2, 3],
      });
    });
  });

  group('Ende:', () {
    scenario('T26: 60 Sekunden Nachlauf', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(1);
      final RallyPlayer anna = all.first;
      await anna.arrive(1);
      final RoundSnapshot round = await anna.look();
      expect(round.endsAt, round.startedAt!.add(round.limit!));
      await g.pass(round.limit! + RoundRules.overtime - g.world.blur);
      expect((await anna.answer(1)).outcome, isA<Applied>());
      await g.pass(g.world.blur + const Duration(seconds: 1));
      final RoundReply late = await anna.arrive(2);
      expect(late.outcome, isA<TooLate>());
      expect(late.snapshot!.state, RoundState.finished);
      expect(late.snapshot!.ranking.single.points.answers, 100);
      for (final RoundAction action in <RoundAction>[
        anna.answerOf(2),
        const SkipStation(2),
        const TakeHint(2),
      ]) {
        expect((await anna.act(action)).outcome, isA<TooLate>());
      }
    }, needs: time);

    scenario('T27: das Ende trägt die fällige Zeit', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(1)).first;
      final RoundSnapshot round = await anna.look();
      await g.pass(round.limit! + const Duration(hours: 5));
      final RoundSnapshot ended = await anna.look();
      expect(ended.state, RoundState.finished);
      expect(ended.closedBecause, RoundClosing.timeUp);
      expect(ended.closedAt, ended.endsAt!.add(RoundRules.overtime));
      expect(ended.code, isNull);
    }, needs: time);

    scenario('T28: sind alle fertig, ist sofort Schluss', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2, teams: 2);
      await all.first.playAll();
      final RoundSnapshot waiting = await all.first.look();
      expect(waiting.state, RoundState.running);
      expect(waiting.currentStation, isNull);
      expect(waiting.ranking, isEmpty);
      await all.last.playAll();
      for (final RallyPlayer player in all) {
        final RoundSnapshot round = await player.look();
        expect(round.state, RoundState.finished);
        expect(round.closedBecause, RoundClosing.everyoneFinished);
        expect(round.ranking, hasLength(2));
      }
    });

    scenario('T29: auf ein leeres Team wartet niemand', (RallyGame g) async {
      // Erst fertig, dann geht das andere.
      final List<RallyPlayer> first = await g.running(2, teams: 2);
      await first.first.playAll();
      await first.last.leave();
      expect((await first.first.look()).state, RoundState.finished);
      // Erst geht das andere, dann fertig.
      final List<RallyPlayer> second = await g.running(2, teams: 2);
      await second.last.leave();
      expect((await second.first.look()).state, RoundState.running);
      await second.first.playAll();
      expect((await second.first.look()).state, RoundState.finished);
      // Der Gastgeber entfernt das letzte Mitglied.
      final List<RallyPlayer> third = await g.running(2, teams: 2);
      await third.first.playAll();
      final RoundSnapshot round = await third.first.look();
      await third.first.act(RemoveMember(round.members.last.id));
      expect((await third.first.look()).state, RoundState.finished);
    });

    scenario('T30: geht die letzte Person, ist Schluss', (RallyGame g) async {
      final List<RallyPlayer> waiting = await g.openWith(2);
      await waiting.first.leave();
      final RoundSnapshot cancelled = (await waiting.last.leave()).snapshot!;
      expect(cancelled.state, RoundState.cancelled);
      expect(cancelled.closedBecause, RoundClosing.everyoneLeft);
      expect(await waiting.first.phone.current(), isNull);

      final List<RallyPlayer> all = await g.running(2);
      await all.last.arrive(1);
      await all.last.answer(1);
      await all.first.leave();
      final RoundReply last = await all.last.leave();
      expect(last.snapshot!.state, RoundState.finished);
      expect(last.snapshot!.ranking.single.points.answers, 100);
      expect((await all.last.look()).id, last.snapshot!.id);
      expect(await all.first.phone.current(), isNull);
    });

    scenario('der Gastgeber beendet, danach ist nichts mehr zu tun', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.running(2, teams: 2);
      await expectLater(
        all.last.act(const EndRound()),
        throwsA(isA<LeadRequired>()),
      );
      final RoundSnapshot round = (await all.first.act(
        const EndRound(),
      )).snapshot!;
      expect(round.closedBecause, RoundClosing.endedByLead);
      final MemberId other = round.members.last.id;
      for (final RoundAction action in <RoundAction>[
        const StartRound(),
        const SetTeamCount(1),
        RemoveMember(other),
        MoveMember(other, 1),
        const RenewCode(),
      ]) {
        await expectLater(
          all.first.act(action),
          throwsA(isA<RoundOver>()),
          reason: '$action',
        );
      }
      for (final RoundAction action in <RoundAction>[
        const EndRound(),
        const CancelRound(),
        const LeaveRound(),
      ]) {
        final RoundReply reply = await all.last.act(action);
        expect(reply.outcome, isA<Superseded>(), reason: '$action');
        expect(reply.snapshot!.state, RoundState.finished);
      }
    });

    scenario('T80: geschlossen bleibt geschlossen', (RallyGame g) async {
      final RallyPlayer anna = (await g.running(1)).first;
      final RallyPlayer tablet = await g.secondPhone(anna);
      await expectLater(
        anna.act(const DismissResult()),
        throwsA(isA<AlreadyRunning>()),
      );
      await anna.act(const EndRound());
      final RoundSnapshot older = await tablet.look();
      // Eine neue Runde geht dem alten Ergebnis vor.
      final RoundSnapshot newer = await g.open(anna);
      expect((await tablet.look()).id, newer.id);
      await expectLater(
        anna.act(const DismissResult()),
        throwsA(isA<NotStarted>()),
      );
      await anna.act(const CancelRound());
      await anna.act(const DismissResult());
      expect((await tablet.look()).id, older.id);
      anna.round = older.id;
      final RoundReply reply = await anna.act(const DismissResult());
      expect(reply.outcome, isA<Applied>());
      expect(reply.snapshot, isNull);
      expect(await tablet.phone.current(), isNull);
    });
  });

  group('Rechte:', () {
    scenario('T52: Fremde erfahren nicht, dass es die Runde gibt', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.running(2);
      final RoundSnapshot round = await all.first.look();
      final MemberId member = round.members.last.id;
      final RallyPlayer stranger = await g.account('Fremd');
      for (final RoundId id in <RoundId>[round.id, RoundId(newOperationId())]) {
        stranger.round = id;
        for (final RoundAction action in _everyAction(member)) {
          await expectLater(
            stranger.act(action),
            throwsA(isA<RoundNotFound>()),
            reason: '$action',
          );
        }
        await expectLater(
          stranger.phone.watch(id).first,
          throwsA(isA<RoundNotFound>()),
        );
      }
      // Wer gegangen ist, ist fremd.
      await all.last.leave();
      await expectLater(all.last.arrive(1), throwsA(isA<RoundNotFound>()));
    });

    scenario('vor dem Start gibt es nichts zu spielen', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final MemberId other = (await all.first.look()).members.last.id;
      for (final RoundAction action in <RoundAction>[
        const ReportArrival(1, ArrivalKind.located),
        const TakeHint(1),
        all.first.answerOf(1),
        const SkipStation(1),
        MoveMember(other, 1),
        const ClaimReward(),
        const DismissResult(),
      ]) {
        await expectLater(
          all.first.act(action),
          throwsA(isA<NotStarted>()),
          reason: '$action',
        );
      }
    });

    scenario('T53: verschieben nur, solange es niemandem schadet', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> all = await g.running(4, teams: 2);
      final RoundSnapshot round = await all.first.look();
      final int away = 3 - round.me.team!;
      final RoundMember mate = round.members.singleWhere(
        (RoundMember m) => !m.isMe && m.team == round.me.team,
      );
      final Matcher refused = throwsA(isA<MoveNotPossible>());
      await expectLater(
        all.last.act(MoveMember(mate.id, away)),
        throwsA(isA<LeadRequired>()),
      );
      await expectLater(
        all.first.act(MoveMember(mate.id, 3)),
        throwsA(isA<RoundRequestRejected>()),
      );
      final RoundSnapshot moved = (await all.first.act(
        MoveMember(mate.id, away),
      )).snapshot!;
      expect(moved.memberOf(mate.id)!.team, away);
      await expectLater(
        all.first.act(MoveMember(round.me.id, away)),
        refused,
        reason: 'das Team stünde leer',
      );
      final RallyPlayer player = all[round.members.indexOf(mate)];
      final int station = (await player.look()).currentStation!.no;
      await player.arrive(station);
      await player.answer(station);
      await expectLater(
        all.first.act(MoveMember(mate.id, round.me.team!)),
        refused,
        reason: 'hat schon geantwortet',
      );
    });

    scenario(
      'T44: ein gelöschtes Konto lässt die Antworten da',
      (RallyGame g) async {
        final List<RallyPlayer> all = await g.running(3);
        await all.first.arrive(1);
        await all.first.answer(1);
        await g.world.closeAccount(all.first.person);
        final RoundSnapshot round = await all[1].look();
        expect(round.members.first.name, isNull);
        expect(round.members.first.isPresent, isFalse);
        expect(round.members[1].isLead, isTrue);
        expect(round.stations.first.points, 100);
        expect(round.stations.first.answers.single.by, round.members.first.id);
      },
      needs: <RallyAbility>{RallyAbility.closingAccounts},
    );

    scenario('einen Namen melden dürfen alle', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(2);
      final RoundSnapshot round = await all.last.look();
      final RoundAction report = ReportMember(
        round.members.first.id,
        'offensive',
      );
      for (int i = 0; i < RoundRules.maxReports; i++) {
        expect((await all.last.act(report)).outcome, isA<Applied>());
      }
      await expectLater(all.last.act(report), throwsA(isA<TooManyAttempts>()));
      await expectLater(
        all.first.act(ReportMember(round.members.last.id, 'langweilig')),
        throwsA(isA<RoundRequestRejected>()),
      );
      expect((await all.first.look()).version, round.version);
    });
  });

  group('Coins:', () {
    RewardRefusal? refusal(RoundSnapshot round) => switch (round.reward) {
      RewardRefused(:final RewardRefusal reason) => reason,
      _ => null,
    };

    scenario('T47: ohne Konto', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.guest('Ben');
      await ben.join(await g.open(anna));
      await anna.start();
      await anna.playAll();
      expect(refusal(await ben.look()), RewardRefusal.guest);
      await expectLater(
        ben.act(const ClaimReward()),
        throwsA(isA<AccountRequired>()),
      );
      // Gäste zählen als zweite Person.
      expect((await anna.look()).reward, isA<RewardWaiting>());
    }, needs: <RallyAbility>{...guests, ...rewards});

    scenario('T47: gegangen, allein', (RallyGame g) async {
      final List<RallyPlayer> gone = await g.running(2);
      await gone.last.playAll(count: 2);
      await gone.first.leave();
      expect(refusal((await gone.last.leave()).snapshot!), RewardRefusal.left);

      final RallyPlayer alone = (await g.running(1)).first;
      await alone.playAll();
      expect(refusal(await alone.look()), RewardRefusal.alone);
      final RoundReply claim = await alone.act(const ClaimReward());
      expect(claim.outcome, isA<Superseded>(), reason: 'kein Fehler');
      expect(refusal(claim.snapshot!), RewardRefusal.alone);
    }, needs: rewards);

    scenario('T47: zu wenige Stationen, zu viele gemeldet', (
      RallyGame g,
    ) async {
      final List<RallyPlayer> few = await g.running(2);
      await few.first.playAll(count: 2);
      await few.first.skip(3);
      expect(refusal(await few.last.look()), RewardRefusal.tooFewStations);

      final List<RallyPlayer> half = await g.running(2, stationCount: 4);
      await half.first.playAll(reported: 2);
      expect((await half.first.look()).reward, isA<RewardWaiting>());

      final List<RallyPlayer> most = await g.running(2, stationCount: 4);
      await most.first.playAll(reported: 3);
      expect(refusal(await most.first.look()), RewardRefusal.tooManyReported);
    }, needs: rewards);

    scenario('T47: nach der Hälfte dazugekommen', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(1, stationCount: 4);
      final RoundSnapshot round = await all.first.look();
      await all.first.playAll(count: 1);
      final RallyPlayer early = await g.account('Früh');
      await early.join(round);
      await all.first.playAll(count: 1);
      final RallyPlayer late = await g.account('Spät');
      await late.join(round);
      await all.first.playAll();
      expect((await early.look()).reward, isA<RewardWaiting>());
      expect(refusal(await late.look()), RewardRefusal.joinedLate);
    }, needs: rewards);

    scenario('T48: der Bonus kommt einmal', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2);
      final RallyPlayer tablet = await g.secondPhone(all.first);
      await all.first.playAll();
      expect(
        ((await all.first.look()).reward! as RewardWaiting).coins,
        RoundRules.rewardCoins,
      );
      final List<RoundReply> claims = await Future.wait(<Future<RoundReply>>[
        all.first.act(const ClaimReward()),
        tablet.act(const ClaimReward()),
      ]);
      expect(
        claims.where((RoundReply r) => r.outcome is Applied),
        hasLength(1),
      );
      for (final RoundReply claim in claims) {
        expect(claim.snapshot!.reward, isA<RewardPaid>());
      }
      expect((await all.last.look()).reward, isA<RewardWaiting>());
    }, needs: rewards);

    scenario('T47, T49: am selben Tag nur einmal', (RallyGame g) async {
      final List<RallyPlayer> first = await g.running(2);
      await first.first.playAll();
      await first.first.act(const ClaimReward());
      final RoundSnapshot next = await g.open(first.first);
      await first.last.join(next);
      await first.first.start();
      await first.first.playAll();
      expect(refusal(await first.first.look()), RewardRefusal.alreadyToday);
      expect((await first.last.look()).reward, isA<RewardWaiting>());
    }, needs: rewards);

    scenario('T49: am nächsten Tag wieder', (RallyGame g) async {
      final List<RallyPlayer> all = await g.running(2);
      await all.first.playAll();
      await all.first.act(const ClaimReward());
      await g.pass(const Duration(days: 1));
      final RoundSnapshot next = await g.open(all.first);
      await all.last.join(next);
      await all.first.start();
      await all.first.playAll();
      expect(
        (await all.first.act(const ClaimReward())).snapshot!.reward,
        isA<RewardPaid>(),
      );
    }, needs: <RallyAbility>{...rewards, ...time});

    scenario(
      'T50: Konto vor oder nach dem Ende',
      (RallyGame g) async {
        final RallyPlayer anna = await g.account('Anna');
        final RallyPlayer early = await g.guest('Früh');
        final RallyPlayer late = await g.guest('Spät');
        final RoundSnapshot round = await g.open(anna);
        await early.join(round);
        await late.join(round);
        await anna.start();
        await g.world.upgrade(early.person);
        await anna.playAll();
        await g.world.upgrade(late.person);
        expect((await early.act(const ClaimReward())).outcome, isA<Applied>());
        expect(refusal(await late.look()), RewardRefusal.guest);
      },
      needs: <RallyAbility>{...rewards, ...guests, RallyAbility.upgrading},
    );
  });

  group('Zuhören:', () {
    scenario('andere tauchen ohne Zutun auf', (RallyGame g) async {
      final RallyPlayer anna = await g.account('Anna');
      final RallyPlayer ben = await g.account('Ben');
      final RoundSnapshot round = await g.open(anna);
      final List<RoundUpdate> seen = <RoundUpdate>[];
      final Completer<void> both = Completer<void>();
      final StreamSubscription<RoundUpdate> watching = anna.phone
          .watch(round.id)
          .listen((RoundUpdate update) {
            seen.add(update);
            if (update.snapshot!.present.length == 2 && !both.isCompleted) {
              both.complete();
            }
          });
      await ben.join(round);
      await both.future;
      await watching.cancel();
      expect(seen.last.connection, RoundConnection.connected);
      expect(seen.last.snapshot!.replaces(round), isTrue);
    });

    scenario('der Stream endet mit der eigenen Runde', (RallyGame g) async {
      final List<RallyPlayer> all = await g.openWith(3);
      final RoundSnapshot round = await all.first.look();
      final Future<void> removed = expectLater(
        all[1].phone.watch(round.id),
        emitsThrough(emitsError(isA<RemovedFromRound>())),
      );
      final Future<void> left = expectLater(
        all[2].phone.watch(round.id),
        emitsThrough(emitsDone),
      );
      await all.first.act(RemoveMember(round.members[1].id));
      await all[2].leave();
      await removed;
      await left;
    });
  });
}

/// Alle Texte, die an einer Station stehen.
List<String> _everyText(RoundStation station) => <String>[
  station.place,
  station.question!.text,
  for (final RoundChoice choice in station.question!.choices) choice.label,
  for (final TeamAnswer answer in station.answers) answer.value,
  ?station.question!.hint,
  ?station.explanation,
];

List<RoundAction> _everyAction(MemberId member) => <RoundAction>[
  const StartRound(),
  const ReportArrival(1, ArrivalKind.located),
  const TakeHint(1),
  const AnswerStation(1, attempt: 1, languageCode: 'de', answer: 'x'),
  const SkipStation(1),
  const LeaveRound(),
  const DismissResult(),
  const ClaimReward(),
  ReportMember(member, 'offensive'),
  const SetTeamCount(2),
  RemoveMember(member),
  MoveMember(member, 1),
  const RenewCode(),
  const CancelRound(),
  const EndRound(),
];

/// Spielt S8 bis S19 nach: jeder Schritt zu seiner Minute.
Future<void> _playRound(RallyGame g, RoundCase c) async {
  final List<RallyPlayer> all = await g.running(
    c.teams.length,
    teams: c.teams.length,
    stationCount: c.stationCount,
    legMeters: c.legMeters,
    duration: RoundDuration.values.singleWhere(
      (RoundDuration d) => d.asDuration == c.limit,
    ),
  );
  final Map<int, RallyPlayer> byTeam = <int, RallyPlayer>{
    for (final RallyPlayer player in all) (await player.look()).myTeam!: player,
  };
  final List<({Duration at, int team, int step})> events =
      <({Duration at, int team, int step})>[
        for (final (int t, team)
            in c.teams.indexed) ...<({Duration at, int team, int step})>[
          for (int s = 0; s < team.steps.length; s++)
            (at: team.steps[s].at, team: t, step: s),
          if (team.leavesAt case final Duration at) (at: at, team: t, step: -1),
        ],
      ]..sort((a, b) => a.at.compareTo(b.at));

  Duration passed = Duration.zero;
  for (final (:Duration at, :int team, :int step) in events) {
    await g.pass(at - passed);
    passed = at;
    final RallyPlayer player = byTeam[team + 1]!;
    if (step < 0) {
      await player.leave();
      continue;
    }
    final TeamStep doing = c.teams[team].steps[step];
    final int no = (await player.look()).stations[step].no;
    if (doing.deed == StationDeed.skip) {
      await player.skip(no);
      continue;
    }
    await player.arrive(no, reported: doing.reported);
    await player.answer(no, right: doing.deed == StationDeed.right);
    if (doing.deed != StationDeed.right) {
      await player.answer(
        no,
        attempt: 2,
        right: doing.deed == StationDeed.second,
      );
    }
  }
  final RallyPlayer witness = byTeam[c.teams.length]!;
  if ((await witness.look()).state == RoundState.running) {
    await g.pass(
      c.limit - passed + RoundRules.overtime + const Duration(seconds: 1),
    );
  }
  final RoundSnapshot round = await witness.look();
  expect(round.state, RoundState.finished);
  expect(round.ranking, hasLength(c.expected.length));
  for (final (int t, ExpectedRank expected) in c.expected.indexed) {
    final RoundRank row = round.ranking.singleWhere(
      (RoundRank r) => r.team == t + 1,
    );
    expect(row.points.answers, expected.answers, reason: 'Team ${t + 1}');
    expect(row.points.speed, expected.speed, reason: 'Team ${t + 1}');
    expect(row.speedRefused, expected.refused, reason: 'Team ${t + 1}');
    expect(row.rank, expected.rank, reason: 'Team ${t + 1}');
  }
}
