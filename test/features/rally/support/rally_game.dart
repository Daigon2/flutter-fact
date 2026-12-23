/// Kurze Wege über den Port: für den Vertrag und für jede Seite der Runde.
///
/// Beispiel in `two_phones_test.dart`, Anleitung in `nv1-rallye.md` 6.6.
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

import 'rally_world.dart';

/// Eine Welt und die Runde, um die es gerade geht.
final class RallyGame {
  /// Spielt in [world].
  RallyGame(this.world);

  /// Die Welt.
  final RallyWorld world;

  /// Die Stationen der zuletzt angelegten Runde, Nummer 1 zuerst.
  List<TestStation> stations = <TestStation>[];

  /// Die zuletzt angelegte Runde.
  late RoundId round;

  /// Jemand mit Konto und einem Handy.
  Future<RallyPlayer> account(String name, {String languageCode = 'de'}) =>
      _player(Person.account(name), languageCode);

  /// Jemand ohne Konto.
  Future<RallyPlayer> guest(String name, {String languageCode = 'de'}) =>
      _player(Person.guest(name), languageCode);

  /// Ein zweites Handy derselben Person.
  Future<RallyPlayer> secondPhone(RallyPlayer player) async =>
      await _player(player.person, player.languageCode)
        ..round = player.round;

  Future<RallyPlayer> _player(Person person, String languageCode) async =>
      RallyPlayer._(
        this,
        person,
        await world.phone(person, languageCode: languageCode),
        languageCode,
      );

  /// Für die zuletzt angelegte Runde vergeht Zeit.
  Future<void> pass(Duration by) =>
      by == Duration.zero ? Future<void>.value() : world.elapse(round, by);

  /// [host] legt eine Runde an, ohne [stations] über drei neue.
  Future<RoundSnapshot> open(
    RallyPlayer host, {
    int teams = 1,
    List<TestStation>? stations,
    RoundDuration duration = RoundDuration.sixty,
    String? name,
    String? operation,
  }) async {
    final List<TestStation> route = stations ?? await world.stations(3);
    final RoundSnapshot opened = await host.phone.open(
      RoundRequest(
        cityId: world.city,
        puzzleVersionIds: <String>[
          for (final TestStation station in route) station.versionId,
        ],
        startPoint: world.start,
        duration: duration,
        teamCount: teams,
        name: name ?? host.person.name,
      ),
      operation ?? newOperationId(),
    );
    this.stations = route;
    round = host.round = opened.id;
    return opened;
  }

  /// Eine offene Runde mit [people] Personen, der Gastgeber zuerst.
  Future<List<RallyPlayer>> openWith(
    int people, {
    int teams = 1,
    List<TestStation>? stations,
    RoundDuration duration = RoundDuration.sixty,
  }) async {
    final List<RallyPlayer> all = <RallyPlayer>[
      for (int i = 1; i <= people; i++) await account('Person $i'),
    ];
    final RoundSnapshot opened = await open(
      all.first,
      teams: teams,
      stations: stations,
      duration: duration,
    );
    for (final RallyPlayer player in all.skip(1)) {
      await player.join(opened);
    }
    return all;
  }

  /// Dasselbe, schon gestartet.
  Future<List<RallyPlayer>> running(
    int people, {
    int teams = 1,
    int stationCount = 3,
    StationKind kind = StationKind.text,
    double legMeters = 150,
    RoundDuration duration = RoundDuration.sixty,
  }) async {
    final List<RallyPlayer> all = await openWith(
      people,
      teams: teams,
      stations: await world.stations(
        stationCount,
        kind: kind,
        legMeters: legMeters,
      ),
      duration: duration,
    );
    await all.first.start();
    return all;
  }
}

/// Eine Person mit ihrem Handy.
final class RallyPlayer {
  RallyPlayer._(this._game, this.person, this.phone, this.languageCode);

  final RallyGame _game;

  /// Wer es ist.
  final Person person;

  /// Das Handy.
  final RallyRounds phone;

  /// Seine Sprache.
  final String languageCode;

  /// Die Runde, in der [act] handelt.
  late RoundId round;

  /// Der Stand, wie `current()` ihn liefert.
  Future<RoundSnapshot> look() async => (await phone.current())!;

  /// Tritt [target] bei, ohne [as] unter dem eigenen Namen. Mit [leaveOther]
  /// aus einer anderen Runde heraus.
  Future<RoundSnapshot> join(
    RoundSnapshot target, {
    String? as,
    String? operation,
    bool leaveOther = false,
  }) async {
    final RoundSnapshot joined = await phone.join(
      target.code!,
      as ?? person.name,
      operation ?? newOperationId(),
      leaveOther: leaveOther,
    );
    round = joined.id;
    return joined;
  }

  /// Handelt in [round].
  Future<RoundReply> act(RoundAction action, [String? operation]) =>
      phone.act(round, action, operation ?? newOperationId());

  /// „Los geht’s“.
  Future<RoundReply> start() => act(const StartRound());

  /// Geht.
  Future<RoundReply> leave() => act(const LeaveRound());

  /// Lässt [station] aus.
  Future<RoundReply> skip(int station) => act(SkipStation(station));

  /// Kommt an [station] an oder meldet es nur.
  Future<RoundReply> arrive(int station, {bool reported = false}) => act(
    ReportArrival(
      station,
      reported ? ArrivalKind.reported : ArrivalKind.located,
    ),
  );

  /// Beantwortet [station] in der eigenen Sprache.
  Future<RoundReply> answer(
    int station, {
    bool right = true,
    int attempt = 1,
  }) => act(answerOf(station, right: right, attempt: attempt));

  /// Dieselbe Antwort als Aktion, etwa zum Wiederholen.
  RoundAction answerOf(int station, {bool right = true, int attempt = 1}) {
    final (:String languageCode, :String answer) = words(station, right: right);
    return AnswerStation(
      station,
      attempt: attempt,
      languageCode: languageCode,
      answer: answer,
    );
  }

  /// Was die Person an [station] eintippt, und in welcher Sprache.
  ({String languageCode, String answer}) words(
    int station, {
    bool right = true,
  }) {
    final TestStation secret = _game.stations[station - 1];
    return (
      languageCode: languageCode,
      answer: (right ? secret.right : secret.wrong)[languageCode]!,
    );
  }

  /// Beantwortet die nächsten [count] Stationen richtig, ohne Angabe alle. Die
  /// ersten [reported] nur gemeldet.
  Future<void> playAll({int? count, int reported = 0}) async {
    final List<int> open = <int>[
      for (final RoundStation station in (await look()).stations)
        if (!station.state.isSettled) station.no,
    ];
    for (final (int i, int no) in open.take(count ?? open.length).indexed) {
      await arrive(no, reported: i < reported);
      await answer(no);
    }
  }
}
