/// Die Welt der Runde an der lokalen Datenbank (P126).
library;

import 'dart:async';
import 'dart:io';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/data/supabase_rally_rounds.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/rally/support/rally_world.dart';
import 'device.dart';
import 'local_stack.dart';
import 'world.dart';

/// Was alle Tests der Runde teilen: eine eigene Stadt und ihre Stationen.
///
/// Runden verbrauchen Stationen nicht, also bekommt jeder Test dieselben. Jeder
/// Weg über die CLI kostet Sekunden.
final class RallyStage {
  RallyStage._(this.world, this.city, this.noGuests);

  /// Schaltet die Rallye ein und legt die Stadt an.
  static Future<RallyStage> open(World world) async {
    final String? noGuests = await _guestProblem(world.stack);
    await world.stack.sql(
      'update private.rally_settings set enabled = true, '
      'guests_allowed = ${noGuests == null} returning enabled',
    );
    final String city = newOperationId();
    await world.stack.run('''
do \$\$ begin
  insert into app.cities (id, slug, country_code, timezone, center, status)
  values ('$city', 'rallye-${world.run}', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(9.93 51.53)', 'live');
  insert into app.city_texts (city_id, language_code, name) values ('$city', 'de', 'Rallyestadt'), ('$city', 'en', 'Rally Town');
end \$\$''');
    await world.stack.run('''
create or replace function public.$_elapse(p_round uuid, p_people uuid[], p_by interval) returns void language plpgsql security definer set search_path = '' as \$\$
declare rounds uuid[];
begin
  select array_agg(distinct round_id) into rounds from app.rally_members where round_id = p_round or user_id = any(p_people);
  update app.rally_rounds set created_at = created_at - p_by, started_at = started_at - p_by, closed_at = closed_at - p_by where id = any(rounds);
  update app.rally_members set joined_at = joined_at - p_by, last_seen_at = last_seen_at - p_by, left_at = left_at - p_by where round_id = any(rounds);
  update app.rally_team_stations set settled_at = settled_at - p_by where round_id = any(rounds);
  update app.rally_round_results set finished_at = finished_at - p_by, day = ((finished_at - p_by) at time zone 'Europe/Berlin')::date where round_id = any(rounds);
  update app.rally_member_reports set created_at = created_at - p_by where reporter_id = any(p_people);
  update private.rally_wrong_codes set tried_at = tried_at - p_by where user_id = any(p_people);
end \$\$''');
    return RallyStage._(world, CityId(city), noGuests);
  }

  /// Die Uhr der Datenbank lässt sich nicht stellen, also rückt diese Funktion
  /// alles andere. Es gibt sie nur, solange der Vertrag läuft, und nur auf
  /// diesem Rechner; über die CLI kostete jeder Schritt Sekunden.
  static const String _elapse = 'rally_test_elapse';

  /// Wie nach dem Einspielen: ohne Testfunktion und aus.
  Future<void> close() async {
    await world.stack.run(
      'drop function public.$_elapse(uuid, uuid[], interval)',
    );
    await world.stack.sql(
      'update private.rally_settings set enabled = false, '
      'guests_allowed = false returning enabled',
    );
  }

  /// Ob Realtime läuft. Die CI startet es nicht, dann fragt das Handy alle 15
  /// Sekunden nach.
  Future<bool> hasRealtime() async {
    final HttpClient http = HttpClient();
    try {
      final HttpClientRequest request = await http.getUrl(
        Uri.parse('${world.stack.url}/realtime/v1/api/ping'),
      );
      return (await request.close()).statusCode == HttpStatus.ok;
    } finally {
      http.close(force: true);
    }
  }

  static Future<String?> _guestProblem(LocalStack stack) async {
    try {
      await Device(stack).client.auth.signInAnonymously();
      return null;
    } on AuthException catch (error) {
      return 'anonyme Anmeldung ist aus (${error.code})';
    }
  }

  /// Der Lauf.
  final World world;

  /// Die eigene Stadt.
  final CityId city;

  /// Warum es keine Gäste gibt, oder `null`.
  final String? noGuests;

