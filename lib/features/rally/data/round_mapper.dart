/// Liest die Antworten des Servers.
///
/// Passt eine Form nicht, ist die App zu alt und sagt [RallyUpdateRequired].
/// Einen halben Stand zeigt sie nie (T96).
library;

import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Übersetzt die Antworten von `rally_*`.
abstract final class RoundMapper {
  /// Der Stand einer Runde.
  static RoundSnapshot snapshot(Object? json) => _reading(() => _round(json));

  /// Der Stand oder `null`, wenn der Server keinen nennt.
  static RoundSnapshot? snapshotOrNull(Object? json) =>
      json == null ? null : snapshot(json);

  /// Aus `rally_preview`. `null` heißt nicht gefunden.
  static RoundPreview? preview(Object? json) => _reading(
    () => _found(json, 'preview', (_Fields f) {
      return RoundPreview(
        cityId: CityId(f.text('city_id')),
        startPoint: f.object('start').point,
        limit: Duration(minutes: f.whole('limit_minutes')),
        teamCount: f.whole('team_count'),
        stationCount: f.whole('station_count'),
        memberCount: f.whole('member_count'),
        isRunning: f.flag('is_running'),
      );
    }),
  );

  /// Aus `rally_join`. `null` heißt nicht gefunden.
  static RoundSnapshot? joined(Object? json) =>
      _reading(() => _found(json, 'round', (_Fields f) => _round(f.json)));

  /// Aus `rally_act`.
  static RoundReply reply(Object? json) => _reading(() {
    final _Fields f = _Fields(json);
    final RoundOutcome outcome = switch (f.text('outcome')) {
      'applied' => const Applied(),
      'superseded' => Superseded(f.member('by')),
      'too_late' => const TooLate(),
      final String other => throw FormatException('outcome $other'),
    };
    final Object? round = f.json['round'];
    return RoundReply(outcome, round == null ? null : _round(round));
  });

  static T _reading<T>(T Function() read) {
    try {
      return read();
    } on FormatException {
      throw const RallyUpdateRequired();
    }
  }

  static T? _found<T extends Object>(
    Object? json,
    String key,
    T Function(_Fields f) read,
  ) {
    final _Fields f = _Fields(json);
    return f.flag('found') ? read(f.object(key)) : null;
  }

  static RoundSnapshot _round(Object? json) {
    final _Fields f = _Fields(json);
    final String? code = f.maybeText('code');
    return RoundSnapshot(
      id: RoundId(f.text('id')),
      version: f.whole('version'),
      serverNow: f.time('server_now'),
      state: f.named('state', RoundState.values),
      code: code == null ? null : RoundCode(code),
      cityId: CityId(f.text('city_id')),
      startPoint: f.object('start').point,
      limit: Duration(minutes: f.whole('limit_minutes')),
      teamCount: f.whole('team_count'),
      stationCount: f.whole('station_count'),
      createdAt: f.time('created_at'),
      startedAt: f.maybeTime('started_at'),
      endsAt: f.maybeTime('ends_at'),
      closedAt: f.maybeTime('closed_at'),
      closedBecause: f.json['closed_because'] == null
          ? null
          : f.named('closed_because', RoundClosing.values),
      members: f.list('members', _member),
      teams: f.list(
        'teams',
        (_Fields t) => RoundTeam(
          no: t.whole('no'),
          done: t.whole('done'),
          total: t.whole('total'),
          points: t.whole('points'),
        ),
      ),
      stations: f.list('stations', _station),
      ranking: f.list(
        'ranking',
        (_Fields r) => RoundRank(
          team: r.whole('team'),
          points: RankPoints(
            answers: r.whole('answers'),
            speed: r.whole('speed'),
            estimates: r.whole('estimates'),
            adjustment: r.whole('adjustment'),
          ),
          rank: r.maybeWhole('rank'),
          speedRefused: r.maybeNamed('speed_refused', SpeedRefusal.values),
        ),
      ),
      reward: f.json['reward'] == null ? null : _reward(f.object('reward')),
    );
  }

