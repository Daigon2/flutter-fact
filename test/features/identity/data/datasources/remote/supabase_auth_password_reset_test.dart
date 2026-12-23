import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../../support/in_memory_pkce_storage.dart';

/// P74: Rücksetz-Mail anfordern und den Link aus der Mail einlösen, gegen den
/// echten Vendor-Code über einem [MockClient].
///
/// Der Aufbau ist derselbe wie in `supabase_auth_remote_data_source_test.dart`
/// und dort begründet. Es geht kein Byte ins Netz.
void main() {
  late SupabaseClient client;
  late List<http.Request> requests;
  late StreamController<Uri> links;

  SupabaseAuthRemoteDataSource source(
    Future<http.Response> Function(http.Request request) respond, {
    Duration timeout = SupabaseAuthRemoteDataSource.authTimeout,
  }) {
    requests = <http.Request>[];
    links = StreamController<Uri>();
    // Nicht abwarten: ohne Hörer erfüllt sich `close()` nie.
    addTearDown(() => unawaited(links.close()));
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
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
      passwordResetLinks: links.stream,
    );
  }

  http.Response reply(http.Request request, Object body, {int status = 200}) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  final Map<String, dynamic> session = <String, dynamic>{
    'access_token': 'eyJhbGciOiJIUzI1NiJ9.ACCESS',
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'REFRESH',
    'user': <String, dynamic>{
      'id': 'u-1',
      'aud': 'authenticated',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
    },
  };

  Future<http.Response> ok(http.Request request) async =>
      request.url.path.endsWith('/token')
      ? reply(request, session)
      : reply(request, <String, dynamic>{});

  final Uri codeLink = Uri.parse('$passwordResetRedirectUrl?code=aus-der-mail');

  /// Hört auf Fehlschläge und Rücksprünge, solange der Test läuft.
  ({List<AuthFailure> failures, List<void> recoveries}) watch(
    SupabaseAuthRemoteDataSource target,
  ) {
    final List<AuthFailure> failures = <AuthFailure>[];
    final List<void> recoveries = <void>[];
    final StreamSubscription<AuthFailure> a = target
        .passwordResetLinkFailures()
        .listen(failures.add);
    final StreamSubscription<void> b = target.passwordRecoveries().listen(
      recoveries.add,
    );
    addTearDown(a.cancel);
    addTearDown(b.cancel);
    return (failures: failures, recoveries: recoveries);
  }

  group('Mail anfordern', () {
    test('schickt den Rücksprung in die App mit', () async {
      final SupabaseAuthRemoteDataSource target = source(ok);

      await target.requestPasswordReset(email: 'jan@example.de');

      final http.Request request = requests.single;
      expect(request.url.path, endsWith('/recover'));
      expect(
        request.url.queryParameters['redirect_to'],
        passwordResetRedirectUrl,
      );
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['email'], 'jan@example.de');
      // PKCE: der Code-Verifier bleibt auf diesem Gerät, die Mail trägt nur
      // die Prüfsumme.
      expect(body['code_challenge'], isA<String>());
    });

    test('zu viele Mails sind AuthRateLimited', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => reply(request, <String, dynamic>{
          'code': 429,
          'error_code': 'over_email_send_rate_limit',
          'msg': 'email rate limit exceeded',
        }, status: 429),
      );

      await expectLater(
        target.requestPasswordReset(email: 'jan@example.de'),
        throwsA(isA<AuthRateLimited>()),
      );
    });

    test('hängt nicht ewig', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request _) => Completer<http.Response>().future,
        timeout: Duration.zero,
      );

      await expectLater(
        target.requestPasswordReset(email: 'jan@example.de'),
        throwsA(
          isA<AuthBackendUnavailable>().having(
            (AuthBackendUnavailable f) => f.code,
            'code',
            'timeout',
          ),
        ),
      );
    });
  });

  group('Bestätigungsmail noch einmal (P117)', () {
    test('fragt GoTrue nach der Mail der Registrierung', () async {
      final SupabaseAuthRemoteDataSource target = source(ok);

      await target.resendConfirmationMail(email: 'jan@example.de');

      final http.Request request = requests.single;
      expect(request.url.path, endsWith('/resend'));
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['type'], 'signup');
      expect(body['email'], 'jan@example.de');
      // Wie bei der Registrierung: kein eigener Rücksprung. Der Link öffnet
      // die „Site URL“ des Projekts.
      expect(request.url.queryParameters, isNot(contains('redirect_to')));
    });

    test('zu viele Mails und kein Netz sind zwei Fehler', () async {
      final SupabaseAuthRemoteDataSource limited = source(
        (http.Request request) async => reply(request, <String, dynamic>{
          'code': 429,
          'error_code': 'over_email_send_rate_limit',
          'msg':
              'For security purposes, you can only request this after 42 '
              'seconds.',
        }, status: 429),
      );
      await expectLater(
        limited.resendConfirmationMail(email: 'jan@example.de'),
        throwsA(isA<AuthRateLimited>()),
      );

      final SupabaseAuthRemoteDataSource offline = source(
        (_) async => throw http.ClientException('Failed host lookup'),
      );
      await expectLater(
        offline.resendConfirmationMail(email: 'jan@example.de'),
        throwsA(isA<AuthBackendUnavailable>()),
      );
    });

    test('hängt nicht ewig', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request _) => Completer<http.Response>().future,
        timeout: Duration.zero,
      );
      await expectLater(
        target.resendConfirmationMail(email: 'jan@example.de'),
        throwsA(isA<AuthBackendUnavailable>()),
      );
    });
  });

  group('Link einlösen', () {
    test(
      'ein gültiger Link meldet PASSWORD_RECOVERY und keinen Fehler',
      () async {
        final SupabaseAuthRemoteDataSource target = source(ok);
        final watched = watch(target);
        await target.requestPasswordReset(email: 'jan@example.de');

        links.add(codeLink);
        await pumpEventQueue();

        expect(watched.failures, isEmpty);
        expect(watched.recoveries, hasLength(1));
        expect(target.currentSession().isSignedIn, isTrue);
        final http.Request exchange = requests.last;
        expect(exchange.url.queryParameters['grant_type'], 'pkce');
        expect(
          (jsonDecode(exchange.body) as Map<String, dynamic>)['auth_code'],
          'aus-der-mail',
        );
      },
    );

    test(
      'ein abgelaufener Link ist AuthResetLinkInvalid, ohne Anfrage',
      () async {
        final SupabaseAuthRemoteDataSource target = source(ok);
        final watched = watch(target);

        links.add(
          Uri.parse(
            '$passwordResetRedirectUrl?error=access_denied'
            '&error_code=otp_expired'
            '&error_description=Email+link+is+invalid+or+has+expired',
          ),
        );
        await pumpEventQueue();

        expect(watched.failures.single, isA<AuthResetLinkInvalid>());
        expect(watched.recoveries, isEmpty);
        expect(requests, isEmpty);
      },
    );

    test('derselbe Fehler im Fragment ebenso', () async {
      final SupabaseAuthRemoteDataSource target = source(ok);
      final watched = watch(target);

      links.add(
        Uri.parse(
          '$passwordResetRedirectUrl#error=access_denied&error_code=otp_expired',
        ),
      );
      await pumpEventQueue();

      expect(watched.failures.single, isA<AuthResetLinkInvalid>());
    });

    test(
      'ein Code, den der Server nicht kennt, ist AuthResetLinkInvalid',
      () async {
        final SupabaseAuthRemoteDataSource target = source(
          (http.Request request) async => request.url.path.endsWith('/token')
              ? reply(request, <String, dynamic>{
                  'code': 404,
                  'error_code': 'flow_state_not_found',
                  'msg': 'invalid flow state, no valid flow state found',
                }, status: 404)
              : reply(request, <String, dynamic>{}),
        );
        final watched = watch(target);
        await target.requestPasswordReset(email: 'jan@example.de');

        links.add(codeLink);
        await pumpEventQueue();

        expect(watched.failures.single, isA<AuthResetLinkInvalid>());
        expect(target.currentSession().isSignedIn, isFalse);
      },
    );

    test('auf einem anderen Gerät fehlt der Verifier', () async {
      // Keine Mail von diesem Gerät angefordert: PKCE kann den Code hier nicht
      // eintauschen. Das ist ein eigener Text, weil ein neuer Link auf
      // demselben fremden Gerät wieder scheitern würde.
      final SupabaseAuthRemoteDataSource target = source(ok);
      final watched = watch(target);

      links.add(codeLink);
      await pumpEventQueue();

      expect(watched.failures.single, isA<AuthResetLinkOtherDevice>());
      expect(requests, isEmpty);
    });

    test('kein Netz beim Einlösen ist AuthBackendUnavailable', () async {
      final SupabaseAuthRemoteDataSource target = source(
        (http.Request request) async => request.url.path.endsWith('/token')
            ? throw http.ClientException('Failed host lookup')
            : reply(request, <String, dynamic>{}),
      );
      final watched = watch(target);
      await target.requestPasswordReset(email: 'jan@example.de');

      links.add(codeLink);
      await pumpEventQueue();

      expect(watched.failures.single, isA<AuthBackendUnavailable>());
    });

    test('ein Link mit fertigem Token wird nicht eingelöst', () async {
      // Ohne diese Sperre könnte jede App und jede Webseite das Schema mit
      // einem fremden Token aufrufen, und `getSessionFromUrl` meldete den
      // Nutzer im Konto des Angreifers an, sogar im PKCE-Modus
      // (`gotrue_client.dart:1014-1060`).
      final SupabaseAuthRemoteDataSource target = source(ok);
      final watched = watch(target);

      links.add(
        Uri.parse(
          '$passwordResetRedirectUrl#access_token=FREMD&expires_in=3600'
          '&refresh_token=FREMD&token_type=bearer&type=recovery',
        ),
      );
      await pumpEventQueue();

      expect(watched.failures.single, isA<AuthResetLinkInvalid>());
      expect(watched.recoveries, isEmpty);
      expect(target.currentSession().isSignedIn, isFalse);
      expect(requests, isEmpty);
    });

    test('nach einem Fehlschlag wird der nächste Link eingelöst', () async {
      final SupabaseAuthRemoteDataSource target = source(ok);
      final watched = watch(target);

      links.add(Uri.parse('$passwordResetRedirectUrl?error=access_denied'));
      await pumpEventQueue();
      await target.requestPasswordReset(email: 'jan@example.de');
      links.add(codeLink);
      await pumpEventQueue();

      expect(watched.failures, hasLength(1));
      expect(watched.recoveries, hasLength(1));
    });
  });
}
