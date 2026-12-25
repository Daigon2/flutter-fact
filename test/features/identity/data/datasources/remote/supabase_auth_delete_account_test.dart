import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Konto löschen (P14, P79) gegen den echten Vendor-Code über einem [MockClient].
void main() {
  late SupabaseClient client;
  late List<http.Request> requests;

  http.Response reply(http.Request request, Object? body, [int status = 200]) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  /// Eine Datenquelle mit angemeldetem Konto `u-1`. [respond] bekommt nur die
  /// Aufrufe an die Datenbank.
  Future<SupabaseAuthRemoteDataSource> signedIn(
    FutureOr<http.Response> Function(http.Request request) respond, {
    Duration timeout = SupabaseAuthRemoteDataSource.authTimeout,
    Duration shortTimeout = SupabaseAuthRemoteDataSource.shortAuthTimeout,
  }) async {
    requests = <http.Request>[];
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((http.Request request) async {
        if (request.url.path.startsWith('/auth/')) {
          return reply(request, <String, dynamic>{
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
          });
        }
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(email: 'a@b.test', password: 'geheim');
    return SupabaseAuthRemoteDataSource(
      client,
      timeout: timeout,
      shortTimeout: shortTimeout,
    );
  }

  Matcher failsWith<T extends AuthFailure>(String? code) =>
      throwsA(isA<T>().having((T failure) => failure.code, 'code', code));

  /// Eine Absage der Function, wie `_shared/http.ts` sie schreibt.
  http.Response refused(http.Request request, int status, String code) =>
      reply(request, <String, dynamic>{'error': code}, status);

  group('deleteAccount', () {
    test('ruft die Function ohne jede Angabe, welches Konto', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) =>
            reply(request, <String, dynamic>{'state': 'deleted'}),
      );

      expect(await target.deleteAccount(), AccountDeletionOutcome.deleted);

      expect(requests.single.url.path, '/functions/v1/delete-account');
      expect(requests.single.url.query, isEmpty);
      expect(
        requests.single.headers['Authorization'],
        'Bearer eyJhbGciOiJIUzI1NiJ9.ACCESS',
      );
      final Map<String, dynamic> body =
          jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(body.keys, <String>['operation_id']);
      expect(body['operation_id'], matches(RegExp(r'^[0-9a-f-]{36}$')));
    });

    test(
      'der Wunsch zu den Geschichten geht nur mit, wenn er da ist',
      () async {
        final SupabaseAuthRemoteDataSource target = await signedIn(
          (http.Request request) =>
              reply(request, <String, dynamic>{'state': 'deleted'}),
        );
        await target.deleteAccount(removeStories: true);

        final Map<String, dynamic> body =
            jsonDecode(requests.single.body) as Map<String, dynamic>;
        expect(body['remove_stories'], isTrue);
      },
    );

    test('fehlt dem Server der Schlüssel, hat er nichts getan', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => refused(request, 503, 'not_configured'),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('not_configured'),
      );
    });

    test('die Function heißt im Repository genauso', () {
      expect(
        File(
          'supabase/functions/'
          '${SupabaseAuthRemoteDataSource.deleteAccountFunction}/index.ts',
        ).existsSync(),
        isTrue,
      );
    });

    test(
      'geschlossen, aber noch nicht leer, ist ein eigener Ausgang',
      () async {
        final SupabaseAuthRemoteDataSource target = await signedIn(
          (http.Request request) =>
              reply(request, <String, dynamic>{'state': 'closed'}, 202),
        );

        expect(await target.deleteAccount(), AccountDeletionOutcome.closed);
      },
    );

    test('eine aktive Rolle bekommt ihren eigenen Fehler', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => refused(request, 409, 'active_role'),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthAccountHasRole>('active_role'),
      );
    });

    test('jede andere Absage ist eine Absage', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => refused(request, 401, 'sign_in_required'),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('sign_in_required'),
      );
    });

    test('fehlt die Function am Server, ist das eine Absage', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Requested function was not found',
        }, 404),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('refused'),
      );
    });

    test('ein Fehler des Servers sagt nicht, das Konto bestehe noch', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => refused(request, 502, 'upstream_down'),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthBackendUnavailable>('upstream_down'),
      );
    });

    test('eine Antwort ohne Bestätigung gilt nicht als Erfolg', () async {
      for (final Object? body in <Object?>[
        null,
        <String, dynamic>{},
        <String, dynamic>{'state': 'done'},
        <String, dynamic>{
          'data': <String, dynamic>{'deleted': true},
        },
      ]) {
        final SupabaseAuthRemoteDataSource target = await signedIn(
          (http.Request request) => reply(request, body),
        );
        await expectLater(
          target.deleteAccount(),
          failsWith<AuthBackendUnavailable>('delete_account_unconfirmed'),
          reason: '$body',
        );
      }
    });

    test('wartet, aber nicht ewig', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (_) => Completer<http.Response>().future,
        timeout: Duration.zero,
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthBackendUnavailable>('unanswered'),
      );
    });

    test('ohne Anmeldung geht nichts hinaus', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, null),
      );
      await target.signOut();

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('not_signed_in'),
      );
      await expectLater(
        target.accountExists(),
        failsWith<AuthRequestRejected>('not_signed_in'),
      );
      expect(requests, isEmpty);
    });
  });

  group('canDeleteAccount', () {
    test('fragt die Function, ohne etwas auszulösen', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) =>
            reply(request, <String, dynamic>{'state': 'ready'}),
      );

      expect(await target.canDeleteAccount(), isTrue);
      expect(requests.single.url.path, '/functions/v1/delete-account');
      expect(jsonDecode(requests.single.body), <String, dynamic>{
        'action': 'ready',
      });
    });

    test('jede andere Antwort heißt nein, ohne zu werfen', () async {
      final List<FutureOr<http.Response> Function(http.Request)> answers =
          <FutureOr<http.Response> Function(http.Request)>[
            // Der Server kennt die Function nicht.
            (http.Request request) =>
                reply(request, <String, dynamic>{'code': 'NOT_FOUND'}, 404),
            // Sie ist da, aber der Schlüssel oder die Migration fehlt.
            (http.Request request) => refused(request, 503, 'not_configured'),
            (http.Request request) => reply(request, <String, dynamic>{}),
            (http.Request request) => reply(request, null),
            (http.Request request) => throw http.ClientException('kein Netz'),
            (_) => Completer<http.Response>().future,
          ];
      for (final (int index, answer) in answers.indexed) {
        final SupabaseAuthRemoteDataSource target = await signedIn(
          answer,
          shortTimeout: const Duration(milliseconds: 200),
        );
        expect(await target.canDeleteAccount(), isFalse, reason: '$index');
      }
    });
  });

  group('accountExists', () {
    test('fragt nach der eigenen Profilzeile', () async {
      List<Object> rows = <Object>[
        <String, dynamic>{'id': 'u-1'},
      ];
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, rows),
      );

      expect(await target.accountExists(), isTrue);
      expect(requests.single.url.path, '/rest/v1/profiles');
      expect(requests.single.url.queryParameters['id'], 'eq.u-1');

      rows = <Object>[];
      expect(await target.accountExists(), isFalse);
    });

    test('endet die Sitzung währenddessen, heißt keine Zeile nicht '
        '„gelöscht“', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn((
        http.Request request,
      ) async {
        await client.auth.signOut();
        return reply(request, <Object>[]);
      });

      await expectLater(
        target.accountExists(),
        failsWith<AuthRequestRejected>('not_signed_in'),
      );
    });

    test('kein Netz ist keine Antwort', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (_) => Completer<http.Response>().future,
        shortTimeout: Duration.zero,
      );

      await expectLater(
        target.accountExists(),
        failsWith<AuthBackendUnavailable>('timeout'),
      );
    });
  });

  group('ownUsername (P60)', () {
    test('liest nur die eigene Zeile und nur den Namen', () async {
      Object? name = 'janek';
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <Object>[
          <String, dynamic>{'username': name},
        ]),
      );

      expect(await target.ownUsername('u-1'), 'janek');
      expect(requests.single.url.path, '/rest/v1/profiles');
      expect(requests.single.url.queryParameters['id'], 'eq.u-1');
      expect(requests.single.url.queryParameters['select'], 'username');

      name = null;
      expect(await target.ownUsername('u-1'), isNull);
      name = '';
      expect(await target.ownUsername('u-1'), isNull);
    });

    test('ein anderes Konto bekommt keine Antwort', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <Object>[]),
      );

      await expectLater(
        target.ownUsername('u-2'),
        failsWith<AuthRequestRejected>('not_signed_in'),
      );
    });
  });
}
