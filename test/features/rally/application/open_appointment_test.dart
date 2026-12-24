import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_entry.dart';
import 'package:fact_app/features/rally/application/round_join.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';

const RoundSettings _phones = RoundSettings(title: 'Geburtstag', teamCount: 2);

void main() {
  late PlannedGame game;
  late RallyPlayer tom;
  setUp(() async {
    game = PlannedGame(InMemoryRallyWorld());
    tom = await game.account('Tom');
  });

  group('neben der eigenen Runde:', () {
    test('verabredet sein stört kein anderes Spiel', () async {
      final RoundSnapshot meeting = await game.openPlanned(
        tom,
        settings: _phones,
      );
      final _Phone phone = _Phone(tom);
      await phone.settle();
      expect(phone.round, isNull);
      expect(phone.container.read(roundEntryProvider), RoundEntry.none);
      expect((await phone.meetings()).single.id, meeting.id);

      phone.own.enter(await game.open(tom));
      expect(phone.round!.planned, isNull);
      expect((await phone.meetings()).single.id, meeting.id);
    });

    test('startet die Leitung, wird die Verabredung am Teamhandy zur eigenen '
        'Runde, bei der Leitung nicht', () async {
      final RoundSnapshot meeting = await game.openPlanned(
        tom,
        settings: _phones,
      );
      final RallyPlayer eva = await game.joined('Eva', meeting);
      final RallyPlayer ben = await game.joined('Ben', meeting);
      final _Phone lead = _Phone(tom);
      final _Phone team = _Phone(eva);
      await lead.meeting.open(meeting.id);
      await team.meeting.open(meeting.id);
      expect(await team.meeting.run(const ChooseTeam(1)), isTrue);
      await ben.act(const ChooseTeam(2));

      expect(await lead.meeting.run(const StartRound()), isTrue);
      await team.settle();
      expect(team.round!.id, meeting.id);
      expect(team.round!.state, RoundState.running);
      expect(lead.round, isNull);
      expect(lead.open.snapshot!.state, RoundState.running);
      expect(lead.open.snapshot!.isAppointment, isTrue);

      // Auch das Finale leitet sie von dort. Das Ergebnis sieht sie wieder da,
      // wo alle es sehen.
      expect(await lead.meeting.run(const StartReveal()), isTrue);
      await team.settle();
      expect(team.round!.state, RoundState.revealing);
      expect(lead.round, isNull);
      expect(lead.open.snapshot!.state, RoundState.revealing);
      await lead.meeting.run(const EndRound());
      await lead.settle();
      expect(lead.round!.state, RoundState.finished);
    });

    test('das Ersatzhandy: belegt, nach drei Minuten Stille übernehmen, das '
        'alte kommt zurück zur Wahl', () async {
      final RoundSnapshot meeting = await game.openPlanned(
        tom,
        settings: _phones,
      );
      final RallyPlayer eva = await game.joined('Eva', meeting);
      final RallyPlayer ben = await game.joined('Ben', meeting);
      await eva.act(const ChooseTeam(1));
      await ben.act(const ChooseTeam(2));
      await tom.act(const StartRound());

      final RallyPlayer ida = await game.joined('Ida', meeting);
      final _Phone spare = _Phone(ida);
      await spare.meeting.open(meeting.id);
      expect(await spare.meeting.run(const ChooseTeam(1)), isFalse);
      expect(
        spare.open.failure,
        isA<TeamTaken>().having((TeamTaken t) => t.isSilent, 'still', isFalse),
      );

      final _Phone old = _Phone(eva);
      await old.settle();
      expect(old.round!.me.team, 1);
      old.background();
      await game.pass(RoundRules.leadSilence);
      expect(await spare.meeting.run(const ChooseTeam(1)), isFalse);
      expect(
        spare.open.failure,
        isA<TeamTaken>().having((TeamTaken t) => t.isSilent, 'still', isTrue),
      );
      expect(
        await spare.meeting.run(const ChooseTeam(1, takeOver: true)),
        isTrue,
      );
      expect(spare.round!.me.team, 1);

      old.foreground();
      await old.settle();
      expect(old.round?.isActive ?? false, isFalse);
      expect((await old.meetings()).single.planned!.canChooseTeam, isTrue);
    });
  });

  group('die geöffnete Verabredung:', () {
    test('öffnen heißt da sein, auch wenn der Beitritt Tage her ist', () async {
      final RoundSnapshot meeting = await game.openPlanned(
        tom,
        settings: _phones.copyWith(naming: RoundNaming.people),
      );
      final RallyPlayer eva = await game.joined('Eva', meeting);
      await game.pass(const Duration(days: 2));
      expect((await tom.appointment()).named('Eva').isThere, isFalse);

      final _Phone phone = _Phone(eva);
      await phone.meeting.open(meeting.id);
      expect((await tom.appointment()).named('Eva').isThere, isTrue);
    });

    test(
      'ohne Netz bleibt sie stehen, und die Aktion sagt, woran es liegt',
      () async {
        final RoundSnapshot meeting = await game.openPlanned(
          tom,
          settings: _phones,
        );
        final _Phone phone = _Phone(tom);
        await phone.meeting.open(meeting.id);
        final InMemoryRallyPhone device = tom.phone as InMemoryRallyPhone
          ..isOnline = false;
        await phone.settle();
        expect(phone.open.sync, RoundSync.offline);
        expect(
          await phone.meeting.run(const SetGuests(<String>['Mia'])),
          isFalse,
        );
        expect(phone.open.failure, isA<RallyOffline>());
        expect(phone.open.snapshot!.id, meeting.id);

        device.isOnline = true;
        await phone.settle();
        expect(phone.open.sync, RoundSync.live);
      },
    );

    test(
      'abgesagt, während man etwas anderes spielt: das Spiel bleibt',
      () async {
        final RoundSnapshot meeting = await game.openPlanned(
          tom,
          settings: _phones,
        );
        final RallyPlayer eva = await game.joined('Eva', meeting);
        final RoundSnapshot other = await game.open(eva);
        final _Phone phone = _Phone(eva);
        await phone.settle();
        await phone.meeting.open(meeting.id);
        tom.round = meeting.id;
        await tom.act(const CancelRound());
        await phone.settle();
        expect(phone.open.snapshot!.state, RoundState.cancelled);
        expect(phone.round!.id, other.id);
        expect(await phone.meetings(), isEmpty);
      },
    );
  });

  group('beitreten:', () {
    test('ein Teamhandy braucht keinen Namen, eine Person schon', () async {
      final RoundSnapshot meeting = await game.openPlanned(
        tom,
        settings: _phones,
      );
      final _Phone phone = _Phone(await game.guest('Gast'));
      await phone.settle();
      final RoundJoinNotifier form = phone.container.read(
        roundJoinProvider.notifier,
      )..type(meeting.code!.value);
      await phone.settle();
      expect(phone.container.read(roundJoinProvider).needsName, isFalse);
      expect(await form.join(), isTrue);
      expect(phone.round, isNull);
      expect(phone.open.snapshot!.id, meeting.id);
    });
  });

  group('anlegen:', () {
    test('die Zahl der Teams folgt der Liste, bis man selbst wählt', () async {
      final SavedPlan plan = await game.plan(tom);
      final _Phone phone = _Phone(tom);
      final RoundPlanningNotifier form = phone.planning..choosePlan(plan);
      expect(phone.form.title, 'Geburtstag');
      form.setGuests(<String>[for (int i = 0; i < 13; i++) 'Gast $i']);
      expect(phone.form.teamCount, 3);
      form
        ..chooseTeams(5)
        ..setGuests(const <String>['Mia']);
      expect(phone.form.teamCount, 5);
    });

    test(
      'ohne Namen geht nichts hinaus, danach steht die Verabredung offen',
      () async {
        final SavedPlan plan = await game.plan(tom);
        final _Phone phone = _Phone(tom);
        expect((await phone.plans()).single.id, plan.id);
        final RoundPlanningNotifier form = phone.planning..choosePlan(plan);
        expect(await form.create(), isNull);
        form
          ..rename('Tom')
          ..chooseAppointment(game.inDays(3, minute: 14 * 60))
          ..setGuests(const <String>['Mia', 'Paul']);
        final RoundSnapshot opened = (await form.create())!;
        expect(phone.open.snapshot!.id, opened.id);
        expect(
          opened.planned!.settings.appointment,
          game.inDays(3, minute: 840),
        );
        expect(opened.planned!.guests, hasLength(2));
      },
    );

    test('ein vergangener Tag und ein verbotener Titel kommen als Grund '
        'zurück', () async {
      final SavedPlan plan = await game.plan(tom);
      final _Phone phone = _Phone(tom);
      final RoundPlanningNotifier form = phone.planning
        ..choosePlan(plan)
        ..rename('Tom')
        ..chooseAppointment(game.inDays(-1));
      expect(await form.create(), isNull);
      expect(phone.form.failure, isA<AppointmentPast>());
      form
        ..chooseAppointment(null)
        ..retitle('fuck');
      expect(await form.create(), isNull);
      expect(phone.form.failure, isA<NameNotAllowed>());
    });

    test('Namen: aus dem Chat eingefügt, doppelt, zu lang', () {
      expect(guestNamesIn(' Mia, Paul ;\nLea S.\n,'), <String>[
        'Mia',
        'Paul',
        'Lea S.',
      ]);
      const List<String> guests = <String>['Zoé'];
      expect(guestProblemOf('zoe', guests), GuestProblem.twice);
      expect(guestProblemOf('?', guests), GuestProblem.unreadable);
      expect(guestProblemOf('a' * 40, guests), GuestProblem.tooLong);
      expect(guestProblemOf('Mia', guests), isNull);
      expect(
        guestProblemOf('Mia', <String>[for (int i = 0; i < 60; i++) 'G$i']),
        GuestProblem.full,
      );
    });
  });
}

