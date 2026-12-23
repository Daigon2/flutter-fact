import 'dart:convert';

import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../../support/in_memory_pkce_storage.dart';

void main() {
  // Gemessen gegen PostgREST 16.1 (P113, E-320): ein abgelaufenes Token kommt
  // als PGRST303, eines mit falscher Signatur als PGRST301.
  for (final (String code, String message) in <(String, String)>[
    ('PGRST301', 'No suitable key or wrong key type'),
    ('PGRST303', 'JWT expired'),
  ]) {
    test('$code heißt: nicht angemeldet', () async {
      final SupabaseClient client = SupabaseClient(
        'https://projekt.test',
        'sb_publishable_test',
        authOptions: AuthClientOptions(
          autoRefreshToken: false,
          pkceAsyncStorage: InMemoryPkceStorage(),
        ),
        httpClient: MockClient(
          (http.Request request) async => http.Response(
            jsonEncode(<String, Object?>{'code': code, 'message': message}),
            401,
            headers: <String, String>{'content-type': 'application/json'},
            request: request,
          ),
        ),
      );
      addTearDown(client.dispose);

      await expectLater(
        SupabaseFactRemoteDataSource(client).fetchFactById(1),
        throwsA(
          isA<FactAccessDenied>().having(
            (FactAccessDenied f) => f.code,
            'code',
            code,
          ),
        ),
      );
    });
  }
}