  final Map<(StationKind, double, bool), List<TestStation>> _stations =
      <(StationKind, double, bool), List<TestStation>>{};

  /// [count] Stationen dieser Art. Es gibt je Art dreizehn, eine mehr als eine
  /// Runde fasst, und die ersten sind immer dieselben.
  Future<List<TestStation>> stations(
    int count,
    StationKind kind,
    double legMeters, {
    required bool hasHint,
  }) async {
    final (StationKind, double, bool) key = (kind, legMeters, hasHint);
    final List<TestStation> all = _stations[key] ??= await _build(
      kind,
      legMeters,
      hasHint: hasHint,
    );
    return all.take(count).toList();
  }

  /// Diese Station gibt es nicht mehr, ihre Reihe also auch nicht.
  void forget(TestStation station) => _stations.removeWhere(
    (_, List<TestStation> all) =>
        all.any((TestStation s) => s.versionId == station.versionId),
  );

  Future<List<TestStation>> _build(
    StationKind kind,
    double legMeters, {
    required bool hasHint,
  }) async {
    // Vorab gezogen, damit eine Station ihren Fakt kennt.
    final List<Map<String, Object?>> numbers = await world.stack.sql(
      "select nextval(pg_get_serial_sequence('app.facts', 'id')) as id "
      'from generate_series(1, 13)',
    );
    final List<TestStation> all = <TestStation>[
      for (final (int i, Map<String, Object?> row) in numbers.indexed)
        _station(i + 1, kind, int.parse('${row['id']}'), hasHint: hasHint),
    ];
    final String editor = world.editor.id;
    final StringBuffer sql = StringBuffer(
      'do \$\$ declare v_fact bigint; begin\n',
    );
    for (final (int i, TestStation s) in all.indexed) {
      // Nach Norden, auf der Kugel aus st_distance: ein Grad sind 111.195,08 m.
      final double latitude =
          _start.latitude + (i + 1) * legMeters / 111195.0797;
      final (String type, String grading) = switch (kind) {
        StationKind.text => ('inschrift', 'text'),
        StationKind.number => ('zaehlen', 'number'),
        StationKind.choice => ('mcq', 'choice'),
        StationKind.compass => ('kompass', 'text'),
      };
      sql.write('''
  v_fact := ${s.factId};
  insert into app.facts (id, city_id, category_id, location, quality_score, origin, author_id, default_language)
  overriding system value values (v_fact, '${city.value}', (select min(id) from app.categories), extensions.st_setsrid(extensions.st_makepoint(${_start.longitude}, $latitude), 4326)::extensions.geography, 2, 'editorial', '$editor', 'de');
  insert into app.fact_texts (fact_id, language_code, title, body, place, translation_status)
  values (v_fact, 'de', 'Geschichte', 'Text', 'Platz ${i + 1}, Rallyestadt', 'approved'), (v_fact, 'en', 'Story', 'Text', 'Square ${i + 1}, Rally Town', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values (v_fact, 1, 'Quelle');
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, '$editor', '{}');
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (id, fact_id) values ('${s.puzzleId}', v_fact);
  insert into app.puzzle_versions (id, puzzle_id, revision_no, presentation_type, evaluation_type, difficulty) values ('${s.versionId}', '${s.puzzleId}', 1, '$type', '$grading', 'mittel');
''');
      for (final String l in <String>['de', 'en']) {
        final bool german = l == 'de';
        sql.write('''
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values ('${s.versionId}', '$l', '${german ? 'Was steht hier?' : 'What is here?'}');
''');
        if (kind == StationKind.choice) {
          sql.write('''
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label) values ('${s.versionId}', '$l', 'a', 1, '${german ? 'ein Haus' : 'a house'}'), ('${s.versionId}', '$l', 'b', 2, '${german ? 'ein Baum' : 'a tree'}');
''');
        }
        final String solution = switch (kind) {
          StationKind.text || StationKind.compass => "array['${s.right[l]}']",
          StationKind.number => '${1000 + i + 1}',
          StationKind.choice => "'b'",
        };
        final String column = switch (kind) {
          StationKind.text || StationKind.compass => 'accepted_texts',
          StationKind.number => 'expected_number',
          StationKind.choice => 'correct_choice_id',
        };
        sql.write('''
  insert into private.puzzle_solutions (puzzle_version_id, language_code, $column, explanation) values ('${s.versionId}', '$l', $solution, '${s.explanation[l]}');
''');
        if (s.hint?[l] case final String hint) {
          sql.write('''
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values ('${s.versionId}', '$l', 1, '$hint');
''');
        }
      }
      sql.write('''
  update app.puzzle_versions set state = 'published' where id = '${s.versionId}';
  update app.puzzles set current_version_id = '${s.versionId}' where id = '${s.puzzleId}';
''');
    }
    sql.write(r'end $$');
    await world.stack.run('$sql');
    return all;
  }

