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

  // Gemessen gegen PostgREST 16.1 (P113, E-320): ein abgelaufenes Token kommt
  // als PGRST303, eines mit falscher Signatur als PGRST301.
  for (final (String code, String message) in <(String, String)>[
    ('PGRST301', 'No suitable key or wrong key type'),
    ('PGRST303', 'JWT expired'),
  ]) {
    test('$code heißt: nicht angemeldet', () async {
      final SupabaseClient client = clientWith(
        (http.Request request) async => json(request, 401, <String, Object?>{
          'code': code,
          'message': message,
        }),
      );

      await expectLater(
        SupabaseFactRemoteDataSource(client).fetchFactById(1),
        throwsA(
          isA<FactAccessDenied>().having(
            (FactAccessDenied failure) => failure.code,
            'code',
            code,
          ),
        ),
      );
    });
  }

  test(
    'das Titelbild bekommt die Adresse dieses Servers davor (P128)',
    () async {
      const String id = '7d0f0a52-0000-4000-8000-000000000001';
      final SupabaseFactRemoteDataSource source = SupabaseFactRemoteDataSource(
        clientWith(
          (http.Request request) async => json(request, 200, <Object?>[
            <String, Object?>{
              'id': 1,
              'hint_media': <String, Object?>{
                'url': 'published-media/${id}_1600.jpg',
                'thumb_url': 'published-media/${id}_480.jpg',
                'width': 1600,
              },
            },
            <String, Object?>{'id': 2, 'hint_media': null},
          ]),
        ),
      );
      const String bucket =
          'https://projekt.test/storage/v1/object/public/published-media';
      final List<Object?> expected = <Object?>[
        <String, Object?>{
          'id': 1,
          'hint_media': <String, Object?>{
            'url': '$bucket/${id}_1600.jpg',
            'thumb_url': '$bucket/${id}_480.jpg',
            'width': 1600,
          },
        },
        <String, Object?>{'id': 2, 'hint_media': null},
      ];
      expect(
        await source.fetchPublishedFactPage(after: null, pageSize: 5),
        expected,
      );
      expect(await source.fetchFactById(1), expected);
    },
  );

  test('eine Seite fragt nach der letzten Kennung, nie mit OFFSET '
      '(E-322)', () async {
    final List<Map<String, String>> queries = <Map<String, String>>[];
    final SupabaseFactRemoteDataSource source = SupabaseFactRemoteDataSource(
      clientWith((http.Request request) async {
        queries.add(request.url.queryParameters);
        return json(request, 200, <Object?>[]);
      }),
    );

    await source.fetchPublishedFactPage(after: null, pageSize: 500);
    await source.fetchPublishedFactPage(after: 742, pageSize: 500);

    for (final Map<String, String> query in queries) {
      expect(query['order'], startsWith('id.asc'));
      expect(query['limit'], '500');
      expect(query, isNot(contains('offset')));
    }
    expect(queries.first, isNot(contains('id')));
    expect(queries.last['id'], 'gt.742');
  });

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