  static RoundMember _member(_Fields m) => RoundMember(
    id: MemberId(m.text('id')),
    name: m.maybeText('name'),
    team: m.maybeWhole('team'),
    isLead: m.flag('is_lead'),
    isMe: m.flag('is_me'),
    isPresent: m.flag('is_present'),
    lastSeen: m.time('last_seen_at'),
  );

  static RoundStation _station(_Fields s) => RoundStation(
    no: s.whole('no'),
    place: s.text('place'),
    point: s.point,
    state: s.named('state', StationState.values),
    factId: s.maybeWhole('fact_id'),
    question: s.json['question'] == null
        ? null
        : _question(s.object('question')),
    answers: s.list(
      'answers',
      (_Fields a) => TeamAnswer(
        attempt: a.whole('attempt'),
        value: a.text('value'),
        by: MemberId(a.text('by')),
        isRight: a.flag('is_right'),
      ),
    ),
    points: s.whole('points'),
    explanation: s.maybeText('explanation'),
  );

  static RoundQuestion _question(_Fields q) => RoundQuestion(
    text: q.text('text'),
    type: q.maybeText('type'),
    choices: q.list(
      'choices',
      (_Fields c) => RoundChoice(id: c.text('id'), label: c.text('label')),
    ),
    hasHint: q.flag('has_hint'),
    hint: q.maybeText('hint'),
  );

  static RoundReward _reward(_Fields r) => switch (r.text('state')) {
    'waiting' => RewardWaiting(r.whole('coins')),
    'paid' => RewardPaid(r.whole('coins')),
    'refused' => RewardRefused(r.named('reason', RewardRefusal.values)),
    final String other => throw FormatException('reward $other'),
  };
}

/// Die Felder eines Objekts, jedes mit seinem Typ.
extension type _Fields._(Map<String, Object?> json) {
  _Fields(Object? value)
    : this._(
        value is Map<String, Object?>
            ? value
            : throw const FormatException('object'),
      );

  T? _maybe<T extends Object>(String key) => switch (json[key]) {
    null => null,
    final T value => value,
    _ => throw FormatException(key),
  };

  T _must<T extends Object>(String key) =>
      _maybe<T>(key) ?? (throw FormatException(key));

  String text(String key) => _must(key);
  String? maybeText(String key) => _maybe(key);
  int whole(String key) => _must(key);
  int? maybeWhole(String key) => _maybe(key);
  bool flag(String key) => _must(key);
  _Fields object(String key) => _Fields(json[key]);

  DateTime time(String key) => DateTime.parse(text(key)).toUtc();
  DateTime? maybeTime(String key) => json[key] == null ? null : time(key);

  MemberId? member(String key) {
    final String? id = maybeText(key);
    return id == null ? null : MemberId(id);
  }

  RoundPoint get point =>
      RoundPoint(_must<num>('lat').toDouble(), _must<num>('lng').toDouble());

  List<T> list<T>(String key, T Function(_Fields entry) read) =>
      List<T>.unmodifiable(<T>[
        for (final Object? entry in _must<List<Object?>>(key))
          read(_Fields(entry)),
      ]);

  /// Der Server schreibt `too_few_stations`, das Enum heißt `tooFewStations`.
  T named<T extends Enum>(String key, List<T> values) =>
      maybeNamed(key, values) ?? (throw FormatException('$key ${json[key]}'));

  /// Wie [named], nur ist ein Name, den diese App nicht kennt, `null`: für
  /// Angaben, ohne die der Stand trotzdem stimmt.
  T? maybeNamed<T extends Enum>(String key, List<T> values) {
    final String? name = maybeText(key)?.replaceAllMapped(
      RegExp('_([a-z])'),
      (Match match) => match[1]!.toUpperCase(),
    );
    for (final T value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
