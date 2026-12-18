import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/progression/data/supabase_leaderboard_repository.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_ranking`, `get_my_ranking` (P24), `get_player_card`
/// und die eigene Zeile in `public.profiles` (P10).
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

  /// Meldet [signedInAs] an und stellt dieses Profil davor.
  Future<SupabaseLeaderboardRepository> signedIn({
    String signedInAs = userId,
    Map<String, Object?>? profile = const <String, Object?>{
      'show_in_rankings': true,
      'version': 4,
    },
    Object? answer = const <String, Object?>{
      'api_version': 1,
      'data': <String, Object?>{'visible': false},
    },
    int status = 200,
  }) async {
    final client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return reply(request, <String, Object?>{
            'access_token': signedInAs,
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': signedInAs,
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        requests.add(request);
        return request.url.path.endsWith('/profiles')
            ? reply(request, <Object?>[?profile])
            : reply(request, answer, status: status);
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(email: 'a@b.de', password: 'x');
    return SupabaseLeaderboardRepository(client, diagnostics: sink);
  }

  group('top', () {
    test('liest die Liste in der Reihenfolge des Servers', () async {
      final List<RankedPlayer> players = await repository(
        (r) => reply(r, <Object>[
          row(publicHandle: 'z', username: 'zoe', rank: 1),
          row(publicHandle: 'a', username: 'anna', rank: 1),
          row(publicHandle: 'm', username: 'max', score: 10, rank: 3),
        ]),
      ).top(filter: LeaderboardFilter.initial, limit: 10);

      expect(players.map((p) => p.handle), <String>['z', 'a', 'm']);
      expect(players.map((p) => p.username), <String>['zoe', 'anna', 'max']);
      expect(players.map((p) => p.score), <int>[30, 30, 10]);
      expect(players.map((p) => p.rank), <int>[1, 1, 3]);
      expect(requests.single.url.path, endsWith('/rpc/get_ranking'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_city': null,
        'p_period': 'week',
        'p_limit': 10,
      });
    });

    test('fragt mit Stadt und Zeitraum', () async {
      await repository((r) => reply(r, <Object>[])).top(
        filter: const LeaderboardFilter(
          period: RankingPeriod.allTime,
          city: CityId('33333333-3333-4333-8333-333333333333'),
        ),
        limit: 10,
      );

      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_city': '33333333-3333-4333-8333-333333333333',
        'p_period': 'all',
        'p_limit': 10,
      });
    });

    test('eine leere Liste ist leer und kein Fehler', () async {
      expect(
        await repository(
          (r) => reply(r, <Object>[]),
        ).top(filter: LeaderboardFilter.initial, limit: 10),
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
      ).top(filter: LeaderboardFilter.initial, limit: 10);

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
          repository(
            (r) => reply(r, <Object?>[row(), value]),
          ).top(filter: LeaderboardFilter.initial, limit: 10),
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
        repository(
          (r) => reply(r, <String, Object>{}),
        ).top(filter: LeaderboardFilter.initial, limit: 10),
        throwsA(isA<LeaderboardUnavailable>()),
      );
    });

    test('kein Netz und Serverfehler werden LeaderboardUnavailable', () async {
      await expectLater(
        repository(
          (r) => throw const SocketException('offline'),
        ).top(filter: LeaderboardFilter.initial, limit: 10),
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
        ).top(filter: LeaderboardFilter.initial, limit: 0),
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
    const LeaderboardFilter berlinWeek = LeaderboardFilter(
      city: CityId('33333333-3333-4333-8333-333333333333'),
    );

    test('fragt get_my_ranking mit Stadt und Zeitraum', () async {
      final repository = await signedIn(answer: row(username: 'ich', rank: 37));

      final RankedPlayer? own = await repository.own(
        userId,
        filter: berlinWeek,
      );

      expect(own?.rank, 37);
      expect(requests.single.url.path, endsWith('/rpc/get_my_ranking'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_city': '33333333-3333-4333-8333-333333333333',
        'p_period': 'week',
      });
    });

    test('null heißt: kein Platz in dieser Wertung, kein Fehler', () async {
      final repository = await signedIn(answer: null);

      expect(await repository.own(userId, filter: berlinWeek), isNull);
      expect(sink.events, isEmpty);
    });

    test('für ein anderes Konto fragt es nicht (E-100)', () async {
      final repository = await signedIn(signedInAs: 'b-$userId');

      await expectLater(
        repository.own(userId, filter: berlinWeek),
        throwsA(
          isA<LeaderboardUnavailable>().having(
            (e) => e.code,
            'code',
            'account_changed',
          ),
        ),
      );
      expect(requests, isEmpty);
    });

    test('ohne Anmeldung ebenso', () async {
      await expectLater(
        repository((r) => reply(r, row())).own(userId, filter: berlinWeek),
        throwsA(isA<LeaderboardUnavailable>()),
      );
      expect(requests, isEmpty);
    });

    test('eine unlesbare eigene Zeile ist ein Fehler', () async {
      final repository = await signedIn(answer: row(rank: 0));

      await expectLater(
        repository.own(userId, filter: berlinWeek),
        throwsA(isA<LeaderboardUnavailable>()),
      );
    });
  });

  group('Sichtbarkeit (P10b)', () {
    test('liest den Stand aus der eigenen Profilzeile', () async {
      final repository = await signedIn(
        profile: <String, Object?>{'show_in_rankings': false, 'version': 4},
      );

      expect(await repository.isVisible(userId), isFalse);
      expect(requests.single.url.queryParameters['id'], 'eq.$userId');
    });

    test('schreibt mit frisch gelesener Version und eigener Kennung', () async {
      final repository = await signedIn();

      expect(await repository.setVisible(userId, visible: false), isFalse);
      await repository.setVisible(userId, visible: false);

      expect(requests[1].url.path, endsWith('/rpc/set_rankings_visibility'));
      final List<Map<String, Object?>> bodies = <Map<String, Object?>>[
        for (final int i in <int>[1, 3])
          jsonDecode(requests[i].body) as Map<String, Object?>,
      ];
      expect(bodies.first['p_visible'], isFalse);
      expect(bodies.first['p_expected_version'], 4);
      expect(bodies.first['p_operation'], isNot(bodies.last['p_operation']));
    });

    test('liefert, was der Server bestätigt, nicht den Wunsch', () async {
      final repository = await signedIn(
        answer: <String, Object?>{
          'data': <String, Object?>{'visible': true},
        },
      );

      expect(await repository.setVisible(userId, visible: false), isTrue);
    });

    test('nach einem Kontowechsel schreibt es nicht ins neue Konto', () async {
      final repository = await signedIn(signedInAs: 'jemand-anderes');

      await expectLater(
        repository.setVisible(userId, visible: false),
        throwsA(isA<LeaderboardUnavailable>()),
      );
      expect(requests.map((r) => r.url.path), everyElement(endsWith('files')));
    });

    test('veraltete Version, fehlende Zeile und unlesbare Antwort sind '
        'Fehler', () async {
      final conflict = await signedIn(
        status: 400,
        answer: <String, Object?>{
          'code': '40001',
          'message': 'profile version conflict',
          'details': null,
          'hint': null,
        },
      );
      final missing = await signedIn(profile: null);
      final unreadable = await signedIn(
        profile: <String, Object?>{'version': 1},
      );
      final noAnswer = await signedIn(answer: <String, Object?>{});

      for (final (SupabaseLeaderboardRepository repository, String code)
          in <(SupabaseLeaderboardRepository, String)>[
            (conflict, '40001'),
            (missing, 'profile_missing'),
            (unreadable, 'unreadable_visibility'),
            (noAnswer, 'unreadable_visibility'),
          ]) {
        await expectLater(
          repository.setVisible(userId, visible: false),
          throwsA(
            isA<LeaderboardUnavailable>().having((e) => e.code, 'code', code),
          ),
        );
      }
      expect(sink.events, hasLength(4));
    });

    test('antwortet niemand, endet der Versuch', () async {
      final client = SupabaseClient(
        'https://projekt.test',
        'sb_publishable_test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((r) => Completer<http.Response>().future),
      );
      addTearDown(client.dispose);

      await expectLater(
        SupabaseLeaderboardRepository(
          client,
          visibilityTimeout: const Duration(milliseconds: 20),
        ).isVisible(userId),
        throwsA(isA<LeaderboardUnavailable>()),
      );
    });

    test('Namen und Antwort stehen so in den Migrationen', () {
      final String write = File(
        'supabase/migrations/20261021225158_editorial_puzzles.sql',
      ).readAsStringSync();
      expect(
        write,
        contains(
          'create function public.'
          '${SupabaseLeaderboardRepository.visibilityFunction}'
          '(p_visible boolean,p_expected_version bigint,p_operation uuid)',
        ),
      );
      expect(
        write,
        contains("jsonb_build_object('visible',p.show_in_rankings)"),
      );
      expect(
        File(
          'supabase/migrations/'
          '20261023094152_public_progression_foundation.sql',
        ).readAsStringSync(),
        contains('updated_at,show_in_rankings from app.profiles'),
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
        'create function public.${SupabaseLeaderboardRepository.cardFunction}'
        '(p_public_handle uuid) returns jsonb',
      ),
    );
    expect(
      'rank() over(order by v.score desc)'.allMatches(sql),
      hasLength(2),
      reason: 'gleiche Punkte, gleicher Platz',
    );
    expect(sql, contains('select id,public_handle,username,version'));
  });

  test('Namen, Felder und Grenze der Liste je Stadt und Woche (P24)', () {
    final String sql = File(
      'supabase/migrations/20261218110000_ranking_city_week.sql',
    ).readAsStringSync();

    expect(
      sql,
      contains(
        'create function public.${SupabaseLeaderboardRepository.listFunction}'
        '(p_city uuid,p_period text,p_limit integer) returns jsonb',
      ),
    );
    expect(
      sql,
      contains(
        'create function public.${SupabaseLeaderboardRepository.ownFunction}'
        '(p_city uuid,p_period text) returns jsonb',
      ),
    );
    expect(sql, contains("p_period not in ('week','all')"));
    expect(sql, contains('p_limit<1 or p_limit>100'));
    final String row = RegExp(
      r'create function private\.ranking_row.*?\$\$;',
      dotAll: true,
    ).firstMatch(sql)!.group(0)!;
    for (final String field in <String>[
      'public_handle',
      'username',
      'score',
      'rank',
      'medals',
      'title',
    ]) {
      expect(row, contains("'$field',"), reason: field);
    }
    expect(row, isNot(contains("'user_id'")));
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
