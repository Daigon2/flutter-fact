// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

/// P121, E-690: nur der Server beendet eine Sitzung, nie das Netz. Mit dem
/// echten Client von Supabase und einem abgelaufenen Schlüssel, den er
/// erneuern will.
void main() {
  const AuthSession signedIn = AuthSession.signedIn(userId: 'user-1');

  /// Was die App nach dem Erneuern von der Sitzung hört, zuletzt der Stand.
  List<AuthSession> afterRefresh(Future<http.Response> Function() answer) {
    final List<AuthSession> seen = <AuthSession>[];
    // Der Client versucht es ohne Netz etliche Sekunden lang.
    fakeAsync((FakeAsync time) {
      int asked = 0;
      final SupabaseClient client = SupabaseClient(
        'https://projekt.test',
        'sb_publishable_test',
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient((_) {
          asked++;
          return answer();
        }),
      );
      final SupabaseAuthRemoteDataSource source = SupabaseAuthRemoteDataSource(
        client,
      );
      unawaited(client.auth.setInitialSession(_expiredSession));
      final StreamSubscription<AuthSession> changes = source
          .sessionChanges()
          .listen(seen.add, onError: (_) {});
      unawaited(client.auth.refreshSession().then((_) {}, onError: (_) {}));
      time.elapse(const Duration(minutes: 5));
      expect(asked, greaterThan(0));
      seen.add(source.currentSession());
      unawaited(changes.cancel());
      unawaited(client.dispose());
      time.elapse(const Duration(minutes: 1));
    });
    return seen;
  }

  for (final MapEntry<String, Future<http.Response> Function()> trouble
      in <String, Future<http.Response> Function()>{
        'kein Netz': () async => throw const SocketException('kein Netz'),
        'der Server ist kaputt': () async => http.Response('oops', 503),
        'die Anmeldeseite eines WLANs': () async =>
            http.Response('<html>Willkommen</html>', 200),
      }.entries) {
    test('${trouble.key}: die Sitzung bleibt', () {
      expect(afterRefresh(trouble.value), everyElement(signedIn));
    });
  }

  test('der Server nimmt den Schlüssel nicht mehr: die Sitzung endet', () {
    final List<AuthSession> seen = afterRefresh(
      () async => http.Response(
        jsonEncode(<String, Object>{
          'code': 'refresh_token_not_found',
          'message': 'Invalid Refresh Token: Refresh Token Not Found',
        }),
        400,
        headers: <String, String>{'x-supabase-api-version': '2024-01-01'},
      ),
    );
    expect(seen.last, const AuthSession.signedOut());
  });
}

final String _expiredSession = () {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final int expiresAt = DateTime.utc(2026).millisecondsSinceEpoch ~/ 1000;
  return jsonEncode(<String, Object?>{
    'access_token': <String>[
      part(<String, String>{'alg': 'HS256', 'typ': 'JWT'}),
      part(<String, Object>{'sub': 'user-1', 'exp': expiresAt}),
      'unterschrift',
    ].join('.'),
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': expiresAt,
    'refresh_token': 'r',
    'user': <String, Object?>{
      'id': 'user-1',
      'aud': 'authenticated',
      'created_at': '2026-12-01T00:00:00Z',
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
    },
  });
}();