  static TestStation _station(
    int no,
    StationKind kind,
    int factId, {
    required bool hasHint,
  }) {
    final String thousandth = '$no'.padLeft(3, '0');
    final (
      Map<String, String> right,
      Map<String, String> wrong,
    ) = switch (kind) {
      StationKind.text => (
        <String, String>{'de': 'Drachen$no', 'en': 'Dragon$no'},
        <String, String>{'de': 'Kamel', 'en': 'Camel'},
      ),
      StationKind.number => (
        <String, String>{'de': '1.$thousandth', 'en': '1,$thousandth'},
        <String, String>{'de': '1,$thousandth', 'en': '1.$thousandth'},
      ),
      StationKind.choice => (
        <String, String>{'de': 'b', 'en': 'b'},
        <String, String>{'de': 'a', 'en': 'a'},
      ),
      StationKind.compass => (
        <String, String>{'de': 'Nordosten', 'en': 'north-east'},
        <String, String>{'de': 'Süden', 'en': 'south'},
      ),
    };
    return TestStation(
      factId: factId,
      puzzleId: newOperationId(),
      versionId: newOperationId(),
      kind: kind,
      right: right,
      wrong: wrong,
      explanation: <String, String>{
        'de': 'Weil Nummer $no.',
        'en': 'Because of number $no.',
      },
      hint: !hasHint
          ? null
          : <String, String>{
              'de': 'Schau nach oben ($no).',
              'en': 'Look up ($no).',
            },
    );
  }

  static const RoundPoint _start = RoundPoint(51.53, 9.93);
}

/// Eine frische Welt je Test: neue Leute, dieselbe Stadt.
final class DatabaseRallyWorld implements RallyWorld {
  /// Spielt auf [stage].
  DatabaseRallyWorld(this.stage);

  /// Die Bühne.
  final RallyStage stage;

  final Map<Person, Device> _devices = <Person, Device>{};
  final Map<Person, String> _passwords = <Person, String>{};
  final StreamController<bool> _pokes = StreamController<bool>.broadcast();

  /// Legt alle Handys weg, samt ihren offenen Leitungen.
  Future<void> close() async {
    await _pokes.close();
    for (final Device device in _phones) {
      await device.client.dispose();
    }
  }

  final List<Device> _phones = <Device>[];

  Device _newDevice() {
    final Device device = Device(_stack);
    _phones.add(device);
    return device;
  }

  LocalStack get _stack => stage.world.stack;

  @override
  CityId get city => stage.city;

  @override
  RoundPoint get start => RallyStage._start;

  @override
  Duration get blur => const Duration(seconds: 20);

  @override
  String? whyNot(RallyAbility ability) => switch (ability) {
    RallyAbility.guests || RallyAbility.upgrading => stage.noGuests,
    RallyAbility.time ||
    RallyAbility.blocking ||
    RallyAbility.archiving ||
    RallyAbility.closingAccounts ||
    RallyAbility.rewards => null,
  };

  static int _accounts = 0;

  Future<Device> _signedUp(Person person) async {
    final Device device = _newDevice();
    if (person.isGuest) {
      await device.client.auth.signInAnonymously();
    } else {
      final String password = _passwords[person] = newOperationId();
      await device.client.auth.signUp(
        email: stage.world.emailOf('rallye-${++_accounts}'),
        password: password,
      );
    }
    return device;
  }

