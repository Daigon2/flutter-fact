import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/facts/data/repositories/supabase_saved_facts_repository.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef _Respond = FutureOr<(int, Object?)> Function();

/// Der Adapter auf `saved_facts` und `set_saved`, ohne ein Byte im Netz.
void main() {
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  SupabaseSavedFactsRepository repository(_Respond respond) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        final (int status, Object? body) = await respond();
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseSavedFactsRepository(
      client,
      timeout: const Duration(milliseconds: 200),
    );
  }

  Map<String, Object?> error(String code, String message) => <String, Object?>{
    'code': code,
    'message': message,
    'details': null,
    'hint': null,
  };

  List<Object?> rows(List<int?> factIds) => <Object?>[
    for (final int? id in factIds) <String, Object?>{'fact_id': id},
  ];

  Future<void> save(SupabaseSavedFactsRepository repo) =>
      repo.setSaved(factId: 7, saved: true, operationId: 'op-1');

  test('liest nur die eigene Liste, das Älteste zuerst', () async {
    final List<int> ids = await repository(
      () => (200, rows(<int?>[4, 2])),
    ).savedFactIds('u-1');
    expect(ids, <int>[4, 2]);
    final Uri url = requests.single.url;
    expect(url.path, endsWith('/saved_facts'));
    expect(url.queryParameters['user_id'], 'eq.u-1');
    expect(url.queryParameters['order'], startsWith('saved_at.asc'));
  });

  test('merkt mit Fakt, Wunsch und Kennung', () async {
    await save(repository(() => (200, <String, Object?>{'ok': true})));
    expect(requests.single.url.path, endsWith('/rpc/set_saved'));
    expect(jsonDecode(requests.single.body), <String, Object?>{
      'p_fact_id': 7,
      'p_saved': true,
      'p_operation': 'op-1',
    });
  });

  test('ein Fakt, den es nicht mehr gibt, hat seinen eigenen Fehler', () async {
    await expectLater(
      save(repository(() => (400, error('22023', 'published fact required')))),
      throwsA(isA<SaveFactGone>()),
    );
  });

  test('alles andere ist nicht erreichbar, ohne Servertext', () async {
    final List<_Respond> answers = <_Respond>[
      () => (400, error('22023', 'operation conflict')),
      () => (403, error('42501', 'geheim')),
      () => throw http.ClientException('geheim'),
      () => Completer<(int, Object?)>().future,
    ];
    for (final _Respond respond in answers) {
      await expectLater(
        save(repository(respond)),
        throwsA(
          isA<SaveFactUnavailable>().having(
            (SaveFactUnavailable f) => f.toString(),
            'Text',
            isNot(contains('geheim')),
          ),
        ),
      );
    }
  });

  test('eine unlesbare Liste ist ein Fehlschlag, keine leere', () async {
    await expectLater(
      repository(() => (200, rows(<int?>[null]))).savedFactIds('u-1'),
      throwsA(isA<SaveFactUnavailable>()),
    );
  });
}
