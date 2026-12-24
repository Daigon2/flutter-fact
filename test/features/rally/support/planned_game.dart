/// Kurze Wege zu einer geplanten Runde, für den Vertrag und für die Seiten.
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';

import 'plans.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Ein [RallyGame] mit Plänen.
final class PlannedGame extends RallyGame {
  /// Spielt in [world].
  PlannedGame(PlanWorld super.world);

  @override
  PlanWorld get world => super.world as PlanWorld;

  /// Der Tag, an dem alle Welten beginnen: ein Samstag.
  static final DateTime today = DateTime.utc(2027, 1, 16);

  /// Ein Termin so viele [days] nach [today].
  RoundAppointment inDays(int days, {int? minute}) =>
      RoundAppointment(today.add(Duration(days: days)), minuteOfDay: minute);

  /// Ein Plan über [route], jede Station mit ihrem Rätsel. Die Nummern in
  /// [estimates] bekommen stattdessen eine Schätzfrage mit diesem Wert.
  RallyPlan planFor(
    List<TestStation> route, {
    String title = 'Geburtstag',
    RallyAudience audience = RallyAudience.adults,
    Map<int, PlanNumber> estimates = const <int, PlanNumber>{},
    SpeedBonus speed = SpeedBonus.low,
    bool opensOnSite = true,
  }) => planOf(
    <PlanStation>[
      for (final (int i, TestStation station) in route.indexed)
        PlanStation(
          place: FactPlace(station.factId),
          question: switch (estimates[i + 1]) {
            null => FactQuestion(station.puzzleId),
            final PlanNumber value => OwnQuestion(
              question: 'Wie hoch ist Nummer ${i + 1}?',
              solution: EstimateSolution(value),
            ),
          },
        ),
    ],
    title: title,
    audience: audience,
    city: world.city,
    speed: speed,
    opensOnSite: opensOnSite,
  );

  /// [owner] speichert einen Plan mit so vielen neuen [stations].
  Future<SavedPlan> plan(
    RallyPlayer owner, {
    int stations = 3,
    double legMeters = 150,
    RallyAudience audience = RallyAudience.adults,
    Map<int, PlanNumber> estimates = const <int, PlanNumber>{},
    SpeedBonus speed = SpeedBonus.low,
    bool opensOnSite = true,
  }) async {
    this.stations = await world.stations(stations, legMeters: legMeters);
    final RallyPlans plans = await world.plans(owner.person);
    return plans.create(
      planFor(
        this.stations,
        audience: audience,
        estimates: estimates,
        speed: speed,
        opensOnSite: opensOnSite,
      ),
      newOperationId(),
    );
  }

  /// [host] macht aus [plan] eine Verabredung.
  Future<RoundSnapshot> openPlan(
    RallyPlayer host,
    SavedPlan plan,
    RoundSettings settings, {
    List<String> guests = const <String>[],
    String? operation,
  }) async {
    final RoundSnapshot opened = await host.phone.openPlanned(
      PlannedRoundRequest(
        plan: plan.id,
        planVersion: plan.version,
        settings: settings,
        guests: guests,
        name: host.person.name,
      ),
      operation ?? newOperationId(),
    );
    round = host.round = opened.id;
    return opened;
  }

  /// Beides in einem.
  Future<RoundSnapshot> openPlanned(
    RallyPlayer host, {
    required RoundSettings settings,
    List<String> guests = const <String>[],
    RallyAudience audience = RallyAudience.adults,
    int stations = 3,
  }) async => openPlan(
    host,
    await plan(host, stations: stations, audience: audience),
    settings,
    guests: guests,
  );

  /// [lead] startet eine Rallye mit einem Handy je Team, das erste zuerst.
  /// Spielt [lead] selbst, dann für das erste Team.
  Future<List<RallyPlayer>> teamsOut(
    RallyPlayer lead,
    SavedPlan plan, {
    int teams = 2,
    Duration? limit = const Duration(minutes: 60),
    bool leadPlays = false,
    String title = 'Geburtstag',
  }) async {
    final RoundSnapshot planned = await openPlan(
      lead,
      plan,
      RoundSettings(title: title, teamCount: teams, limit: limit),
    );
    final List<RallyPlayer> phones = <RallyPlayer>[
      if (leadPlays) lead,
      for (int no = leadPlays ? 2 : 1; no <= teams; no++)
        await joined('Handy $no', planned),
    ];
    for (final (int i, RallyPlayer phone) in phones.indexed) {
      await phone.act(ChooseTeam(i + 1));
    }
    await lead.start();
    return phones;
  }

  /// Jemand mit Konto, schon beigetreten.
  Future<RallyPlayer> joined(String name, RoundSnapshot target) async {
    final RallyPlayer player = await account(name);
    await player.join(target);
    return player;
  }
}

/// Was man an einer Verabredung oft nachsieht und tut.
extension Appointments on RallyPlayer {
  /// Löst auf und beendet, ohne Halt an einem Schritt.
  Future<void> closeRally() async {
    await act(const StartReveal());
    await act(const EndRound());
  }

  /// Tippt [value] an der Schätzstation [station].
  Future<RoundReply> guess(int station, String value) async {
    await arrive(station);
    return act(
      AnswerStation(
        station,
        attempt: 1,
        languageCode: languageCode,
        answer: value,
      ),
    );
  }

  /// Der Stand der Verabredung in `round`.
  Future<RoundSnapshot> appointment() async => (await phone.appointments())
      .firstWhere((RoundSnapshot each) => each.id == round);
}

/// Kurz nachgesehen.
extension SeenRound on RoundSnapshot {
  /// Die Person, die [name] heißt.
  RoundMember named(String name) =>
      members.firstWhere((RoundMember member) => member.name == name);

  /// Wie viele in jedem Team sind.
  Map<int, int> get teamSizes {
    final Map<int, int> sizes = <int, int>{};
    for (final RoundMember member in present) {
      if (member.team case final int team) {
        sizes[team] = (sizes[team] ?? 0) + 1;
      }
    }
    return sizes;
  }
}

/// Zwei Teams statt mehr.
extension FewerTeams on RoundSettings {
  /// Dieselben Einstellungen mit zwei Teams.
  RoundSettings get with2Teams => copyWith(teamCount: 2);
}
