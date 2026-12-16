import 'dart:async';

import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'ein Server, der nie antwortet, wird ein Fehlschlag (E-141)',
    () async {
      final SupabaseClient client = SupabaseClient(
        'https://projekt.test',
        'sb_publishable_test',
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient(
          (http.Request request) => Completer<http.Response>().future,
        ),
      );
      addTearDown(client.dispose);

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
}
