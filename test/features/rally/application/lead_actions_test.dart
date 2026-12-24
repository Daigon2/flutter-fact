import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/news_reading.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/lead_forecast.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';

const AdjustPoints _taxi = AdjustPoints(
  1,
  PointsAdjustment(-50, 'Mit dem Taxi gefahren'),
);

void main() {
  late PlannedGame game;
  late RallyPlayer tom;
  late List<RallyPlayer> teams;
  setUp(() async {
    game = PlannedGame(InMemoryRallyWorld());
    tom = await game.account('Tom');
    final RoundSnapshot planned = await game.openPlanned(
      tom,
      settings: const RoundSettings(title: 'Geburtstag', teamCount: 2),
    );
    teams = <RallyPlayer>[
      await game.joined('Eva', planned),
      await game.joined('Ben', planned),
    ];
    await teams.first.act(const ChooseTeam(1));
    await teams.last.act(const ChooseTeam(2));
  });

  Future<List<PointsAdjustment>> booked() async =>
      (await tom.appointment()).planned!.lead!.team(1)!.adjustments;

  group('T132: eine verlorene Antwort bucht nicht doppelt,', () {
    test('auch wenn die Leitung dazwischen etwas anderes tut', () async {
      await tom.start();
      final AppPhone phone = AppPhone(tom)
        ..container.listen(openAppointmentProvider, (_, _) {});
      final OpenAppointmentNotifier meeting = phone.container.read(
        openAppointmentProvider.notifier,
      );
      await meeting.open(tom.round);
      tom.fake.loseNextReply();
      expect(await meeting.run(_taxi), isFalse);
      expect(
        phone.container.read(openAppointmentProvider).failure,
        isA<RallyOffline>(),
      );
      expect(await meeting.run(const ExtendTime(1)), isFalse);
      expect(await meeting.run(_taxi), isTrue);
      expect(await booked(), hasLength(1));
      // Danach meint derselbe Druck eine neue.
      expect(await meeting.run(_taxi), isTrue);
      expect(await booked(), hasLength(2));
    });

    test('mit eigenem Team ebenso, und Hin und Her bleibt möglich', () async {
      await teams.first.act(const LeaveRound());
      await tom.act(const ChooseTeam(1));
      await tom.start();
      final AppPhone phone = AppPhone(tom);
      await phone.settle();
      const RoundAction out = SetExcluded(1, isExcluded: true);
      for (final RoundAction action in <RoundAction>[_taxi, out]) {
        tom.fake.loseNextReply();
        await expectLater(
          phone.actions.perform(action),
          throwsA(isA<RallyOffline>()),
        );
      }
      await phone.actions.perform(const SetExcluded(1, isExcluded: false));
      await phone.actions.perform(out);
      await phone.actions.perform(_taxi);
      final LeadTeam own = (await tom.look()).planned!.lead!.team(1)!;
      expect(own.isExcluded, isTrue);
      expect(own.adjustments, hasLength(1));
    });
  });

  group('Neuigkeiten:', () {
    test('die App war zu, die Nachricht ist beim Öffnen da', () async {
      await tom.start();
      await tom.act(const SendMessage.phrase(LeadPhrase.toFinish));
      await tom.act(const CloseStation(1));
      final AppPhone phone = AppPhone(teams.first);
      await phone.settle();
      expect(unreadNews(phone.round.snapshot!, null), hasLength(2));
    });

    test('ohne Netz weggetippt ist weggetippt, und die Leitung erfährt es '
        'später', () async {
      await tom.start();
      final RallyPlayer eva = teams.first;
      final AppPhone phone = AppPhone(eva)
        ..container.listen(newsReadingProvider, (_, _) {});
      await phone.settle();
      await tom.act(const SendMessage.text('Pizza ist da'));
      await phone.settle();
      List<RoundNews> unread() => unreadNews(
        phone.round.snapshot!,
        phone.container.read(newsReadingProvider),
      );
      expect(unread(), hasLength(1));

      eva.fake.isOnline = false;
      await phone.settle();
      phone.container
          .read(newsReadingProvider.notifier)
          .read(eva.round, unread().last.no);
      await phone.settle();
      expect(unread(), isEmpty);
      Future<Set<int>> readBy() async =>
          (await tom.appointment()).planned!.lead!.message!.readBy;
      expect(await readBy(), isEmpty);

      eva.fake.isOnline = true;
      await phone.settle();
      expect(await readBy(), <int>{1});
      expect(phone.round.sync, RoundSync.live);
    });

    test('eine Antwort an der geschlossenen Station sagt warum', () async {
      await tom.start();
      final RallyPlayer eva = teams.first;
      final AppPhone phone = AppPhone(eva);
      await phone.settle();
      final int first = phone.round.snapshot!.currentStation!.no;
      eva.fake.isOnline = false;
      phone.actions.arrive(first, ArrivalKind.located);
      phone.answer(first);
      await phone.settle();
      await tom.act(CloseStation(first));
      eva.fake.isOnline = true;
      await phone.settle();
      await phone.actions.sendWaiting();
      expect(phone.queue.notices, <ActionNotice>[StationWasShut(first)]);
      expect(phone.queue.waiting, isEmpty);
    });
  });

  test('die Schätzung zählt Weg und Fragen, fertig heißt null', () {
    // Ein Kilometer nach Norden, Luftlinie.
    const RoundPoint start = RoundPoint(48, 11);
    const RoundPoint end = RoundPoint(48.0089932, 11);
    const LeadSight lead = LeadSight(
      audience: RallyAudience.adults,
      stations: <LeadStation>[
        LeadStation(no: 1, place: 'A', point: start, isClosed: false),
        LeadStation(no: 2, place: 'B', point: end, isClosed: false),
      ],
      teams: <LeadTeam>[
        LeadTeam(no: 1, open: <int>[1, 2]),
        LeadTeam(no: 2, open: <int>[2]),
        LeadTeam(no: 3, open: <int>[]),
      ],
    );
    // 1,3 km Weg bei 4 km/h sind 19,5 Minuten, dazu zweimal 4.
    expect(forecastFor(lead, lead.teams[0]).inSeconds, closeTo(1650, 5));
    expect(forecastFor(lead, lead.teams[2]), Duration.zero);
    expect(teamsShortOf(lead, const Duration(minutes: 20)), <int>[1]);
    expect(teamsShortOf(lead, const Duration(minutes: 3)), <int>[1, 2]);
  });
}
