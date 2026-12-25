import 'dart:async';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Die ganze Kette von der Vendor-Ausnahme bis zum Satz, Zeile für Zeile
/// gegen die Tabelle in `authErrorText` der PWA (`screen-auth.jsx:161-180`).
///
/// Beide Stationen sind reine Funktionen
/// (`SupabaseAuthRemoteDataSource.translateError` und
/// [authFailureTextKey]), deshalb läuft die Tabelle ohne Netz und ohne
/// Widget. Spezifikation: `docs/rebuild/p40-anmeldung-profil.md`.
void main() {
  String keyFor(Object error) => authFailureTextKey(
    SupabaseAuthRemoteDataSource.translateError(error, StackTrace.empty),
  );

  final Map<String, (Object, String)> table = <String, (Object, String)>{
    // sa:166-168, kein Netz und Zeitlimit.
    'Zeitlimit': (TimeoutException('auth'), 'auth.error.network'),
    'Retryable fetch': (
      AuthRetryableFetchException(message: 'Failed to fetch'),
      'auth.error.network',
    ),
    'unbekannter Fehler ohne Antwort': (
      const SocketExceptionStandIn(),
      'auth.error.network',
    ),
    'Meldung "Failed to fetch" ohne Code': (
      const AuthException('TypeError: Failed to fetch'),
      'auth.error.network',
    ),
    // sa:171, Ratenbegrenzung.
    'Status 429 ohne Code': (
      const AuthApiException('Request rate limit reached', statusCode: '429'),
      'auth.error.rateLimit',
    ),
    'Status 429 mit fremder Meldung': (
      const AuthApiException('slow down', statusCode: '429'),
      'auth.error.rateLimit',
    ),
    'over_email_send_rate_limit': (
      const AuthApiException(
        'email rate limit exceeded',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      ),
      'auth.error.rateLimit',
    ),
    'over_request_rate_limit mit anderem Status': (
      const AuthApiException(
        'x',
        statusCode: '400',
        code: 'over_request_rate_limit',
      ),
      'auth.error.rateLimit',
    ),
    'Meldung "too many"': (
      const AuthException('Too many requests'),
      'auth.error.rateLimit',
    ),
    // sa:174-176.
    'invalid_credentials': (
      const AuthApiException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      ),
      'onboarding.errInvalidLogin',
    ),
    'Meldung "invalid login" klein': (
      const AuthException('invalid login credentials'),
      'onboarding.errInvalidLogin',
    ),
    // P79: das Konto wird gerade gelöscht. Die PWA kennt den Fall nicht.
    'user_banned': (
      const AuthApiException(
        'User is banned',
        statusCode: '400',
        code: 'user_banned',
      ),
      'login.errAccountClosed',
    ),
    'email_not_confirmed': (
      const AuthApiException(
        'x',
        statusCode: '400',
        code: 'email_not_confirmed',
      ),
      'login.errEmailNotConfirmed',
    ),
    'user_already_exists': (
      const AuthApiException(
        'x',
        statusCode: '422',
        code: 'user_already_exists',
      ),
      'onboarding.errAlreadyRegistered',
    ),
    // sa:177, Passwort.
    'weak_password': (
      const AuthApiException('x', statusCode: '422', code: 'weak_password'),
      'auth.error.weakPassword',
    ),
    'same_password': (
      const AuthApiException('x', statusCode: '422', code: 'same_password'),
      'auth.error.weakPassword',
    ),
    'Meldung "Password is too short"': (
      const AuthException('Password is too short'),
      'auth.error.weakPassword',
    ),
    // sa:178, Adresse.
    'email_address_invalid': (
      const AuthApiException(
        'x',
        statusCode: '400',
        code: 'email_address_invalid',
      ),
      'auth.error.invalidEmail',
    ),
    'Meldung "Unable to validate email" ohne Code': (
      const AuthException('Unable to validate email address: invalid format'),
      'auth.error.invalidEmail',
    ),
    'validation_failed mit ungültiger Adresse': (
      const AuthApiException(
        'Unable to validate email address: invalid format',
        statusCode: '400',
        code: 'validation_failed',
      ),
      'auth.error.invalidEmail',
    ),
    'validation_failed aus anderem Grund': (
      const AuthApiException(
        'Signup requires a valid password',
        statusCode: '400',
        code: 'validation_failed',
      ),
      'auth.error.generic',
    ),
    // sa:179, Rest.
    'unbekannter Code': (
      const AuthApiException('x', statusCode: '400', code: 'captcha_failed'),
      'auth.error.generic',
    ),
    'unbekannte Meldung': (
      const AuthException('Something odd'),
      'auth.error.generic',
    ),
  };

  for (final MapEntry<String, (Object, String)> row in table.entries) {
    test(row.key, () {
      expect(keyFor(row.value.$1), row.value.$2);
    });
  }
}

/// Ein Fehler, der keine `AuthException` ist, wie ein `SocketException`
/// ohne Netz. `dart:io` bleibt dem Test fern, damit er überall läuft.
class SocketExceptionStandIn implements Exception {
  /// Erzeugt den Stellvertreter.
  const SocketExceptionStandIn();
}
