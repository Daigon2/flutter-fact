/// Der Vertrag des Finales (R18, `nv1-rallye.md` 6.12): Die Leitung blättert,
/// alle Handys zeigen denselben Schritt. Läuft gegen die Attrappe und ab R19
/// gegen die lokale Datenbank.
///
/// Die Nummern T und S stehen in `nv1-rallye-faelle.md` 2.5 und 2.11.
library;

import 'dart:async';

import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';
import 'planned_game.dart';
import 'rally_game.dart';
import 'rally_world.dart';

const PointsAdjustment _taxi = PointsAdjustment(-50, 'Mit dem Taxi gefahren');
const PlanNumber _hundred = PlanNumber.whole(100);

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void plannedRevealContract(FutureOr<PlanWorld> Function() world) {
  late PlannedGame g;
  late RallyPlayer tom;

  setUp(() async {
    g = PlannedGame(await world());
    tom = await g.account('Tom');
  });

  /// Tom leitet ohne Team, je Team spielt ein Handy.
  Future<List<RallyPlayer>> running({
    int teams = 2,
    int stations = 3,
    Map<int, PlanNumber> estimates = const <int, PlanNumber>{},
    Duration? limit = const Duration(minutes: 60),
    SpeedBonus speed = SpeedBonus.low,
    bool opensOnSite = true,
    bool leadPlays = false,
  }) async => g.teamsOut(
    tom,
    await g.plan(
      tom,
      stations: stations,
      estimates: estimates,
      speed: speed,
      opensOnSite: opensOnSite,
    ),
    teams: teams,
    limit: limit,
    leadPlays: leadPlays,
  );

  Future<RoundSnapshot> led() => tom.appointment();

  Future<RoundReply> next() async =>
      tom.act(RevealNext((await led()).planned!.reveal!.step));

  /// Blättert, bis der erste Platz aufgedeckt ist.
  Future<void> toPlaces() async {
    while ((await led()).planned!.reveal!.canCorrect) {
      await next();
    }
  }

  /// Blättert, bis alles offenliegt.
  Future<void> toTheEnd() async {
    while (!(await led()).planned!.reveal!.isComplete) {
      await next();
    }
  }

  group('das Spiel ist vorbei:', () {
    test('E-858: Sind alle fertig, kommt erst die Auflösung', () async {
      final List<RallyPlayer> teams = await running();
      await teams.first.playAll();
      expect((await teams.first.look()).state, RoundState.running);
      await teams.last.playAll();
      final RoundSnapshot seen = await teams.last.look();
      expect(seen.state, RoundState.revealing);
      expect(seen.closedBecause, RoundClosing.everyoneFinished);
      expect(seen.closedAt, isNull);
      expect(seen.code, isNull);
      expect(_shown(seen), 'Start mit 0');
      expect(seen.isActive, isTrue);
      expect(seen.ranking, isEmpty);
      expect(seen.reward, isNull);
      expect(seen.planned!.summary, isEmpty);
      expect(seen.teams.map((RoundTeam t) => t.points), <int?>[null, 300]);
      final RoundSnapshot lead = await led();
      expect(lead.isAppointment, isTrue, reason: 'Tom spielt nicht mit');
      expect(lead.planned!.lead!.teams, hasLength(2));
      expect(lead.teams.map((RoundTeam t) => t.points), <int?>[null, null]);
    });

    test('auch wenn die Zeit um ist, samt der letzten Minute', () async {
      final List<RallyPlayer> teams = await running();
      await g.pass(const Duration(minutes: 60) + RoundRules.overtime);
      expect((await teams.first.look()).state, RoundState.running);
      await g.pass(const Duration(milliseconds: 1) + g.world.blur);
      final RoundSnapshot seen = await teams.first.look();
      expect(seen.state, RoundState.revealing);
      expect(seen.closedBecause, RoundClosing.timeUp);
    });

    test('T140: oder wenn die Leitung auflöst. Was dann noch kommt, ist zu '
        'spät', () async {
      final List<RallyPlayer> teams = await running();
      final int no = (await teams.first.look()).currentStation!.no;
      await teams.first.arrive(no);
      await expectLater(
        teams.first.act(const StartReveal()),
        throwsA(isA<LeadRequired>()),
      );
      await tom.act(const StartReveal());
      expect((await tom.act(const StartReveal())).outcome, isA<Superseded>());
      expect((await teams.first.answer(no)).outcome, isA<TooLate>());
      final RoundSnapshot seen = await teams.first.look();
      expect(seen.closedBecause, RoundClosing.endedByLead);
      expect(seen.teams.first.points, 0);
    });

    test('vor dem Start und unterwegs gibt es noch nichts zu '
        'beenden', () async {
      final SavedPlan plan = await g.plan(tom);
      await g.openPlan(
        tom,
        plan,
        const RoundSettings(title: 'Geburtstag', teamCount: 2),
      );
      for (final RoundAction early in <RoundAction>[
        const StartReveal(),
        const RevealNext(0),
        const EndRound(),
      ]) {
        await expectLater(tom.act(early), throwsA(isA<NotStarted>()));
      }
      await g.teamsOut(tom, plan);
      for (final RoundAction early in <RoundAction>[
        const RevealNext(0),
        const EndRound(),
      ]) {
        await expectLater(tom.act(early), throwsA(isA<NotStarted>()));
      }
    });

    test('danach ändert sich nichts mehr am Spiel', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const StartReveal());
      final RoundMember phone = (await led()).phoneOf(1)!;
      for (final RoundAction late in <RoundAction>[
        const SendMessage.phrase(LeadPhrase.toFinish),
        const ExtendTime(1),
        const CloseStation(1),
        const RenewCode(),
        MoveMember(phone.id, null),
        RemoveMember(phone.id),
      ]) {
        await expectLater(
          tom.act(late),
          throwsA(isA<RoundOver>()),
          reason: '$late',
        );
      }
      await expectLater(
        teams.first.act(const ChooseTeam(2)),
        throwsA(isA<RoundOver>()),
      );
      await expectLater(
        teams.first.act(const ClaimReward()),
        throwsA(isA<AlreadyRunning>()),
      );
      // Wer die Runde nur öffnet, bekommt kein Team mehr.
      await tom.act(const EnterRound());
      expect((await led()).me.team, isNull);
    });
  });

  group('T135, die Schritte:', () {
    for (final (
          int stations,
          Map<int, PlanNumber> estimates,
          List<String> steps,
        )
        in <(int, Map<int, PlanNumber>, List<String>)>[
          (
            2,
            const <int, PlanNumber>{},
            <String>['Start mit 0', 'Plätze 2', 'Plätze 1 2'],
          ),
          (
            2,
            const <int, PlanNumber>{2: _hundred},
            <String>[
              'Start mit 1',
              'Tipps an 2',
              'Wert an 2',
              'Plätze 2',
              'Plätze 1 2',
            ],
          ),
          (
            4,
            const <int, PlanNumber>{1: _hundred, 3: _hundred, 4: _hundred},
            <String>[
              'Start mit 2',
              'Tipps an 1',
              'Wert an 1',
              'Tipps an 4',
              'Wert an 4',
              'Plätze 2',
              'Plätze 1 2',
            ],
          ),
        ]) {
      test('${estimates.length} Schätzfragen, die dritte Station '
          'geschlossen, wenn es sie gibt', () async {
        final List<RallyPlayer> teams = await running(
          stations: stations,
          estimates: estimates,
        );
        for (final (int i, RallyPlayer team) in teams.indexed) {
          for (final RoundStation station in (await team.look()).stations) {
            if (station.question!.isEstimate) {
              await team.guess(station.no, '${100 + i}');
            } else {
              await team.arrive(station.no);
              await team.answer(station.no, right: i == 0);
              if (i > 0) {
                await team.answer(station.no, right: false, attempt: 2);
              }
            }
          }
          if (i == 0 && estimates.containsKey(3)) {
            await tom.act(const CloseStation(3));
          }
        }
        final List<String> seen = <String>[_shown(await led())];
        while (!(await led()).planned!.reveal!.isComplete) {
          final RoundReply reply = await next();
          expect(reply.outcome, isA<Applied>());
          seen.add(_shown(await led()));
          // Alle Handys zeigen denselben Schritt.
          for (final RallyPlayer team in teams) {
            expect(_shown(await team.look()), seen.last);
          }
        }
        expect(seen, steps);
      });
    }

    test('T137: Der Wert steht erst da, wenn er dran ist, und die Tipps der '
        'anderen auch', () async {
      final List<RallyPlayer> teams = await running(
        estimates: const <int, PlanNumber>{
          1: _hundred,
          2: PlanNumber.whole(200),
        },
      );
      for (final RallyPlayer team in teams) {
        for (final RoundStation station in (await team.look()).stations) {
          if (station.question!.isEstimate) {
            await team.guess(station.no, '90');
          } else {
            await team.arrive(station.no);
            await team.answer(station.no);
          }
        }
        final RoundStation mine = (await team.look()).stations.firstWhere(
          (RoundStation s) => s.no == 1,
        );
        expect(mine.state, StationState.guessed);
        expect(mine.points, 0);
        expect(mine.answers.single.isRight, isNull);
        expect(mine.explanation, isNull);
      }
      await next();
      EstimateResult result = _estimate(await teams.first.look()).result;
      expect(result.value, isNull);
      expect(result.guesses, hasLength(2));
      expect(result.guesses.map((TeamGuess t) => t.points), <int>[0, 0]);
      await next();
      final RevealEstimate stage = _estimate(await teams.first.look());
      result = stage.result;
      expect((stage.no, stage.count), (1, 2));
      expect((result.station, result.value), (1, _hundred));
      expect(result.guesses.map((TeamGuess t) => t.points), <int>[100, 100]);
    });

    test('hat niemand getippt, kommt gleich der Wert', () async {
      await running(estimates: const <int, PlanNumber>{2: _hundred});
      await tom.act(const StartReveal());
      await next();
      expect(_shown(await led()), 'Wert an 2');
      expect(_estimate(await led()).result.guesses, isEmpty);
    });

    test('T136: Zwei Leitungen drücken zugleich, und es geht einen Schritt '
        'weiter', () async {
      final List<RallyPlayer> teams = await running(
        teams: 3,
        estimates: const <int, PlanNumber>{1: _hundred},
      );
      await teams.first.guess(
        (await teams.first.look()).currentStation!.no,
        '5',
      );
      await tom.act(const StartReveal());
      await tom.act(AppointLead((await teams.first.look()).me.id));
      await next();
      final List<RoundReply> both = await Future.wait(<Future<RoundReply>>[
        tom.act(const RevealNext(1)),
        teams.first.act(const RevealNext(1)),
      ]);
      expect(both.map((RoundReply r) => r.outcome.runtimeType), <Type>[
        Applied,
        Superseded,
      ]);
      expect(both.last.snapshot!.planned!.reveal!.step, 2);
      expect(
        (await tom.act(const RevealNext(7))).outcome,
        isA<Superseded>(),
        reason: 'einen Schritt überspringen geht nicht',
      );
      expect((await led()).planned!.reveal!.step, 2);
    });
  });

  group('die Plätze:', () {
    /// Je Team so viele richtige Antworten.
    Future<List<RallyPlayer>> withRights(List<int> rights) async {
      final List<RallyPlayer> teams = await running(
        teams: rights.length,
        speed: SpeedBonus.off,
      );
      for (final (int i, RallyPlayer team) in teams.indexed) {
        await team.playAll(count: rights[i]);
      }
      await tom.act(const StartReveal());
      return teams;
    }

    test('von hinten nach vorn, und wer sich einen teilt, kommt zusammen '
        'dran', () async {
      final List<RallyPlayer> teams = await withRights(<int>[2, 0, 3, 0]);
      await toPlaces();
      RoundReveal reveal = (await teams.first.look()).planned!.reveal!;
      expect(_shown(await led()), 'Plätze 3 3');
      expect(reveal.canCorrect, isFalse);
      expect(reveal.isComplete, isFalse);
      expect((reveal.stage as RevealPlaces).hidden, 2);
      expect((reveal.stage as RevealPlaces).winners, isEmpty);
      await next();
      expect(_shown(await led()), 'Plätze 2 3 3');
      await next();
      reveal = (await teams.first.look()).planned!.reveal!;
      expect(_shown(await led()), 'Plätze 1 2 3 3');
      expect(reveal.isComplete, isTrue);
      final RoundRank winner = (reveal.stage as RevealPlaces).winners.single;
      expect((winner.team, winner.points.total), (3, 300));
      expect((await next()).outcome, isA<Superseded>());
      expect((await led()).state, RoundState.revealing);
    });

    test('teilen sich alle Platz 1, liegt gleich alles offen', () async {
      await withRights(<int>[0, 0]);
      await toPlaces();
      expect(_shown(await led()), 'Plätze 1 1');
      expect((await led()).planned!.reveal!.isComplete, isTrue);
    });

    test('außer Wertung heißt: gleich zu sehen, ohne Platz', () async {
      await withRights(<int>[3, 1, 0]);
      await tom.act(const SetExcluded(1, isExcluded: true));
      await toPlaces();
      expect(_shown(await led()), 'Plätze 2 null');
      await next();
      expect(_shown(await led()), 'Plätze 1 2 null');
    });

    test('nur eins in der Wertung, dann keins: Das Finale kommt trotzdem ans '
        'Ende', () async {
      await withRights(<int>[1, 0]);
      await tom.act(const SetExcluded(1, isExcluded: true));
      await tom.act(const SetExcluded(2, isExcluded: true));
      await toPlaces();
      final RoundReveal none = (await led()).planned!.reveal!;
      expect(_shown(await led()), 'Plätze null null');
      expect(none.isComplete, isTrue);
      expect((none.stage as RevealPlaces).winners, isEmpty);
      await tom.act(const EndRound());

      await withRights(<int>[1, 0]);
      await tom.act(const SetExcluded(1, isExcluded: true));
      await toPlaces();
      expect(_shown(await led()), 'Plätze 1 null');
      expect((await led()).planned!.reveal!.isComplete, isTrue);
    });
  });

  group('korrigieren:', () {
    test('geht, bis der erste Platz aufgedeckt ist, und das Team liest den '
        'Grund', () async {
      final List<RallyPlayer> teams = await running(
        estimates: const <int, PlanNumber>{1: _hundred},
      );
      await teams.first.playAll(count: 0);
      await tom.act(const AdjustPoints(2, PointsAdjustment(5, 'Nett')));
      await tom.act(const SendMessage.text('Bis gleich'));
      await tom.act(const StartReveal());
      await tom.act(const AdjustPoints(1, PointsAdjustment(80, 'Lied')));
      expect((await teams.first.look()).teams.first.points, 80);
      final RoundNews news = (await teams.first.look()).planned!.news.single;
      expect((news as PointsAdjusted).adjustment.reason, 'Lied');
      await teams.first.act(ReadNews(news.no));
      expect((await teams.first.look()).planned!.news, isEmpty);
      expect((await teams.last.look()).planned!.news, hasLength(1));

      await next();
      expect((await led()).planned!.reveal!.canCorrect, isTrue);
      await tom.act(const SetExcluded(1, isExcluded: true));
      await tom.act(const SetExcluded(1, isExcluded: false));
      await tom.act(const AdjustPoints(1, _taxi));
      await toPlaces();
      for (final RoundAction late in <RoundAction>[
        const AdjustPoints(1, _taxi),
        const SetExcluded(1, isExcluded: true),
      ]) {
        await expectLater(tom.act(late), throwsA(isA<ResultIsFinal>()));
      }
      await toTheEnd();
      await tom.act(const EndRound());
      final RoundSnapshot over = await teams.last.look();
      expect(over.ranking.first.team, 1);
      expect(over.ranking.first.adjustments, const <PointsAdjustment>[
        PointsAdjustment(80, 'Lied'),
        _taxi,
      ]);
    });
  });

  group('das Finale bleibt nie hängen:', () {
    test('T139: Nach 30 stillen Minuten darf jede Person '
        'weiterblättern', () async {
      final SavedPlan plan = await g.plan(tom);
      final RoundSnapshot planned = await g.openPlan(
        tom,
        plan,
        const RoundSettings(title: 'Geburtstag', teamCount: 2),
      );
      final RallyPlayer eva = await g.joined('Eva', planned);
      final RallyPlayer guest = await g.guest('Gast');
      await guest.join(planned);
      await eva.act(const ChooseTeam(1));
      await guest.act(const ChooseTeam(2));
      await tom.start();
      await eva.playAll(count: 1);
      await tom.act(const StartReveal());

      const Duration second = Duration(seconds: 1);
      await g.pass(PlanRules.revealSilence - second - g.world.blur);
      RoundSnapshot seen = await guest.look();
      expect(seen.mayReveal(seen.serverNow), isFalse);
      await expectLater(
        guest.act(const RevealNext(0)),
        throwsA(isA<LeadRequired>()),
      );
      await g.pass(second + g.world.blur);
      seen = await guest.look();
      expect(seen.mayReveal(seen.serverNow), isTrue);
      expect((await guest.act(const RevealNext(0))).outcome, isA<Applied>());
      // Meldet sich die Leitung wieder, blättert sie.
      await tom.act(const EnterRound());
      await expectLater(
        eva.act(const RevealNext(1)),
        throwsA(isA<LeadRequired>()),
      );
    });

    test('wer zuhört, erfährt, dass die Leitung noch da ist', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const StartReveal());
      final List<DateTime> seen = <DateTime>[];
      final StreamSubscription<RoundUpdate> watching = teams.first.phone
          .watch(teams.first.round)
          .listen(
            (RoundUpdate update) => seen.add(
              update.snapshot!.present
                  .firstWhere((RoundMember each) => each.isLead)
                  .lastSeen,
            ),
          );
      addTearDown(watching.cancel);
      await pumpEventQueue();
      await g.pass(const Duration(minutes: 5));
      await tom.act(const EnterRound());
      await pumpEventQueue();
      expect(seen.last.difference(seen.first).inMinutes, 5);
    });

    test('J318: Liegt alles offen, darf jede Person abschließen', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const StartReveal());
      await expectLater(
        teams.first.act(const EndRound()),
        throwsA(isA<LeadRequired>()),
      );
      await toTheEnd();
      final RoundSnapshot seen = await teams.first.look();
      expect(seen.mayReveal(seen.serverNow), isTrue);
      await teams.first.act(const EndRound());
      expect((await teams.last.look()).state, RoundState.finished);
      expect((await tom.act(const EndRound())).outcome, isA<Superseded>());
      expect((await tom.act(const RevealNext(0))).outcome, isA<Superseded>());
      expect((await tom.act(const StartReveal())).outcome, isA<Superseded>());
    });

    test('geht die Leitung, übernimmt jemand mit Konto', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const StartReveal());
      await tom.leave();
      final RoundSnapshot seen = await teams.first.look();
      expect(seen.me.isLead, isTrue);
      await teams.first.act(const RevealNext(0));
      expect((await teams.last.look()).planned!.reveal!.step, 1);
    });

    test('die Leitung darf jederzeit gleich zum Ergebnis', () async {
      final List<RallyPlayer> teams = await running(
        estimates: const <int, PlanNumber>{1: _hundred},
      );
      await tom.act(const StartReveal());
      await tom.act(const EndRound());
      final RoundSnapshot over = await teams.first.look();
      expect(over.state, RoundState.finished);
      expect(over.planned!.reveal, isNull);
      expect(over.closedAt, isNotNull);
      expect(over.ranking, hasLength(2));
    });

    test('warum das Spiel vorbei war, bleibt stehen, auch wenn die Leitung '
        'abschließt', () async {
      final List<RallyPlayer> teams = await running();
      for (final RallyPlayer team in teams) {
        await team.playAll();
      }
      await tom.act(const EndRound());
      final RoundSnapshot over = await teams.first.look();
      expect(over.state, RoundState.finished);
      expect(over.closedBecause, RoundClosing.everyoneFinished);
    });

    test('zwölf Stunden nach dem Start ist sie von selbst zu Ende, auch wenn '
        'seitdem niemand nachgesehen hat', () async {
      const Duration second = Duration(seconds: 1);
      final List<RallyPlayer> teams = await running();
      await g.pass(PlanRules.longestRun - second - g.world.blur);
      expect((await teams.first.look()).state, RoundState.revealing);
      await g.pass(second + g.world.blur);
      expect((await teams.first.look()).state, RoundState.finished);

      final List<RallyPlayer> later = await running();
      await g.pass(PlanRules.longestRun + const Duration(minutes: 1));
      final RoundSnapshot over = await later.first.look();
      expect(over.state, RoundState.finished);
      expect(over.closedBecause, RoundClosing.timeUp);
      expect(over.closedAt!.difference(over.startedAt!), PlanRules.longestRun);
    });

    test('gehen alle, ist sie zu Ende', () async {
      final List<RallyPlayer> teams = await running();
      await tom.act(const StartReveal());
      await tom.leave();
      await teams.first.leave();
      await teams.last.leave();
      expect((await teams.last.look()).state, RoundState.finished);
    });
  });

  group('Coins:', () {
    /// Beide Teams beantworten drei FACT-Rätsel und sind nach [after] fertig.
    Future<List<RallyPlayer>> earned({
      Duration after = const Duration(minutes: 20),
    }) async {
      final List<RallyPlayer> teams = await running(limit: null);
      await g.pass(after);
      for (final RallyPlayer team in teams) {
        await team.playAll();
      }
      return teams;
    }

    test('T141: Wer im Finale geht, behält Coins und Ergebnis, und wer bleibt, '
        'ist deshalb nicht allein', () async {
      final List<RallyPlayer> teams = await earned();
      await teams.first.leave();
      expect(await teams.first.phone.current(), isNull);
      await tom.leave();
      await teams.last.act(const EndRound());
      for (final RallyPlayer team in teams) {
        expect((await team.look()).reward, isA<RewardWaiting>());
        await team.act(const ClaimReward());
        expect((await team.look()).reward, isA<RewardPaid>());
      }
      expect((await tom.look()).ranking, hasLength(2));
    });

    test('T141: auch wenn die Rallye danach gelöscht wird', () async {
      final List<RallyPlayer> teams = await earned();
      await teams.first.leave();
      await tom.act(const EndRound());
      await tom.act(const EraseRound());
      final SavedPlan plan = await g.plan(tom);
      final RallyPlayer neu = await g.account('Neu');
      final RoundSnapshot again = await g.openPlan(
        neu,
        await g.plan(neu),
        const RoundSettings(title: 'Noch einmal', teamCount: 2),
      );
      expect(plan.version, isPositive);
      await teams.first.join(again);
      await teams.last.join(again);
      await teams.first.act(const ChooseTeam(1));
      await teams.last.act(const ChooseTeam(2));
      await neu.start();
      await g.pass(const Duration(minutes: 20));
      await teams.first.playAll();
      await teams.last.playAll();
      await neu.act(const EndRound());
      for (final RallyPlayer team in teams) {
        expect(
          ((await team.look()).reward! as RewardRefused).reason,
          RewardRefusal.alreadyToday,
        );
      }
    });

    test('der Tag ist der, an dem das Finale begann', () async {
      // Am Samstag bis 23:40 Uhr, das Ergebnis steht erst am Sonntag fest.
      final List<RallyPlayer> teams = await earned(
        after: const Duration(hours: 8, minutes: 40),
      );
      await g.pass(const Duration(minutes: 30));
      await tom.act(const EndRound());
      await teams.first.act(const ClaimReward());
      expect((await teams.first.look()).reward, isA<RewardPaid>());

      final List<RallyPlayer> day2 = <RallyPlayer>[
        teams.first,
        await g.account('Neu'),
      ];
      final RoundSnapshot opened = await g.open(day2.first);
      await day2.last.join(opened);
      await day2.first.start();
      await day2.first.playAll();
      expect((await day2.first.look()).reward, isA<RewardWaiting>());
    });

    test('T142: Wer leitet, ohne zu spielen, bekommt keine und erfährt '
        'warum', () async {
      await earned();
      await tom.act(const EndRound());
      expect(
        ((await tom.look()).reward! as RewardRefused).reason,
        RewardRefusal.notPlaying,
      );
    });

    test('T142: Schätzfragen und eigene Fragen zählen nicht', () async {
      final List<RallyPlayer> teams = await running(
        estimates: const <int, PlanNumber>{3: _hundred},
      );
      await g.pass(const Duration(minutes: 20));
      for (final RoundStation station in (await teams.first.look()).stations) {
        station.question!.isEstimate
            ? await teams.first.guess(station.no, '99')
            : await (() async {
                await teams.first.arrive(station.no);
                await teams.first.answer(station.no);
              })();
      }
      await tom.closeRally();
      expect(
        ((await teams.first.look()).reward! as RewardRefused).reason,
        RewardRefusal.tooFewStations,
      );
    });

    test('T142: Gingen die Fragen überall auf, musste niemand hin', () async {
      final List<RallyPlayer> teams = await running(opensOnSite: false);
      await g.pass(const Duration(minutes: 20));
      await teams.first.playAll();
      await tom.closeRally();
      expect(
        ((await teams.first.look()).reward! as RewardRefused).reason,
        RewardRefusal.placesOpen,
      );
    });
  });

  group('Schätzfragen:', () {
    for (final EstimateCase c in estimateCases) {
      test('T138: ${c.no}, ${c.title}', () async {
        final List<RallyPlayer> teams = await running(
          teams: c.guesses.length,
          stations: 1,
          estimates: <int, PlanNumber>{1: c.value},
          speed: SpeedBonus.off,
        );
        for (final int no in c.excluded) {
          await tom.act(SetExcluded(no, isExcluded: true));
        }
        for (final (int i, PlanNumber? guess) in c.guesses.indexed) {
          guess == null
              ? await teams[i].skip(1)
              : await teams[i].guess(1, _german(guess));
        }
        await toPlaces();
        await tom.act(const EndRound());
        final RoundSnapshot over = await teams.last.look();
        for (final (int i, int points) in c.expected.indexed) {
          final RoundRank row = over.ranking.singleWhere(
            (RoundRank r) => r.team == i + 1,
          );
          expect(row.points.estimates, points, reason: 'Team ${i + 1}');
          expect(row.points.total, points);
          expect(over.teams[i].points, points);
        }
        expect(over.stations.single.points, c.expected.last);
        final StationSummary asked = over.planned!.summary.single;
        expect(asked.estimate!.value, c.value);
        expect(
          asked.estimate!.guesses.map((TeamGuess t) => t.value),
          c.guesses.nonNulls,
        );
      });
    }

    test(
      'geht die Station nach dem Tipp zu, bringt er niemandem etwas',
      () async {
        final List<RallyPlayer> teams = await running(
          estimates: const <int, PlanNumber>{1: _hundred},
        );
        await teams.first.guess(1, '100');
        await tom.act(const CloseStation(1));
        await tom.closeRally();
        final RoundSnapshot over = await tom.look();
        expect(over.ranking.map((RoundRank r) => r.points.estimates), <int>[
          0,
          0,
        ]);
        expect(over.planned!.summary.first.isClosed, isTrue);
        expect(
          over.planned!.summary.first.estimate!.guesses.map(
            (TeamGuess guess) => guess.points,
          ),
          everyElement(0),
        );
      },
    );

    test('ein Tipp, kein Hinweis, höchstens drei Nachkommastellen, jede '
        'Sprache nach ihrer Art', () async {
      final SavedPlan plan = await g.plan(
        tom,
        estimates: const <int, PlanNumber>{1: PlanNumber.whole(1500)},
      );
      final RoundSnapshot planned = await g.openPlan(
        tom,
        plan,
        const RoundSettings(title: 'Geburtstag', teamCount: 2),
      );
      final RallyPlayer eva = await g.joined('Eva', planned);
      final RallyPlayer kim = await g.account('Kim', languageCode: 'en');
      await kim.join(planned);
      await eva.act(const ChooseTeam(1));
      await kim.act(const ChooseTeam(2));
      await tom.start();
      final RoundQuestion question =
          (await eva.look()).currentStation!.question!;
      expect(question.isEstimate, isTrue);
      expect(question.hasHint, isFalse);
      expect(question.text, 'Wie hoch ist Nummer 1?');
      for (final String unreadable in <String>['viel', '1,2345', '']) {
        await expectLater(
          eva.guess(1, unreadable),
          throwsA(isA<AnswerDoesNotFit>()),
          reason: unreadable,
        );
      }
      await expectLater(
        eva.guess(1, '1000000001'),
        throwsA(isA<AnswerDoesNotFit>()),
        reason: 'mehr als eine Milliarde',
      );
      await expectLater(
        eva.act(const TakeHint(1)),
        throwsA(isA<HintNotAvailable>()),
      );
      expect((await eva.guess(1, '1.500')).outcome, isA<Applied>());
      expect((await eva.guess(1, '7')).outcome, isA<Superseded>());
      while ((await kim.look()).currentStation!.no != 1) {
        await kim.playAll(count: 1);
      }
      await kim.guess(1, '1.5');
      await tom.act(const StartReveal());
      await next();
      expect(
        _estimate(await led()).result.guesses.map((TeamGuess t) => t.value),
        const <PlanNumber>[
          PlanNumber.whole(1500),
          PlanNumber.thousandths(1500),
        ],
      );
    });
  });

  group('danach:', () {
    test('steht das Ergebnis für alle da, auch für die Leitung ohne '
        'Team', () async {
      final List<RallyPlayer> teams = await running(
        estimates: const <int, PlanNumber>{2: _hundred},
      );
      await teams.first.arrive(1);
      await teams.first.answer(1);
      await teams.first.guess(2, '98');
      await tom.act(const CloseStation(3));
      await tom.closeRally();
      for (final RallyPlayer player in <RallyPlayer>[tom, ...teams]) {
        final RoundSnapshot over = await player.look();
        expect(over.state, RoundState.finished);
        expect(over.planned!.news, isEmpty);
        expect(over.planned!.lead, isNull);
        final List<StationSummary> all = over.planned!.summary;
        expect(all.map((StationSummary s) => s.no), <int>[1, 2, 3]);
        expect((all.first.right, all.first.teams), (1, 2));
        expect(all.first.question, isNotEmpty);
        expect(all[1].estimate!.guesses.single.points, 100);
        expect(all.last.isClosed, isTrue);
      }
      // Die Lösung eines Rätsels, das man nicht hatte, steht nirgends (E-440).
      final RoundSnapshot other = await teams.last.look();
      expect(
        other.stations.map((RoundStation s) => s.explanation).nonNulls,
        isEmpty,
      );
    });
  });
}

/// Was ein Handy im Finale zeigt, in Worten.
String _shown(RoundSnapshot round) => switch (round.planned!.reveal!.stage) {
  RevealStart(:final int estimates) => 'Start mit $estimates',
  RevealEstimate(:final EstimateResult result) =>
    '${result.value == null ? 'Tipps' : 'Wert'} an ${result.station}',
  RevealPlaces(:final List<RoundRank> shown) =>
    'Plätze ${shown.map((RoundRank r) => r.rank).join(' ')}',
};

RevealEstimate _estimate(RoundSnapshot round) =>
    round.planned!.reveal!.stage as RevealEstimate;

/// So tippt man [number] auf einem deutschen Handy.
String _german(PlanNumber number) => number.isWhole
    ? '${number.thousandths ~/ 1000}'
    : '${number.thousandths / 1000}'.replaceAll('.', ',');
