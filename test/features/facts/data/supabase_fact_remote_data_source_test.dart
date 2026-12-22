import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  SupabaseClient clientWith(MockClientHandler handler) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient(handler),
    );
    addTearDown(client.dispose);
    return client;
  }

  http.Response json(http.Request request, int status, Object? body) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  test(
    'ein Server, der nie antwortet, wird ein Fehlschlag (E-141)',
    () async {
      final SupabaseClient client = clientWith(
        (http.Request request) => Completer<http.Response>().future,
      );

      await expectLater(
        SupabaseFactRemoteDataSource(
          client,
          timeout: const Duration(milliseconds: 50),
        ).fetchFactById(7),
        throwsA(isA<FactBackendUnreachable>()),
      );
    },
    timeout: const Timeout(Duration(seconds: 10)),
  );

  group('get_my_archived_facts (P96)', () {
    test(
      'ruft die Funktion ohne Argumente und reicht die Liste durch',
      () async {
        final List<http.Request> requests = <http.Request>[];
        final SupabaseClient client = clientWith((http.Request request) async {
          requests.add(request);
          return json(request, 200, <Object?>[
            <String, Object?>{'id': 7, 'titel': 'A'},
          ]);
        });

        final Object? raw = await SupabaseFactRemoteDataSource(
          client,
        ).fetchMyArchivedFacts();

        expect(raw, <Object?>[
          <String, Object?>{'id': 7, 'titel': 'A'},
        ]);
        final http.Request request = requests.single;
        expect(request.method, 'POST');
        expect(request.url.path, '/rest/v1/rpc/get_my_archived_facts');
      },
    );

    test('fehlt die Funktion, kommt PGRST202 als Ablehnung heraus', () async {
      final SupabaseClient client = clientWith(
        (http.Request request) async => json(request, 404, <String, Object?>{
          'code': 'PGRST202',
          'message': 'Could not find the function',
          'details': null,
          'hint': null,
        }),
      );

      await expectLater(
        SupabaseFactRemoteDataSource(client).fetchMyArchivedFacts(),
        throwsA(
          isA<FactRequestRejected>().having(
            (FactRequestRejected failure) => failure.code,
            'code',
            'PGRST202',
          ),
        ),
      );
    });

    test('ohne Konto ist es eine verweigerte Berechtigung', () async {
      final SupabaseClient client = clientWith(
        (http.Request request) async => json(request, 403, <String, Object?>{
          'code': '42501',
          'message': 'registered account required',
          'details': null,
          'hint': null,
        }),
      );

      await expectLater(
        SupabaseFactRemoteDataSource(client).fetchMyArchivedFacts(),
        throwsA(isA<FactAccessDenied>()),
      );
    });
  });
}
