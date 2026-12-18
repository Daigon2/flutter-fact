import 'dart:convert';

import 'package:fact_app/features/progression/data/supabase_medal_repository.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_my_medals` (P23).
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';

  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  Map<String, Object?> answer({Object? medals, Object? cities}) =>
      <String, Object?>{
        'medals':
            medals ??
            <Object?>[
              <String, Object?>{
                'key': 'collector',
                'title': 'Geschichtensammler',
                'thresholds': <int>[10, 50, 200, 750],
                'value': 42,
                'tier': 0,
                'awarded_at': '2026-12-18T10:00:00Z',
                'tier_reached_at': '2026-12-18T10:00:00Z',
              },
              <String, Object?>{
                'key': 'nightowl',
                'title': 'Nachteule',
                'thresholds': <int>[1, 10, 30, 100],
                'value': 0,
                'tier': -1,
                'awarded_at': null,
                'tier_reached_at': null,
              },
            ],
        'city_steps': <int>[10, 25, 50, 80],
        'cities':
            cities ??
            <Object?>[
              <String, Object?>{
                'slug': 'goettingen',
                'name_de': 'Göttingen',
                'name_en': null,
                'have': 10,
                'total': 10,
                'pct': 100,
                'tier': 3,
                'sealed': true,
              },
            ],
      };

  /// Ein Client, der als [signedInAs] angemeldet ist. [onCall] darf die
  /// Sitzung wechseln, während die Anfrage läuft.
  Future<SupabaseMedalRepository> repository({
    String? signedInAs = anna,
    Object? body,
    int status = 200,
    Future<void> Function(SupabaseClient client)? onCall,
  }) async {
    late SupabaseClient client;
    String? user = signedInAs;
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return reply(request, <String, Object?>{
            'access_token': 'token-$user',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': user,
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        calls.add(request);
        if (onCall != null) {
          user = bert;
          await onCall(client);
        }
        return reply(request, body ?? answer(), status: status);
      }),
    );
    addTearDown(client.dispose);
    if (signedInAs != null) {
      await client.auth.signInWithPassword(email: 'a@b.de', password: 'x');
    }
    return SupabaseMedalRepository(client);
  }

  test('ruft get_my_medals ohne Parameter', () async {
    await (await repository()).mine(anna);

    expect(calls.single.url.path, endsWith('/rpc/get_my_medals'));
    expect(calls.single.headers['authorization'], 'Bearer token-$anna');
  });

  test('liest Medaillen, Stufen und Städte', () async {
    final MedalBoard board = await (await repository()).mine(anna);

    expect(board.medals.map((m) => m.key), <String>['collector', 'nightowl']);
    expect(board.medals.first.tier, MedalTier.bronze);
    expect(board.medals.first.value, 42);
    expect(board.medals.first.thresholds, <int>[10, 50, 200, 750]);
    expect(board.medals.last.tier, isNull);
    expect(board.citySteps, <int>[10, 25, 50, 80]);
    final CityMedalProgress city = board.cities.single;
    expect(city.slug, 'goettingen');
    expect(city.names, <String, String>{'de': 'Göttingen'});
    expect(city.tier, MedalTier.platinum);
    expect(city.sealed, isTrue);
    expect(city.percent, 100);
  });

  test('fragt nicht, wenn die Sitzung einem anderen Konto gehört', () async {
    await expectLater(
      (await repository(signedInAs: bert)).mine(anna),
      throwsA(
        isA<MedalsUnavailable>().having(
          (e) => e.code,
          'code',
          'account_changed',
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test('ohne Sitzung auch nicht', () async {
    await expectLater(
      (await repository(signedInAs: null)).mine(anna),
      throwsA(isA<MedalsUnavailable>()),
    );
    expect(calls, isEmpty);
  });

  test('verwirft eine Antwort, die nach einem Kontowechsel ankommt', () async {
    final SupabaseMedalRepository medals = await repository(
      onCall: (SupabaseClient client) =>
          client.auth.signInWithPassword(email: 'b@b.de', password: 'x'),
    );

    await expectLater(
      medals.mine(anna),
      throwsA(
        isA<MedalsUnavailable>().having(
          (e) => e.code,
          'code',
          'account_changed',
        ),
      ),
    );
  });

  test('eine Stufe außerhalb von -1 bis 3 ist unlesbar', () async {
    final Map<String, Object?> broken = answer(
      medals: <Object?>[
        <String, Object?>{
          'key': 'collector',
          'title': 'X',
          'thresholds': <int>[10, 50, 200, 750],
          'value': 1,
          'tier': 4,
        },
      ],
    );

    await expectLater(
      (await repository(body: broken)).mine(anna),
      throwsA(
        isA<MedalsUnavailable>().having((e) => e.code, 'code', 'unreadable'),
      ),
    );
  });

  test('eine Antwort ohne Liste ist unlesbar', () async {
    await expectLater(
      (await repository(body: <String, Object?>{'medals': 'x'})).mine(anna),
      throwsA(isA<MedalsUnavailable>()),
    );
  });

  test('ein Fehler des Servers bleibt ein Fehler', () async {
    await expectLater(
      (await repository(
        body: <String, Object?>{
          'code': '42501',
          'message': 'registered account required',
        },
        status: 403,
      )).mine(anna),
      throwsA(isA<MedalsUnavailable>()),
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
