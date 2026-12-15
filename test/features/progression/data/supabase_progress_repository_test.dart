import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/progression/data/supabase_progress_repository.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `public.wallet_balance` und `public.progress_totals`.
void main() {
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  const String userId = '11111111-1111-4111-8111-111111111111';

  SupabaseProgressRepository repository(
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
    return SupabaseProgressRepository(client);
  }

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  http.Response views(
    http.Request request, {
    Object wallet = const <Object>[],
    Object progress = const <Object>[],
  }) {
    final String path = request.url.path;
    if (path.endsWith('/${SupabaseProgressRepository.walletView}')) {
      return reply(request, wallet);
    }
    if (path.endsWith('/${SupabaseProgressRepository.progressView}')) {
      return reply(request, progress);
    }
    return reply(request, <String, String>{
      'message': 'unbekannt',
    }, status: 404);
  }

  test('liest beide Views für genau dieses Konto', () async {
    final ProgressSnapshot snapshot = await repository(
      (r) => views(
        r,
        wallet: <Object>[
          <String, Object>{'coin_balance': 150},
        ],
        progress: <Object>[
          <String, Object>{'xp': 30, 'score': 30},
        ],
      ),
    ).read(userId);

    expect(
      snapshot,
      const ProgressSnapshot(coinBalance: 150, xp: 30, score: 30),
    );
    expect(requests, hasLength(2));
    for (final http.Request r in requests) {
      expect(r.method, 'GET');
      // Die Views zeigen über RLS ohnehin nur die eigene Zeile. Der Filter
      // steht trotzdem da: wenn eine Policy sich ändert, kommt keine fremde
      // Zeile als eigene an.
      expect(r.url.queryParameters['user_id'], 'eq.$userId');
    }
  });

  test('ohne Zeile ist der Stand null, nicht ein Fehler', () async {
    // Ein Konto, dessen Profil noch entsteht, hat in beiden Views keine
    // Zeile (die Views hängen an `app.profiles`).
    final ProgressSnapshot snapshot = await repository(views).read(userId);

    expect(snapshot, ProgressSnapshot.zero);
  });

  test('ein Fehler des Servers wird ProgressUnavailable', () async {
    await expectLater(
      repository(
        (r) => reply(r, <String, Object?>{
          'code': '42501',
          'message': 'permission denied',
          'details': null,
          'hint': null,
        }, status: 401),
      ).read(userId),
      throwsA(
        isA<ProgressUnavailable>().having((e) => e.code, 'code', '42501'),
      ),
    );
  });

  test('kein Netz wird ProgressUnavailable', () async {
    await expectLater(
      repository((r) => throw const SocketException('offline')).read(userId),
      throwsA(isA<ProgressUnavailable>()),
    );
  });

  test('eine unlesbare Zahl wird ProgressUnavailable, nicht 0', () async {
    await expectLater(
      repository(
        (r) => views(
          r,
          wallet: <Object>[
            <String, Object>{'coin_balance': 'viel'},
          ],
          progress: <Object>[
            <String, Object>{'xp': 0, 'score': 0},
          ],
        ),
      ).read(userId),
      throwsA(isA<ProgressUnavailable>()),
    );
  });

  test('die Spaltennamen stehen so in der Migration', () {
    final String sql = File(
      'supabase/migrations/20261022102352_collection_progression_foundation.sql',
    ).readAsStringSync();
    expect(
      sql,
      contains(
        'create view public.wallet_balance with(security_invoker=true) as '
        'select p.id as user_id,coalesce(b.coin_balance,0)::bigint as '
        'coin_balance',
      ),
    );
    expect(
      sql,
      contains(
        'create view public.progress_totals with(security_invoker=true) as '
        'select p.id as user_id,coalesce(t.xp,0)::bigint as '
        'xp,coalesce(t.score,0)::bigint as score',
      ),
    );
  });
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
