import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/login_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/new_password_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die dritte Station der Fehlerübersetzung: Fehlschlag zu i18n-Schlüssel.
///
/// Nach `authErrorText` der PWA (`screen-auth.jsx:161-180`): jeder
/// Fall hat einen eigenen, verständlichen Satz, und Anmeldung und
/// Registrierung teilen den Sammeltext `auth.error.generic`.
void main() {
  group('Zuordnung', () {
    test('unvollständige Eingabe', () {
      expect(
        authFailureTextKey(const LoginInputIncomplete()),
        'onboarding.errRequired',
      );
      expect(
        authFailureTextKey(const SignupInputIncomplete()),
        'onboarding.errRequired',
      );
    });

    test('falsche Zugangsdaten', () {
      expect(
        authFailureTextKey(const AuthInvalidCredentials()),
        'onboarding.errInvalidLogin',
      );
    });

    test('unbestätigte E-Mail-Adresse', () {
      expect(
        authFailureTextKey(const AuthEmailNotConfirmed()),
        'login.errEmailNotConfirmed',
      );
    });

    test('kein Netz und Zeitlimit sagen, dass der Server fehlt', () {
      expect(
        authFailureTextKey(const AuthBackendUnavailable()),
        'auth.error.network',
      );
      expect(
        authFailureTextKey(const AuthBackendUnavailable(code: 'timeout')),
        'auth.error.network',
      );
    });

    test('zu viele Versuche', () {
      expect(
        authFailureTextKey(const AuthRateLimited()),
        'auth.error.rateLimit',
      );
    });

    test('ungültige Adresse', () {
      expect(
        authFailureTextKey(const AuthInvalidEmail()),
        'auth.error.invalidEmail',
      );
    });

    test('bekannte Adresse und abgelehntes Passwort', () {
      expect(
        authFailureTextKey(const AuthEmailAlreadyRegistered()),
        'onboarding.errAlreadyRegistered',
      );
      expect(
        authFailureTextKey(const AuthPasswordRejected()),
        'auth.error.weakPassword',
      );
    });

    test('abgelehnt ohne eigenen Satz bekommt den Sammeltext', () {
      expect(
        authFailureTextKey(const AuthRequestRejected()),
        'auth.error.generic',
      );
    });

    test('die Eingabeprüfungen der Registrierung', () {
      expect(
        authFailureTextKey(const SignupTermsNotAccepted()),
        'signup.errAcceptTerms',
      );
      // P90: eigener Satz, nicht der Text der Datenschutz-Zustimmung.
      expect(
        authFailureTextKey(const SignupAgeNotConfirmed()),
        'signup.errConfirmAge',
      );
      expect(
        authFailureTextKey(const SignupUsernameUnusable(UsernameStatus.idle)),
        'signup.errUsernameMissing',
      );
      expect(
        authFailureTextKey(
          const SignupUsernameUnusable(UsernameStatus.checking),
        ),
        'signup.errUsernameChecking',
      );
      for (final UsernameStatus status in <UsernameStatus>[
        UsernameStatus.invalid,
        UsernameStatus.taken,
        UsernameStatus.notAllowed,
      ]) {
        expect(
          authFailureTextKey(SignupUsernameUnusable(status)),
          'signup.errUsername',
        );
      }
    });

    test('die Eingabeprüfungen des neuen Passworts', () {
      expect(
        authFailureTextKey(const NewPasswordTooShort()),
        'auth.newPw.tooShort',
      );
      expect(
        authFailureTextKey(const NewPasswordMismatch()),
        'auth.newPw.mismatch',
      );
    });

    test('ein unerwarteter Fehler bekommt auch einen Text', () {
      expect(
        authFailureTextKey(const FormatException('kaputt')),
        'auth.error.generic',
      );
    });
  });

  group('Die Schlüssel existieren in beiden Sprachen', () {
    // Ohne das wäre eine Zuordnung auf einen Tippfehler grün: `AppStrings.text`
    // gibt bei einem unbekannten Schlüssel den Schlüssel zurück.
    for (final language in AppLanguage.values) {
      test(language.code, () {
        final strings = AppStrings.of(language);
        for (final key in <String>[
          authRequiredKey,
          authInvalidLoginKey,
          authEmailNotConfirmedKey,
          authGenericKey,
          authNetworkKey,
          authRateLimitKey,
          authInvalidEmailKey,
          authTermsNotAcceptedKey,
          authUsernameMissingKey,
          authUsernameCheckingKey,
          authUsernameUnusableKey,
          authAlreadyRegisteredKey,
          authPasswordRejectedKey,
          newPasswordTooShortKey,
          newPasswordMismatchKey,
        ]) {
          expect(strings.hasText(key), isTrue, reason: key);
        }
      });
    }
  });

  group('Nichts vom Backend erreicht die Oberfläche', () {
    test('die Textwahl hängt nur am Typ, nicht an einer Meldung', () {
      const withInternals = AuthRequestRejected(
        code: 'relation_does_not_exist',
      );

      expect(authFailureTextKey(withInternals), 'auth.error.generic');
      expect(
        AppStrings.of(AppLanguage.de).text(authFailureTextKey(withInternals)),
        'Das hat nicht geklappt. Bitte versuch es noch einmal.',
      );
    });
  });
}
