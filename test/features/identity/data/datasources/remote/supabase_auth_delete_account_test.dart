import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Konto löschen (P14) gegen den echten Vendor-Code über einem [MockClient].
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

  group('deleteAccount', () {
    test('ruft die Funktion ohne jede Angabe, welches Konto', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <String, dynamic>{
          'api_version': 1,
          'data': <String, dynamic>{'deleted': true, 'already_deleted': false},
        }),
      );

      await target.deleteAccount();

      expect(requests.single.url.path, '/rest/v1/rpc/delete_my_account');
      expect(requests.single.url.query, isEmpty);
      expect(jsonDecode(requests.single.body), isEmpty);
    });

    test('eine aktive Rolle bekommt ihren eigenen Fehler', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <String, dynamic>{
          'code': '55000',
          'message': 'active role must be revoked before account deletion',
        }, 400),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthAccountHasRole>('55000'),
      );
    });

    test('jede andere Absage ist eine Absage', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <String, dynamic>{
          'code': '42501',
          'message': 'registered account required',
        }, 403),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('42501'),
      );
    });

    // P91: die Produktion bekommt delete_my_account nicht (Dairen, D10). Ruft
    // der alte Weg sie trotzdem, antwortet PostgREST mit 404 und PGRST202.
    // Das ist eine Absage wie jede andere, kein Absturz und kein Erfolg.
    test('fehlt die Funktion am Server, ist das eine Absage', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (http.Request request) => reply(request, <String, dynamic>{
          'code': 'PGRST202',
          'details': null,
          'hint': null,
          'message':
              'Could not find the function public.delete_my_account without '
              'parameters in the schema cache',
        }, 404),
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthRequestRejected>('PGRST202'),
      );
    });

    test('eine Antwort ohne Bestätigung gilt nicht als Erfolg', () async {
      for (final Object? body in <Object?>[
        null,
        <String, dynamic>{},
        <String, dynamic>{
          'data': <String, dynamic>{'deleted': false},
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

    test('wartet länger als die Datenbank, aber nicht ewig', () async {
      final SupabaseAuthRemoteDataSource target = await signedIn(
        (_) => Completer<http.Response>().future,
        timeout: Duration.zero,
      );

      await expectLater(
        target.deleteAccount(),
        failsWith<AuthBackendUnavailable>('timeout'),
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

  // P91: bis 21.12.2026 hielt dieser Test Name, Antwort und Rollencode gegen
  // 20261216120000_delete_account.sql. Die Datei ist seitdem leer, weil der
  // alte Löschweg nicht live gehen darf (Dairen, D10). Solange keine Migration
  // die Funktion anlegt, darf der Schalter den Weg nicht einschalten.
  test('ohne Funktion am Server bleibt der Weg in der App aus', () {
    final bool serverHasFunction = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .any(
          (File file) => file.readAsStringSync().contains(
            'function public.'
            '${SupabaseAuthRemoteDataSource.deleteAccountFunction}(',
          ),
        );

    expect(serverHasFunction, isFalse);
    expect(inAppAccountDeletionLive, isFalse);
  });
}
