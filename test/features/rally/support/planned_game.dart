/// Kurze Wege zu einer geplanten Runde, für den Vertrag und für die Seiten.
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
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

  /// Ein Plan über [route], jede Station mit ihrem Rätsel.
  RallyPlan planFor(
    List<TestStation> route, {
    String title = 'Geburtstag',
    RallyAudience audience = RallyAudience.adults,
  }) => planOf(
    <PlanStation>[
      for (final TestStation station in route)
        PlanStation(
          place: FactPlace(station.factId),
          question: FactQuestion(station.puzzleId),
        ),
    ],
    title: title,
    audience: audience,
    city: world.city,
  );

  /// [owner] speichert einen Plan mit so vielen neuen [stations].
  Future<SavedPlan> plan(
    RallyPlayer owner, {
    int stations = 3,
    double legMeters = 150,
    RallyAudience audience = RallyAudience.adults,
  }) async {
    this.stations = await world.stations(stations, legMeters: legMeters);
    final RallyPlans plans = await world.plans(owner.person);
    return plans.create(
      planFor(this.stations, audience: audience),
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

  /// Jemand mit Konto, schon beigetreten.
  Future<RallyPlayer> joined(String name, RoundSnapshot target) async {
    final RallyPlayer player = await account(name);
    await player.join(target);
    return player;
  }
}

/// Was man an einer Verabredung oft nachsieht.
extension Appointments on RallyPlayer {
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
