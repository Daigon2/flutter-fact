import 'dart:convert';
import 'dart:io';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/progression/data/supabase_leaderboard_repository.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_leaderboard`, `get_player_card` und die eigene Zeile
/// in `public.profiles` (P10).
void main() {
  const String userId = '11111111-1111-4111-8111-111111111111';
  const String handle = '22222222-2222-4222-8222-222222222222';

  late List<http.Request> requests;
  late _Sink sink;
  setUp(() {
    requests = <http.Request>[];
    sink = _Sink();
  });

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  SupabaseLeaderboardRepository repository(
    http.Response Function(http.Request request) respond,
  ) {
    final client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseLeaderboardRepository(client, diagnostics: sink);
  }

  Map<String, Object?> row({
    Object? publicHandle = handle,
    Object? username = 'stadtfuchs',
    Object? score = 30,
    Object? rank = 2,
    Object? medals = const <Object>[],
  }) => <String, Object?>{
    'public_handle': publicHandle,
    'username': username,
    'score': score,
    'rank': rank,
    'equipment': const <Object>[],
    'medals': medals,
  };

  group('top', () {
    test('liest die Liste in der Reihenfolge des Servers', () async {
      final List<RankedPlayer> players = await repository(
        (r) => reply(r, <Object>[
          row(publicHandle: 'z', username: 'zoe', rank: 1),
          row(publicHandle: 'a', username: 'anna', rank: 1),
          row(publicHandle: 'm', username: 'max', score: 10, rank: 3),
        ]),
      ).top(limit: 10);

      expect(players.map((p) => p.handle), <String>['z', 'a', 'm']);
      expect(players.map((p) => p.username), <String>['zoe', 'anna', 'max']);
      expect(players.map((p) => p.score), <int>[30, 30, 10]);
      expect(players.map((p) => p.rank), <int>[1, 1, 3]);
      expect(requests.single.url.path, endsWith('/rpc/get_leaderboard'));
      expect(jsonDecode(requests.single.body), <String, Object>{'p_limit': 10});
    });

    test('eine leere Liste ist leer und kein Fehler', () async {
      expect(
        await repository((r) => reply(r, <Object>[])).top(limit: 10),
        isEmpty,
      );
      expect(sink.events, isEmpty);
    });

    test('liest die Medaillen, eine unlesbare fällt weg', () async {
      final List<RankedPlayer> players = await repository(
        (r) => reply(r, <Object>[
          row(
            medals: <Object>[
              <String, Object>{'key': 'nacht', 'title': 'Nachtwächter'},
              <String, Object>{'key': 'kaputt'},
            ],
          ),
        ]),
      ).top(limit: 10);

      expect(players.single.medals, <String>['Nachtwächter']);
    });

    final Map<String, Object?> broken = <String, Object?>{
      'ohne Kennung': row(publicHandle: null),
      'ohne Namen': row(username: ' '),
      'Punkte als Text': row(score: '30'),
      'negative Punkte': row(score: -1),
      'Platz null': row(rank: 0),
      'ohne Platz': row(rank: null),
      'gar keine Zeile': 'zeile',
    };
    broken.forEach((String name, Object? value) {
      test('$name: die ganze Antwort ist unlesbar', () async {
        await expectLater(
          repository((r) => reply(r, <Object?>[row(), value])).top(limit: 10),
          throwsA(isA<LeaderboardUnavailable>()),
        );
        expect(
          sink.events.single.name,
          SupabaseLeaderboardRepository.unavailableEvent,
        );
      });
    });

    test('ein Objekt statt der Liste ist unlesbar, nicht leer', () async {
      await expectLater(
        repository((r) => reply(r, <String, Object>{})).top(limit: 10),
        throwsA(isA<LeaderboardUnavailable>()),
      );
    });

    test('kein Netz und Serverfehler werden LeaderboardUnavailable', () async {
      await expectLater(
        repository(
          (r) => throw const SocketException('offline'),
        ).top(limit: 10),
        throwsA(isA<LeaderboardUnavailable>()),
      );
      await expectLater(
        repository(
          (r) => reply(r, <String, Object?>{
            'code': '22023',
            'message': 'leaderboard limit must be 1-100',
            'details': null,
            'hint': null,
          }, status: 400),
        ).top(limit: 0),
        throwsA(
          isA<LeaderboardUnavailable>().having((e) => e.code, 'code', '22023'),
        ),
      );
      expect(sink.events, hasLength(2));
    });
  });

  group('card', () {
    test('fragt mit der öffentlichen Kennung', () async {
      final RankedPlayer? player = await repository(
        (r) => reply(r, row()),
      ).card(handle);

      expect(player?.username, 'stadtfuchs');
      expect(requests.single.url.path, endsWith('/rpc/get_player_card'));
      expect(jsonDecode(requests.single.body), <String, Object>{
        'p_public_handle': handle,
      });
    });

    test('ausgeblendet oder unbekannt ist null, kein Fehler', () async {
      expect(await repository((r) => reply(r, null)).card(handle), isNull);
      expect(sink.events, isEmpty);
    });
  });

  group('own', () {
    http.Response server(
      http.Request r, {
      required List<Object> profiles,
      Object? card,
    }) =>
        r.url.path.endsWith('/profiles') ? reply(r, profiles) : reply(r, card);

    test('liest die eigene Kennung und damit die eigene Karte', () async {
      final RankedPlayer? own = await repository(
        (r) => server(
          r,
          profiles: <Object>[
            <String, Object?>{'public_handle': handle, 'username': 'ich'},
          ],
          card: row(username: 'ich', rank: 37),
        ),
      ).own(userId);

      expect(own?.rank, 37);
      expect(requests.first.url.queryParameters['id'], 'eq.$userId');
      expect(jsonDecode(requests.last.body), <String, Object>{
        'p_public_handle': handle,
      });
    });

    test('ohne Benutzernamen gibt es keinen Platz und keine Frage', () async {
      final RankedPlayer? own = await repository(
        (r) => server(
          r,
          profiles: <Object>[
            <String, Object?>{'public_handle': handle, 'username': null},
          ],
        ),
      ).own(userId);

      expect(own, isNull);
      expect(requests, hasLength(1));
    });

    test('ohne Profilzeile ebenso', () async {
      expect(
        await repository((r) => server(r, profiles: <Object>[])).own(userId),
        isNull,
      );
      expect(requests, hasLength(1));
    });

    test('wer ausgeblendet ist, hat keinen Platz', () async {
      expect(
        await repository(
          (r) => server(
            r,
            profiles: <Object>[
              <String, Object?>{'public_handle': handle, 'username': 'ich'},
            ],
          ),
        ).own(userId),
        isNull,
      );
    });
  });

  test('Felder, Namen und Grenze stehen so in der Migration', () {
    final String sql = File(
      'supabase/migrations/20261023094152_public_progression_foundation.sql',
    ).readAsStringSync();

    // Der Teil, den beide Funktionen liefern. Er steht zweimal da.
    final Iterable<RegExpMatch> answers = RegExp(
      r"jsonb_build_object\('public_handle'(.*?)showcase\.user_id=p\.user_id",
      dotAll: true,
    ).allMatches(sql);
    expect(answers, hasLength(2));
    for (final RegExpMatch answer in answers) {
      final String body = answer.group(0)!;
      for (final String field in <String>[
        'public_handle',
        'username',
        'score',
        'rank',
        'medals',
        'title',
      ]) {
        expect(body, contains("'$field',"), reason: field);
      }
      // Was die App anderen nie zeigen darf, kommt gar nicht erst mit.
      expect(body, isNot(contains("'user_id'")));
    }

    expect(
      sql,
      contains(
        'create function public.${SupabaseLeaderboardRepository.listFunction}'
        '(p_limit integer) returns jsonb',
      ),
    );
    expect(
      sql,
      contains(
        'create function public.${SupabaseLeaderboardRepository.cardFunction}'
        '(p_public_handle uuid) returns jsonb',
      ),
    );
    expect(sql, contains('p_limit<1 or p_limit>100'));
    expect(
      'rank() over(order by v.score desc)'.allMatches(sql),
      hasLength(2),
      reason: 'gleiche Punkte, gleicher Platz',
    );
    expect(sql, contains('select id,public_handle,username,version'));
  });
}

class _Sink implements DiagnosticSink {
  final List<DiagnosticEvent> events = <DiagnosticEvent>[];

  @override
  void report(DiagnosticEvent event) => events.add(event);
}

class _InMemoryPkceStorage implements GotrueAsyncStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}