  /// Die Kennung von [person].
  Future<String> idOf(Person person) async =>
      (_devices[person] ??= await _signedUp(person)).id;

  @override
  Future<RallyRounds> phone(Person person, {String languageCode = 'de'}) async {
    final Device? first = _devices[person];
    Device device = first ?? (_devices[person] = await _signedUp(person));
    // Ein zweites Handy hat eine eigene Sitzung. Ein Gast kann sich nicht noch
    // einmal anmelden, sein zweites Handy teilt sie also.
    if (first != null && !person.isGuest) {
      device = _newDevice();
      await device.client.auth.signInWithPassword(
        email: first.client.auth.currentUser!.email,
        password: _passwords[person]!,
      );
    }
    final RoundSignals channel = SupabaseRallyRounds.privateChannel(
      device.client,
    );
    return SupabaseRallyRounds(
      device.client,
      languageCode: languageCode,
      diagnostics: device.diagnostics,
      signals: (RoundId id) => _merged(channel(id)),
    );
  }

  /// Der echte Kanal der Runde, so wie ihn [person] hört.
  Stream<bool> channelOf(Person person, RoundId round) =>
      SupabaseRallyRounds.privateChannel(_devices[person]!.client)(round);

  /// Der echte Kanal, dazu ein Weckruf nach [elapse]: Die Uhr der Datenbank
  /// springt, die des Handys nicht.
  Stream<bool> _merged(Stream<bool> channel) {
    late final StreamController<bool> both;
    late final List<StreamSubscription<bool>> sources;
    both = StreamController<bool>(
      onListen: () => sources = <StreamSubscription<bool>>[
        channel.listen(both.add),
        _pokes.stream.listen(both.add),
      ],
      onCancel: () async {
        for (final StreamSubscription<bool> source in sources) {
          await source.cancel();
        }
        unawaited(both.close());
      },
    );
    return both.stream;
  }

  @override
  Future<List<TestStation>> stations(
    int count, {
    StationKind kind = StationKind.text,
    double legMeters = 150,
    bool hasHint = true,
  }) => stage.stations(count, kind, legMeters, hasHint: hasHint);

  /// Schiebt alles, was die Leute dieses Tests getan haben, in die
  /// Vergangenheit, siehe [RallyStage._elapse].
  @override
  Future<void> elapse(RoundId round, Duration by) async {
    await _devices.values.first.client.rpc<void>(
      RallyStage._elapse,
      params: <String, Object?>{
        'p_round': round.value,
        'p_people': <String>[
          for (final Device device in _devices.values) device.id,
        ],
        'p_by': '${by.inMicroseconds} microseconds',
      },
    );
    _pokes.add(true);
  }

  @override
  Future<void> block(Person by, Person whom) async => _stack.sql(
    'insert into app.user_blocks (blocker_id, blocked_id, scope) '
    "values ('${await idOf(by)}', '${await idOf(whom)}', 'player') returning id",
  );

  @override
  Future<void> archiveFactOf(TestStation station) async {
    final Map<String, Object?> fact = (await _stack.sql(
      'select f.id, f.version from app.facts f '
      'join app.puzzles p on p.fact_id = f.id '
      "where p.current_version_id = '${station.versionId}'",
    )).single;
    await stage.world.editor.command('archive_fact', <String, Object?>{
      'p_id': fact['id'],
      'p_expected_version': fact['version'],
      'p_reason': 'Rallye-Vertrag',
    });
    stage.forget(station);
  }

  @override
  Future<void> closeAccount(Person person) async {
    await _stack.run(
      "do \$\$ begin perform private.rally_erase_person('${await idOf(person)}'); end \$\$",
    );
  }

  /// Der Weg aus Supabase: Adresse und Passwort an das anonyme Konto.
  @override
  Future<void> upgrade(Person guest) async {
    final GoTrueClient auth = _devices[guest]!.client.auth;
    await auth.updateUser(
      UserAttributes(email: stage.world.emailOf('rallye-${++_accounts}')),
    );
    await auth.refreshSession();
  }
}
