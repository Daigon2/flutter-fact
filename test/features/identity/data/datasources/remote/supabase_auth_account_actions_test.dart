import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Zeitlimit, Abmelden, neues Passwort und das Ereignis `PASSWORD_RECOVERY`
/// (P40), gegen den echten Vendor-Code über einem [MockClient].
///
/// Der Aufbau ist derselbe wie in `supabase_auth_remote_data_source_test.dart`
/// und dort begründet.
void main() {
  late SupabaseClient client;
  late List<http.Request> requests;

  SupabaseAuthRemoteDataSource source(
    Future<http.Response> Function(http.Request request) respond, {
    Duration timeout = SupabaseAuthRemoteDataSource.authTimeout,
    Duration shortTimeout = SupabaseAuthRemoteDataSource.shortAuthTimeout,
  }) {
    requests = <http.Request>[];
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _MemoryStorage(),
      ),
      httpClient: MockClient((http.Request request) {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseAuthRemoteDataSource(
      client,
      timeout: timeout,
      shortTimeout: shortTimeout,
    );
  }

  http.Response reply(http.Request request, Object body, {int status = 200}) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  final Map<String, dynamic> user = <String, dynamic>{
    'id': 'u-1',
    'aud': 'authenticated',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
  };

  final Map<String, dynamic> session = <String, dynamic>{
    'access_token': 'eyJhbGciOiJIUzI1NiJ9.ACCESS',
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'REFRESH',
    'user': user,
  };

  /// Eine Antwort, die nie kommt, wie in einem Funkloch.
  Future<http.Response> silence(http.Request _) =>
      Completer<http.Response>().future;

  Future<void> signIn(SupabaseAuthRemoteDataSource target) =>
      target.signInWithPassword(email: 'jan@example.de', password: 'geheim');

  group('Zeitlimit', () {
    final Matcher timedOut = throwsA(
      isA<AuthBackendUnavailable>().having(
        (AuthBackendUnavailable failure) => failure.code,
        'code',
        'timeout',
      ),
    );

    test('die Werte der PWA: 15 und 8 Sekunden', () {
      expect(
        SupabaseAuthRemoteDataSource.authTimeout,
        const Duration(milliseconds: 15000),
      );
      expect(
        SupabaseAuthRemoteDataSource.shortAuthTimeout,
        const Duration(milliseconds: 8000),
      );
    });

    test('Anmelden und Registrieren hängen nicht ewig', () async {
      final SupabaseAuthRemoteDataSource target = source(
        silence,
        timeout: Duration.zero,
      );

      await expectLater(signIn(target), timedOut);
      await expectLater(
        target.signUpWithPassword(
          email: 'jan@example.de',
          password: 'geheim',
          name: 'jan',
          hometown: 'München',
        ),
        timedOut,
      );
    });

    test('Namensprüfung und Name setzen nehmen das kurze Limit', () async {
      // Das lange bleibt auf 15 Sekunden: griffe es hier, liefe der Test in
      // seine eigene Zeitgrenze statt in die erwartete Antwort.
      final SupabaseAuthRemoteDataSource target = source(
        silence,
        shortTimeout: Duration.zero,
      );

      await expectLater(target.checkUsernameTaken('jan'), timedOut);
      await expectLater(
        target.setUsername(userId: 'u-1', username: 'jan'),
        timedOut,
      );
    });
  });

  group('Abmelden', () {
    test('meldet ab und widerruft die Sitzung auf dem Server', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => request.url.path.endsWith('/logout')
            ? reply(request, <String, dynamic>{})
            : reply(request, session),
      );
      await signIn(target);
      expect(target.currentSession().userId, 'u-1');

      await target.signOut();

      expect(target.currentSession(), const AuthSession.signedOut());
      expect(requests.last.url.path, endsWith('/logout'));
    });

    test('ein Fehler des Servers hält das Abmelden nicht auf', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => request.url.path.endsWith('/logout')
            ? reply(request, <String, dynamic>{'msg': 'kaputt'}, status: 500)
            : reply(request, session),
      );
      await signIn(target);

      await target.signOut();

      expect(target.currentSession(), const AuthSession.signedOut());
    });
  });

  group('Neues Passwort', () {
    test('schickt genau das Passwort an das eigene Konto', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => request.url.path.endsWith('/user')
            ? reply(request, user)
            : reply(request, session),
      );
      await signIn(target);

      await target.updatePassword('neu und lang');

      expect(requests.last.method, 'PUT');
      final Object? body = jsonDecode(requests.last.body);
      expect((body! as Map<String, dynamic>)['password'], 'neu und lang');
    });

    test('dasselbe Passwort noch einmal wird abgelehnt', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => request.url.path.endsWith('/user')
            ? reply(request, <String, dynamic>{
                'code': 'same_password',
                'error_code': 'same_password',
                'msg': 'New password should be different',
              }, status: 422)
            : reply(request, session),
      );
      await signIn(target);

      await expectLater(
        target.updatePassword('geheim'),
        throwsA(isA<AuthPasswordRejected>()),
      );
    });
  });

  group('PASSWORD_RECOVERY', () {
    test(
      'kommt nach dem Link aus der Mail, nicht nach einer Anmeldung',
      () async {
        final SupabaseAuthRemoteDataSource target = source(
          (http.Request request) async => reply(request, session),
        );
        int recoveries = 0;
        final StreamSubscription<void> subscription = target
            .passwordRecoveries()
            .listen((_) => recoveries++);
        addTearDown(subscription.cancel);

        await signIn(target);
        await pumpEventQueue();
        expect(recoveries, 0);

        // Der echte Weg von `supabase_flutter`: die Mail anfordern legt den
        // Code-Verifier ab, der geöffnete Link tauscht den Code ein.
        await client.auth.resetPasswordForEmail('jan@example.de');
        await client.auth.exchangeCodeForSession('code-aus-dem-link');
        await pumpEventQueue();

        expect(recoveries, 1);
        expect(target.currentSession().isSignedIn, isTrue);
      },
    );
  });
}

class _MemoryStorage implements GotrueAsyncStorage {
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
