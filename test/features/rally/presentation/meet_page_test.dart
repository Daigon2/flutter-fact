import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/meet_page.dart';
import 'package:fact_app/features/rally/presentation/pages/plan_round_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_guest.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/setup_phone.dart';

const List<String> _six = <String>['Mia', 'Paul', 'Lea', 'Tim', 'Ida', 'Emil'];

void main() {
  late PlannedGame game;
  late RallyPlayer tom;
  late List<String> events;
  setUp(() async {
    game = PlannedGame(InMemoryRallyWorld());
    tom = await game.account('Tom');
    events = <String>[];
  });

  RoundSettings settings({
    int teams = 2,
    int? days = 0,
    RoundNaming naming = RoundNaming.teams,
    TeamAssignment assignment = TeamAssignment.draw,
  }) => RoundSettings(
    title: 'Lauras Geburtstag',
    teamCount: teams,
    appointment: days == null ? null : game.inDays(days, minute: 16 * 60),
    naming: naming,
    assignment: assignment,
  );

  Future<ProviderContainer> show(
    WidgetTester tester,
    RallyPlayer player,
    RoundSnapshot round, {
    PhoneLook look = const PhoneLook(),
    List<Override> overrides = const <Override>[],
  }) => showRallyPage(
    tester,
    SetupPhone.of(player),
    MeetPage(
      round: round.id,
      onClose: () => events.add('close'),
      onShowRound: () => events.add('round'),
    ),
    look: look,
    overrides: overrides,
  );

  group('T144: die Leitung am Treffpunkt', () {
    testWidgets('abhaken, auslosen, umsetzen, Handys verbinden, starten', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
        guests: _six,
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      final RallyPlayer ben = await game.joined('Ben', round);
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.goKey));

      // Zwei schnelle Tipps, beide kommen an.
      await tester.ensureVisible(find.text('Mia'));
      await tester.tap(find.text('Mia'));
      await tester.tap(find.text('Paul'));
      await tester.pumpAndSettle();
      expect(find.text('4 von 6 sind da'), findsOneWidget);
      expect(
        <String>[
          for (final RoundGuest guest
              in (await tom.appointment()).planned!.guests)
            if (!guest.isThere) guest.name,
        ],
        <String>['Mia', 'Paul'],
      );

      await tapRound(tester, find.byKey(MeetHost.nextKey));
      List<RoundGuest> there(RoundSnapshot now) => <RoundGuest>[
        for (final RoundGuest guest in now.planned!.guests)
          if (guest.team != null) guest,
      ];
      expect(there(await tom.appointment()), hasLength(4));
      expect(find.text('Mia'), findsNothing);

      final RoundGuest lea = there(
        await tom.appointment(),
      ).firstWhere((RoundGuest guest) => guest.name == 'Lea');
      final int other = 3 - lea.team!;
      await tapRound(tester, find.text('Lea'));
      expect(find.text('Wohin mit Lea?'), findsOneWidget);
      await tapRound(tester, find.byKey(MeetHostSheet.teamKey(other)));
      expect(find.byType(StepSheet), findsNothing);
      expect(
        there(
          await tom.appointment(),
        ).firstWhere((RoundGuest guest) => guest.name == 'Lea').team,
        other,
      );

      await tapRound(tester, find.byKey(MeetHost.nextKey));
      expect(find.text('0 von 2 Teams haben ein Handy'), findsOneWidget);
      await tapRound(tester, find.byKey(MeetHost.nextKey));
      expect(find.textContaining('mindestens zwei Teams'), findsOneWidget);

      await eva.act(const ChooseTeam(1));
      await tester.pumpAndSettle();
      expect(find.text('1 von 2 Teams hat ein Handy'), findsOneWidget);
      await ben.act(const ChooseTeam(2));
      await tester.pumpAndSettle();
      expect(find.text('Alle Teams sind bereit'), findsOneWidget);
      await tapRound(tester, find.byKey(MeetHost.nextKey));
      expect((await eva.look()).state, RoundState.running);
      expect(find.text('Die Rallye läuft'), findsOneWidget);
      expect(events, isEmpty);
    });

    testWidgets('ein Team ohne Handy: erst fragen, dann ohne es starten', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(teams: 3),
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      await eva.act(const ChooseTeam(3));
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.goKey));

      // Das eigene Handy spielt mit.
      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.mine)));
      expect(find.byKey(MeetHostSheet.teamKey(3)), findsNothing);
      await tapRound(tester, find.byKey(MeetHostSheet.teamKey(1)));

      await tapRound(tester, find.byKey(MeetHost.nextKey));
      expect(find.text('Ohne Füchse starten?'), findsOneWidget);
      expect((await tom.appointment()).state, RoundState.open);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await tom.look()).teams, hasLength(2));
      expect(events, <String>['round']);
    });

    testWidgets('mit einem Gast steht da kein „Alle 1“ (P146)', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
        guests: <String>['Eva'],
      );
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.goKey));
      expect(find.text('Eine Person ist da'), findsOneWidget);
    });

    testWidgets('eigene Handys: wer lange weg war, fehlt, und Beitritte '
        'stehen in der Liste', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(naming: RoundNaming.people, days: 2),
        guests: <String>['Eva', 'Ben', 'Ida'],
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      await game.joined('Ben', round);
      await game.pass(const Duration(days: 2));
      await eva.act(const EnterRound());
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.goKey));
      expect(find.text('1 von 2 sind da'), findsOneWidget);
      expect(find.textContaining('Ida'), findsOneWidget);

      await tapRound(tester, find.text('Ben').last);
      await tapRound(tester, find.byKey(MeetHost.nextKey));
      await tapRound(tester, find.byKey(MeetHost.nextKey));
      expect((await eva.look()).state, RoundState.running);
      expect(find.text('Die Rallye läuft'), findsOneWidget);
    });
  });

  group('die Leitung vorher', () {
    testWidgets('verschickt eine Einladung, in der alles steht', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 5),
      );
      final _Sharer sharer = _Sharer();
      await show(
        tester,
        tom,
        round,
        overrides: <Override>[linkSharerProvider.overrideWithValue(sharer)],
      );
      expect(find.text('In 5 Tagen'), findsOneWidget);
      await tapRound(tester, find.byKey(RoundCodeCard.shareKey));
      expect(sharer.text, contains('Lauras Geburtstag'));
      expect(sharer.text, contains('Donnerstag, 21. Januar 2027'));
      expect(sharer.text, contains('16:00 Uhr'));
      expect(sharer.text, contains('Marienplatz'));
      expect(sharer.text, contains(round.code!.value));
    });

    testWidgets('ändert Termin, Liste und Teams im selben Frageblatt', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 5),
      );
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.when)));
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(1)));
      await tapRound(tester, find.byKey(MeetHostSheet.doneKey));
      expect(find.text('Morgen'), findsOneWidget);

      // E-869: Beim Ändern zählt die Uhr der Stadt genauso, es ist 15 Uhr.
      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.when)));
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(0)));
      expect(find.byKey(WhenQuestion.timeKey(14 * 60)), findsNothing);
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(18 * 60)));
      await tapRound(tester, find.byKey(MeetHostSheet.doneKey));
      expect(
        (await tom.appointment()).planned!.settings.appointment,
        game.inDays(0, minute: 18 * 60),
      );

      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.guests)));
      await tester.enterText(
        find.byKey(GuestsQuestion.fieldKey),
        'Mia, Paul, mia',
      );
      await tapRound(tester, find.byKey(MeetHostSheet.doneKey));
      // Ein doppelter Name bleibt im Feld und sagt, warum.
      expect(find.textContaining('mia steht schon da'), findsOneWidget);
      await tester.enterText(find.byKey(GuestsQuestion.fieldKey), 'Lea');
      await tester.pumpAndSettle();
      await tapRound(tester, find.byKey(MeetHostSheet.doneKey));

      await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.teams)));
      await tapRound(tester, find.byKey(TeamsQuestion.countKey(4)));
      await tapRound(tester, find.byKey(MeetHostSheet.doneKey));

      final PlannedRound now = (await tom.appointment()).planned!;
      expect(now.settings.appointment, game.inDays(0, minute: 18 * 60));
      expect(now.guests.map((RoundGuest g) => g.name), <String>[
        'Mia',
        'Paul',
        'Lea',
      ]);
      expect(now.settings.teamCount, 4);
    });

    testWidgets('sagt ab und liest es nicht noch einmal', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 5),
      );
      await show(tester, tom, round);
      await tapRound(tester, find.byKey(MeetHost.endKey));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(events, <String>['close']);
      expect(await tom.phone.appointments(), isEmpty);
      expect(await tom.phone.current(), isNull);
    });

    testWidgets('E-958: ohne Termin steht das Wort in der Zeile nur einmal', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: null),
      );
      await show(tester, tom, round);
      final Finder row = find.byKey(MeetHost.rowKey(MeetEdit.when));
      expect(
        find.descendant(of: row, matching: find.text('Steht noch nicht fest')),
        findsOneWidget,
      );
      // Oben auf der Karte steht der Satz für sich.
      expect(find.text('Termin steht noch nicht fest'), findsOneWidget);
    });

    testWidgets('ein Termin, der vorbei ist, steht als solcher da', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 1),
      );
      await game.pass(const Duration(days: 3));
      await show(tester, tom, round);
      expect(find.text('Der Termin ist vorbei'), findsOneWidget);
      expect(find.textContaining('Wähl einen neuen Tag'), findsOneWidget);
    });
  });

  testWidgets('T122: gilt am Handy eine andere Zeit, steht dabei, dass die der '
      'Stadt gemeint ist', (tester) async {
    final RoundSnapshot real = await game.openPlanned(
      tom,
      settings: settings(days: 2),
    );
    final Duration here = real.serverNow.toLocal().timeZoneOffset;
    for (final Duration away in const <Duration>[
      Duration.zero,
      Duration(hours: 6),
    ]) {
      await showRallyPage(
        tester,
        SetupPhone.of(tom),
        Material(
          child: AppointmentCard(
            strings: AppStrings.of(AppLanguage.de),
            round: RoundSnapshot(
              id: real.id,
              version: real.version,
              serverNow: real.serverNow,
              state: real.state,
              cityId: real.cityId,
              startPoint: real.startPoint,
              limit: null,
              teamCount: real.teamCount,
              stationCount: real.stationCount,
              createdAt: real.createdAt,
              members: real.members,
              planned: PlannedRound(
                settings: real.planned!.settings,
                place: 'Broadway',
                cityOffset: here + away,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('16:00 Uhr'), findsOneWidget);
      expect(
        find.text('Uhrzeit am Treffpunkt'),
        away == Duration.zero ? findsNothing : findsOneWidget,
      );
    }
  });

  group('eingeladen', () {
    testWidgets('das Teamhandy wartet aufs Los, wählt und geht mit ins Spiel', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
        guests: _six,
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      final RallyPlayer ben = await game.joined('Ben', round);
      await show(tester, eva, round);
      expect(find.text('Gleich wird gelost'), findsOneWidget);
      expect(shownText(tester), isNot(contains('Mia')));

      await tom.act(const DrawTeams());
      await ben.act(const ChooseTeam(1));
      await tester.pumpAndSettle();
      // Das erste ist vergeben.
      await tapRound(tester, find.byKey(MeetGuest.teamKey(1)));
      expect((await eva.appointment()).me.team, isNull);
      await tapRound(tester, find.byKey(MeetGuest.teamKey(2)));
      expect(find.text('Dieses Handy spielt für'), findsOneWidget);
      final RoundSnapshot mine = await eva.appointment();
      expect(mine.planned!.guests, hasLength(3));
      expect(
        find.textContaining(mine.planned!.guests.first.name),
        findsOneWidget,
      );

      await tom.act(const StartRound());
      await tester.pumpAndSettle();
      expect(events, <String>['round']);
    });

    testWidgets('bei Kindern bleiben die Namen bei der Leitung (J293)', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
        guests: _six,
        audience: RallyAudience.kids,
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      await tom.act(const DrawTeams());
      await eva.act(const ChooseTeam(1));
      await show(tester, eva, round);
      for (final String name in _six) {
        expect(find.textContaining(name), findsNothing);
      }
    });

    testWidgets('das Ersatzhandy: erst vertröstet, dann mit Rückfrage', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      final RallyPlayer ben = await game.joined('Ben', round);
      await eva.act(const ChooseTeam(1));
      await ben.act(const ChooseTeam(2));
      await tom.act(const StartRound());
      final RallyPlayer ida = await game.joined('Ida', round);
      await show(tester, ida, round);
      await tapRound(tester, find.byKey(MeetGuest.teamKey(1)));
      expect(find.textContaining('in drei Minuten'), findsOneWidget);

      await game.pass(RoundRules.leadSilence);
      await tapRound(tester, find.byKey(MeetGuest.teamKey(1)));
      expect(find.text('Löwen übernehmen?'), findsOneWidget);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect((await ida.look()).me.team, 1);
      expect(events, <String>['round']);
    });

    testWidgets('spielt gerade woanders: der Weg dorthin steht da', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(naming: RoundNaming.people),
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      await game.joined('Ben', round);
      await game.joined('Ida', round);
      await game.open(eva);
      tom.round = round.id;
      await tom.act(const StartRound());
      await show(tester, eva, round);
      await tapRound(tester, find.text('Zur anderen Runde'));
      expect(events, <String>['round']);
    });

    testWidgets('doch nicht dabei', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 3),
      );
      final RallyPlayer eva = await game.joined('Eva', round);
      await show(tester, eva, round);
      await tapRound(tester, find.byKey(MeetGuest.leaveKey));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(events, <String>['close']);
      expect(await eva.phone.appointments(), isEmpty);
    });

    testWidgets('eine Verabredung, die es nicht gibt', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(),
      );
      await show(tester, await game.account('Eve'), round);
      expect(find.text('Diese Rallye gibt es nicht mehr.'), findsOneWidget);
      await tapRound(tester, find.byKey(MeetPage.okKey));
      expect(events, <String>['close']);
    });
  });

  group('beitreten', () {
    Future<void> join(WidgetTester tester, RallyPlayer player, String code) =>
        showRallyPage(
          tester,
          SetupPhone.of(player),
          JoinRoundPage(
            cityName: (CityId _) => 'München',
            placeNear: (RoundPoint _) => 'Hofgarten',
            onClose: () {},
            onShowRound: () => events.add('round'),
            onShowAppointment: (RoundId id) => events.add('meet ${id.value}'),
            onSignIn: () {},
            initialCode: code,
            nameSuggestion: player.person.name,
          ),
        );

    testWidgets('ein Teamhandy sieht Titel und Termin, einen Namen will '
        'niemand', (tester) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 2),
      );
      await join(tester, await game.guest('Gast'), round.code!.value);
      expect(find.text('Lauras Geburtstag'), findsOneWidget);
      expect(find.textContaining('18. Januar 2027'), findsOneWidget);
      expect(find.byKey(RoundNameField.inputKey), findsNothing);
      await tapRound(tester, find.byKey(JoinRoundPage.joinKey));
      expect(events, <String>['meet ${round.id.value}']);
    });

    testWidgets('mitten in einer anderen Runde kann man sich verabreden', (
      tester,
    ) async {
      final RoundSnapshot round = await game.openPlanned(
        tom,
        settings: settings(days: 2, naming: RoundNaming.people),
      );
      final RallyPlayer eva = await game.account('Eva');
      final RoundSnapshot other = await game.open(eva);
      await join(tester, eva, round.code!.value);
      expect(find.byKey(JoinRoundPage.switchKey), findsNothing);
      await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
      await tapRound(tester, find.byKey(JoinRoundPage.joinKey));
      expect(events, <String>['meet ${round.id.value}']);
      expect((await eva.look()).id, other.id);
    });
  });

  group('anlegen', () {
    // In der Stadt ist es eine Stunde später.
    late DateTime now;
    setUp(() => now = DateTime.utc(2027, 1, 16, 14));

    Future<void> plan(
      WidgetTester tester, {
      PhoneLook look = const PhoneLook(),
      PlanId? id,
    }) => showRallyPage(
      tester,
      SetupPhone.of(tom),
      PlanRoundPage(
        plan: id,
        clock: () => now,
        nameSuggestion: 'Tom',
        onClose: () => events.add('close'),
        onCreated: (RoundId id) => events.add(id.value),
      ),
      look: look,
      overrides: <Override>[
        rallyPlansProvider.overrideWithValue(tom.phone as RallyPlans),
      ],
    );

    /// Ein Plan, wie ihn der Planer speichert, neben einem anderen.
    Future<SavedPlan> answered(RoundAppointment appointment) async {
      final SavedPlan base = await game.plan(tom);
      return (tom.phone as RallyPlans).create(
        base.plan.copyWith(
          settings: PlanSettings(
            teamCount: 5,
            people: 20,
            naming: RoundNaming.people,
            appointment: appointment,
          ),
        ),
        'vom-planer',
      );
    }

    testWidgets('fünf Fragen, dann steht die Verabredung', (tester) async {
      await game.plan(tom);
      await plan(tester);
      expect(find.text('Wer braucht ein Handy?'), findsOneWidget);
      await tapRound(
        tester,
        find.byKey(PhonesQuestion.keyOf(RoundNaming.teams)),
      );
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(2)));
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(14 * 60)));
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      await tester.enterText(
        find.byKey(GuestsQuestion.fieldKey),
        <String>[for (int i = 1; i <= 13; i++) 'Gast $i'].join('\n'),
      );
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));

      final RoundSnapshot made = (await tom.phone.appointments()).single;
      expect(events, <String>[made.id.value]);
      final PlannedRound planned = made.planned!;
      expect(planned.settings.title, 'Geburtstag');
      expect(planned.settings.teamCount, 3);
      expect(planned.settings.appointment, game.inDays(2, minute: 14 * 60));
      expect(planned.guests, hasLength(13));
      expect(made.me.name, 'Tom');
    });

    testWidgets('vom Planer: Handys, Termin und Teams sind schon beantwortet', (
      tester,
    ) async {
      final SavedPlan made = await answered(game.inDays(3, minute: 15 * 60));
      await plan(tester, id: made.id);
      expect(find.text('Wer kommt?'), findsOneWidget);
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('Wie heißt eure Rallye?'), findsOneWidget);
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));

      final PlannedRound planned =
          (await tom.phone.appointments()).single.planned!;
      expect(planned.settings.teamCount, 5);
      expect(planned.settings.naming, RoundNaming.people);
      expect(planned.settings.appointment, game.inDays(3, minute: 15 * 60));
    });

    testWidgets('vom Planer mit einem Termin, der vorbei ist: Nur nach dem '
        'fragt sie noch einmal', (tester) async {
      final SavedPlan made = await answered(game.inDays(-1));
      await plan(tester, id: made.id);
      expect(find.text('Wann trefft ihr euch?'), findsOneWidget);
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(1)));
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('Wer kommt?'), findsOneWidget);
    });

    testWidgets(
      'E-869: vom Planer, und die Uhrzeit verstreicht unterwegs: Dann '
      'fragt die Seite doch nach dem Termin',
      (tester) async {
        final SavedPlan made = await answered(game.inDays(0, minute: 16 * 60));
        await plan(tester, id: made.id);
        expect(find.text('Wer kommt?'), findsOneWidget);
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        now = now.add(const Duration(hours: 2));
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        expect(find.text('Wann trefft ihr euch?'), findsOneWidget);
        await tapRound(tester, find.byKey(WhenQuestion.dayKey(1)));
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        expect(find.text('Wer kommt?'), findsOneWidget);
      },
    );

    testWidgets(
      'E-869: vom Planer mit einer Uhrzeit von heute, die vorbei ist: '
      'Die Seite fragt gleich danach',
      (tester) async {
        final SavedPlan made = await answered(game.inDays(0, minute: 10 * 60));
        await plan(tester, id: made.id);
        expect(find.text('Wann trefft ihr euch?'), findsOneWidget);
      },
    );

    Future<void> askWhen(WidgetTester tester) async {
      await game.plan(tom);
      await plan(tester);
      await tapRound(
        tester,
        find.byKey(PhonesQuestion.keyOf(RoundNaming.teams)),
      );
    }

    bool isChosen(WidgetTester tester, Key chip) =>
        tester.widget<MeetChip>(find.byKey(chip)).isChosen;

    Set<int> hoursOffered(WidgetTester tester) => <int>{
      for (int hour = 0; hour < 24; hour++)
        if (find.byKey(WhenQuestion.timeKey(hour * 60)).evaluate().isNotEmpty)
          hour,
    };

    Future<void> enterTime(WidgetTester tester, String hour) async {
      await tapRound(tester, find.byKey(WhenQuestion.otherTimeKey));
      await tester.enterText(
        find
            .descendant(
              of: find.byType(TimePickerDialog),
              matching: find.byType(TextField),
            )
            .first,
        hour,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets('„Weiter ohne Liste“ steht nur da, solange nichts getippt ist '
        '(P146)', (tester) async {
      await askWhen(tester);
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('Weiter ohne Liste'), findsOneWidget);
      await tester.enterText(find.byKey(GuestsQuestion.fieldKey), 'Mia');
      await tester.pump();
      expect(find.text('Weiter ohne Liste'), findsNothing);
      await tester.enterText(find.byKey(GuestsQuestion.fieldKey), ' ');
      await tester.pump();
      expect(find.text('Weiter ohne Liste'), findsOneWidget);
    });

    testWidgets('E-869: heute stehen nur Uhrzeiten da, die noch kommen', (
      tester,
    ) async {
      await askWhen(tester);
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(1)));
      expect(hoursOffered(tester), <int>{10, 11, 14, 16, 18});
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(10 * 60)));
      // 15 Uhr in der Stadt. Die Zehn von morgen gilt heute nicht mehr.
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(0)));
      expect(hoursOffered(tester), <int>{16, 18});
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      for (int i = 0; i < 3; i++) {
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      }
      expect(
        (await tom.phone.appointments()).single.planned!.settings.appointment,
        game.inDays(0),
      );
    });

    testWidgets('E-869: abends sagt die Seite es, eine eigene Uhrzeit geht '
        'noch, eine vergangene nicht', (tester) async {
      // Das Handy steht auf zwölf Stunden, Deutsch zeigt trotzdem 24 (P146).
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = false;
      addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
      now = DateTime.utc(2027, 1, 16, 18, 25);
      await askWhen(tester);
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(0)));
      expect(hoursOffered(tester), isEmpty);
      expect(find.textContaining('für heute schon vorbei'), findsOneWidget);

      tester.view.physicalSize =
          const Size(400, 480) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      await enterTime(tester, '10');
      final Finder past = find.textContaining('am Treffpunkt schon vorbei');
      expect(past, findsOneWidget);
      expect(find.text('10:00'), findsNothing);
      // Der Satz ist ganz zu lesen und steckt nicht hinter „Weiter“ (P146).
      expect(
        tester.getBottomLeft(past).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(PlanRoundPage.nextKey)).dy,
        ),
      );

      // Vorgeschlagen ist die nächste volle Stunde.
      await enterTime(tester, '20');
      expect(find.textContaining('am Treffpunkt schon vorbei'), findsNothing);
      expect(find.text('20:00'), findsOneWidget);
      // Wer eine genommen hat, braucht den Rat nicht mehr (P146).
      expect(find.textContaining('für heute schon vorbei'), findsNothing);
    });

    testWidgets('E-869: Wer die Seite lange offen lässt, kommt mit einer '
        'vergangenen Uhrzeit nicht weiter', (tester) async {
      await askWhen(tester);
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(0)));
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(16 * 60)));
      now = now.add(const Duration(hours: 1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(hoursOffered(tester), <int>{18});
      expect(find.textContaining('am Treffpunkt schon vorbei'), findsOneWidget);
      // E-958: Was nicht mehr geht, sieht auch nicht gewählt aus.
      expect(find.text('16:00'), findsNothing);
      expect(isChosen(tester, WhenQuestion.otherTimeKey), isFalse);
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('Wann trefft ihr euch?'), findsOneWidget);

      // Auch wer schon zwei Fragen weiter war, landet wieder hier.
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(18 * 60)));
      for (int i = 0; i < 3; i++) {
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      }
      now = now.add(const Duration(hours: 2));
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('Wann trefft ihr euch?'), findsOneWidget);
      expect(find.textContaining('am Treffpunkt schon vorbei'), findsOneWidget);
      expect(await tom.phone.appointments(), isEmpty);
    });

    testWidgets('E-869: Geht die Uhr des Handys nach, lehnt der Server ab, und '
        'der Hinweis geht mit der nächsten Antwort weg', (tester) async {
      now = now.subtract(const Duration(hours: 3));
      await askWhen(tester);
      await tapRound(tester, find.byKey(WhenQuestion.dayKey(0)));
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(14 * 60)));
      for (int i = 0; i < 4; i++) {
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      }
      expect(find.text('Wann trefft ihr euch?'), findsOneWidget);
      expect(find.textContaining('am Treffpunkt schon vorbei'), findsOneWidget);
      expect(isChosen(tester, WhenQuestion.timeKey(14 * 60)), isFalse);
      await tapRound(tester, find.byKey(WhenQuestion.timeKey(16 * 60)));
      expect(find.textContaining('am Treffpunkt schon vorbei'), findsNothing);
      expect(isChosen(tester, WhenQuestion.timeKey(16 * 60)), isTrue);
    });

    testWidgets('zwei Pläne: erst welcher. Ein verbotener Name sagt es an '
        'Ort und Stelle', (tester) async {
      await game.plan(tom);
      final SavedPlan second = await game.plan(tom);
      await plan(tester);
      await tapRound(tester, find.byKey(PlanRoundPage.planKey(second.id)));
      await tapRound(
        tester,
        find.byKey(PhonesQuestion.keyOf(RoundNaming.people)),
      );
      for (int i = 0; i < 3; i++) {
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      }
      await tester.enterText(find.byKey(PlanRoundPage.titleKey), 'fuck');
      await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
      expect(find.text('So kann die Rallye nicht heißen.'), findsOneWidget);
      expect(events, isEmpty);
    });

    testWidgets('ohne fertigen Plan sagt die Seite, was fehlt', (tester) async {
      await plan(tester);
      expect(
        find.text('Dafür brauchst du zuerst eine fertige Rallye.'),
        findsOneWidget,
      );
    });

    for (final PhoneLook look in _looks) {
      testWidgets('T84: jede Frage, ${_nameOf(look)}', (tester) async {
        await game.plan(tom);
        await plan(tester, look: look);
        await expectReadable(tester);
        await tapRound(
          tester,
          find.byKey(PhonesQuestion.keyOf(RoundNaming.teams)),
        );
        await tapRound(tester, find.byKey(WhenQuestion.dayKey(2)));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        await tester.enterText(find.byKey(GuestsQuestion.fieldKey), 'Mia, Mia');
        await tapRound(tester, find.byKey(GuestsQuestion.addKey));
        await expectReadable(tester);
        await tester.enterText(find.byKey(GuestsQuestion.fieldKey), '');
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(PlanRoundPage.nextKey));
        await expectReadable(tester);
      });
    }
  });

  group('T84', () {
    for (final PhoneLook look in _looks) {
      testWidgets('die Leitung, ${_nameOf(look)}', (tester) async {
        final RoundSnapshot round = await game.openPlanned(
          tom,
          settings: settings(),
          guests: _six,
        );
        final RallyPlayer eva = await game.joined('Eva', round);
        await show(tester, tom, round, look: look);
        await expectReadable(tester);
        for (final MeetEdit edit in <MeetEdit>[
          MeetEdit.when,
          MeetEdit.guests,
          MeetEdit.phones,
          MeetEdit.teams,
        ]) {
          await tapRound(tester, find.byKey(MeetHost.rowKey(edit)));
          await expectReadable(tester);
          await tapRound(tester, find.byKey(MeetHostSheet.doneKey));
        }
        await tapRound(tester, find.byKey(MeetHost.goKey));
        await tapRound(tester, find.text('Mia'));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetHost.nextKey));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetHost.nextKey));
        await eva.act(const ChooseTeam(1));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.mine)));
        await expectReadable(tester);
      });

      testWidgets('eigene Handys und unterwegs, ${_nameOf(look)}', (
        tester,
      ) async {
        final RoundSnapshot round = await game.openPlanned(
          tom,
          settings: settings(
            naming: RoundNaming.people,
            assignment: TeamAssignment.choose,
          ),
        );
        final RallyPlayer eva = await game.joined('Eva', round);
        final RallyPlayer ben = await game.joined('Ben', round);
        await show(tester, tom, round, look: look);
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetHost.rowKey(MeetEdit.split)));
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetHostSheet.doneKey));
        await eva.act(const ChooseTeam(1));
        await ben.act(const ChooseTeam(2));
        await tom.act(const StartRound());
        await tester.pumpAndSettle();
        await expectReadable(tester);
      });

      testWidgets('eingeladen, ${_nameOf(look)}', (tester) async {
        final RoundSnapshot round = await game.openPlanned(
          tom,
          settings: settings(days: 3),
          guests: _six,
        );
        final RallyPlayer eva = await game.joined('Eva', round);
        await show(tester, eva, round, look: look);
        await expectReadable(tester);
        await tom.act(const DrawTeams());
        await tester.pumpAndSettle();
        await expectReadable(tester);
        await tapRound(tester, find.byKey(MeetGuest.teamKey(2)));
        await expectReadable(tester);
      });
    }
  });
}

const List<PhoneLook> _looks = <PhoneLook>[
  PhoneLook.worst,
  PhoneLook(size: Size(320, 568), textScale: 3),
];

String _nameOf(PhoneLook look) =>
    '${look.language == AppLanguage.de ? 'de' : 'en'}, '
    '${look.isDark ? 'dunkel' : 'hell'}';

class _Sharer implements LinkSharer {
  String text = '';

  @override
  Future<ShareOutcome> share(ShareMessage message) async {
    text = message.text;
    return ShareOutcome.opened;
  }
}