/// Ein Handy mit der ganzen Anwendungsschicht.
class _Phone {
  _Phone(RallyPlayer player) {
    container = ProviderContainer(
      overrides: [
        rallyRoundsProvider.overrideWithValue(player.phone),
        rallyPlansProvider.overrideWithValue(player.phone as RallyPlans),
        roundClockProvider.overrideWithValue(
          (DateTime serverNow) =>
              RoundClock(serverNow, elapsed: () => Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(currentRoundProvider, (_, _) {})
      ..listen(openAppointmentProvider, (_, _) {})
      ..listen(roundJoinProvider, (_, _) {})
      ..listen(roundPlanningProvider, (_, _) {});
  }

  late final ProviderContainer container;

  RoundSnapshot? get round => container.read(currentRoundProvider).snapshot;
  CurrentRoundNotifier get own => container.read(currentRoundProvider.notifier);
  OpenAppointment get open => container.read(openAppointmentProvider);
  OpenAppointmentNotifier get meeting =>
      container.read(openAppointmentProvider.notifier);
  RoundPlanning get form => container.read(roundPlanningProvider);
  RoundPlanningNotifier get planning =>
      container.read(roundPlanningProvider.notifier);

  Future<List<RoundSnapshot>> meetings() =>
      container.refresh(appointmentsProvider.future);
  Future<List<SavedPlan>> plans() =>
      container.read(playablePlansProvider.future);

  void background() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.paused);
  void foreground() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.resumed);

  Future<void> settle() => pumpEventQueue();
}
