import 'dart:convert';

import 'package:fact_app/features/progression/data/supabase_showcase_repository.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `get_my_customization` und `set_showcase_medal` (P62).
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';
  const String collectorId = 'aaaaaaaa-0000-4000-8000-000000000001';
  const String owlId = 'aaaaaaaa-0000-4000-8000-000000000002';

  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  Map<String, Object?> customization({
    int version = 3,
    List<Object?>? selected,
  }) => <String, Object?>{
    'version': version,
    'equipment': <Object?>[],
    'owned_items': <Object?>[],
    'selected_medals':
        selected ??
        <Object?>[
          <String, Object?>{
            'medal_id': owlId,
            'key': 'nightowl',
            'title': 'Nachteule',
            'position': 2,
          },
          <String, Object?>{
            'medal_id': collectorId,
            'key': 'collector',
            'title': 'Geschichtensammler',
            'position': 1,
          },
        ],
    'earned_medals': <Object?>[
      <String, Object?>{
        'medal_id': collectorId,
        'key': 'collector',
        'title': 'Geschichtensammler',
        'public_safe': true,
        'status': 'active',
      },
      <String, Object?>{
        'medal_id': owlId,
        'key': 'nightowl',
        'title': 'Nachteule',
        'public_safe': true,
        'status': 'active',
      },
    ],
  };

  Future<SupabaseShowcaseRepository> repository({
    String? signedInAs = anna,
    http.Response Function(http.Request request)? onRpc,
    bool switchAccount = false,
  }) async {
    String? user = signedInAs;
    late SupabaseClient client;
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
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
        if (switchAccount && user != bert) {
          user = bert;
          await client.auth.signInWithPassword(email: 'b@b.de', password: 'x');
        }
        return onRpc?.call(request) ?? reply(request, customization());
      }),
    );
    addTearDown(client.dispose);
    if (signedInAs != null) {
      await client.auth.signInWithPassword(email: 'a@b.de', password: 'x');
    }
    return SupabaseShowcaseRepository(client);
  }

  test('liest Vitrine und Stand, in Platzfolge', () async {
    final MedalShowcase showcase = await (await repository()).mine(anna);
    expect(showcase.keys, <String>['collector', 'nightowl']);
    expect(showcase.version, 3);
    expect(calls.single.url.path, endsWith('/rpc/get_my_customization'));
  });

  test('ohne Konto oder mit anderem Konto keine Anfrage', () async {
    await expectLater(
      (await repository(signedInAs: null)).mine(anna),
      throwsA(isA<ShowcaseUnavailable>()),
    );
    await expectLater(
      (await repository()).mine(bert),
      throwsA(isA<ShowcaseUnavailable>()),
    );
    expect(calls, isEmpty);
  });

  test('eine Antwort nach dem Kontowechsel wird verworfen', () async {
    await expectLater(
      (await repository(switchAccount: true)).mine(anna),
      throwsA(
        isA<ShowcaseUnavailable>().having(
          (ShowcaseUnavailable e) => e.code,
          'code',
          'account_changed',
        ),
      ),
    );
  });

  test('eine unlesbare Antwort ist ein Fehler', () async {
    await expectLater(
      (await repository(
        onRpc: (r) => reply(r, <String, Object?>{'version': 'x'}),
      )).mine(anna),
      throwsA(isA<ShowcaseUnavailable>()),
    );
  });

  test('wählt über die Kennung der Medaille, mit Stand und Kennung des '
      'Vorgangs, und liest danach neu', () async {
    final SupabaseShowcaseRepository repo = await repository(
      onRpc: (r) => r.url.path.endsWith('/set_showcase_medal')
          ? reply(r, <String, Object?>{'version': 4})
          : reply(
              r,
              customization(
                version: calls.length > 2 ? 4 : 3,
                selected: calls.length > 2
                    ? <Object?>[
                        <String, Object?>{
                          'medal_id': owlId,
                          'key': 'nightowl',
                          'title': 'Nachteule',
                          'position': 1,
                        },
                      ]
                    : null,
              ),
            ),
    );
    final MedalShowcase after = await repo.select(
      anna,
      key: 'collector',
      selected: false,
      expectedVersion: 3,
    );
    final http.Request write = calls.firstWhere(
      (http.Request r) => r.url.path.endsWith('/rpc/set_showcase_medal'),
    );
    final Map<String, Object?> body =
        jsonDecode(write.body) as Map<String, Object?>;
    expect(body['p_medal_id'], collectorId);
    expect(body['p_selected'], false);
    expect(body['p_expected_version'], 3);
    expect(body['p_operation'], isA<String>());
    expect(after.keys, <String>['nightowl']);
    expect(after.version, 4);
  });

  test('ein Versionskonflikt heißt conflict', () async {
    final SupabaseShowcaseRepository repo = await repository(
      onRpc: (r) => r.url.path.endsWith('/set_showcase_medal')
          ? reply(r, <String, Object?>{
              'code': '40001',
              'message': 'customization version conflict',
            }, status: 409)
          : reply(r, customization()),
    );
    await expectLater(
      repo.select(anna, key: 'collector', selected: true, expectedVersion: 1),
      throwsA(
        isA<ShowcaseUnavailable>().having(
          (ShowcaseUnavailable e) => e.code,
          'code',
          'conflict',
        ),
      ),
    );
  });

  test('eine Medaille ohne Kennung wird nicht geschickt', () async {
    final SupabaseShowcaseRepository repo = await repository();
    await expectLater(
      repo.select(anna, key: 'walker', selected: true, expectedVersion: 3),
      throwsA(
        isA<ShowcaseUnavailable>().having(
          (ShowcaseUnavailable e) => e.code,
          'code',
          'not_earned',
        ),
      ),
    );
    expect(
      calls.where(
        (http.Request r) => r.url.path.endsWith('/rpc/set_showcase_medal'),
      ),
      isEmpty,
    );
  });
}
