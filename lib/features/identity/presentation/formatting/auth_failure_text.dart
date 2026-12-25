/// Von einem Fehlschlag zum i18n-Schlüssel.
///
/// Die dritte und letzte Station der Fehlerübersetzung. Die anderen zwei:
///
/// 1. `data/datasources/remote/supabase_auth_remote_data_source.dart` bildet die
///    Vendor-Ausnahme auf eine [AuthFailure] ab;
/// 2. `domain/failures/auth_failure.dart` trägt das Ergebnis, ohne Text und ohne
///    Vendor-Objekt;
/// 3. hier wird daraus ein Schlüssel.
///
/// Jede Station hat genau eine Aufgabe. `data-flow.md` §5: "domain failures
/// contain no localized text."
///
/// Nach `authErrorText` der PWA (`screen-auth.jsx:161-180`): jeder
/// Fall hat einen eigenen Satz, kein Netz und Zeitlimit sagen das auch, und
/// Anmeldung, Registrierung und neues Passwort teilen den Sammeltext
/// `auth.error.generic`. Die ganze Kette prüft
/// `test/features/identity/auth_error_table_test.dart` Zeile für Zeile gegen
/// die PWA.
library;

import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/password_length.dart';
import 'package:fact_app/features/identity/presentation/notifiers/login_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/new_password_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';

/// Schlüssel für falsche Zugangsdaten, PWA `screen-auth.jsx:174`.
const String authInvalidLoginKey = 'onboarding.errInvalidLogin';

/// Schlüssel für eine unbestätigte E-Mail-Adresse, PWA `screen-auth.jsx:175`.
const String authEmailNotConfirmedKey = 'login.errEmailNotConfirmed';

/// Schlüssel für alles übrige, PWA `screen-auth.jsx:179`.
const String authGenericKey = 'auth.error.generic';

/// Schlüssel für kein Netz und Zeitlimit, PWA `screen-auth.jsx:166-169`.
const String authNetworkKey = 'auth.error.network';

/// Schlüssel für zu viele Versuche, PWA `screen-auth.jsx:171-172`.
const String authRateLimitKey = 'auth.error.rateLimit';

/// Schlüssel für eine ungültige Adresse, PWA `screen-auth.jsx:178`.
const String authInvalidEmailKey = 'auth.error.invalidEmail';

/// Schlüssel für eine unvollständige Eingabe, PWA `screen-auth.jsx:576` und
/// `:722`. Anmeldung und Registrierung benutzen denselben.
const String authRequiredKey = 'onboarding.errRequired';

/// Schlüssel für die fehlende Zustimmung, PWA `screen-auth.jsx:729`.
const String authTermsNotAcceptedKey = 'signup.errAcceptTerms';

/// Schlüssel für das nicht bestätigte Mindestalter (P90). Die PWA kennt die
/// Prüfung nicht (E-242); der Text steht in `app_strings_supplement.dart` und
/// ist vorläufig (J82).
const String authAgeNotConfirmedKey = 'signup.errConfirmAge';

/// Schlüssel für einen fehlenden Benutzernamen.
///
/// Die PWA sagt hier `username.required`, also nur „Pflichtfeld“, auch wenn
/// der Name dasteht und vergeben oder ungültig ist (`screen-auth.jsx:723-727`).
/// Seit P121 sagt jeder Fall, was fehlt.
const String authUsernameMissingKey = 'signup.errUsernameMissing';

/// Schlüssel, solange die Prüfung des Namens noch läuft (P121).
const String authUsernameCheckingKey = 'signup.errUsernameChecking';

/// Schlüssel für einen Namen, der vergeben, ungültig oder gesperrt ist
/// (P121). Der genaue Grund steht am Feld.
const String authUsernameUnusableKey = 'signup.errUsername';

/// Schlüssel für eine schon registrierte Adresse, PWA `screen-auth.jsx:176`.
const String authAlreadyRegisteredKey = 'onboarding.errAlreadyRegistered';

/// Schlüssel für ein abgelehntes Passwort, PWA `screen-auth.jsx:177`.
const String authPasswordRejectedKey = 'auth.error.weakPassword';

/// Schlüssel für ein zu kurzes neues Passwort, PWA `screen-auth.jsx:923`.
/// Trägt den Platzhalter `{n}`.
const String newPasswordTooShortKey = 'auth.newPw.tooShort';

/// Schlüssel für ein Passwort, das der Server als zu lang ablehnt (P121).
const String passwordTooLongKey = 'auth.pw.tooLong';

/// Schlüssel für zwei verschiedene neue Passwörter, PWA
/// `screen-auth.jsx:924`.
const String newPasswordMismatchKey = 'auth.newPw.mismatch';

/// Schlüssel für „Vergessen?“ ohne Adresse, PWA `screen-auth.jsx:556`.
const String passwordResetEmailMissingKey = 'login.errResetNoEmail';

/// Schlüssel für einen abgelaufenen oder schon benutzten Link aus der
/// Rücksetz-Mail (P74). Die PWA kennt den Fall nicht: ihr Link landet im
/// Browser, und ein Fehlschlag dort bleibt stumm. Wortlaut vorläufig.
const String resetLinkInvalidKey = 'auth.resetLink.invalid';

/// Schlüssel für einen Link aus der Rücksetz-Mail auf dem falschen Gerät
/// (P74, PKCE). Wortlaut vorläufig.
const String resetLinkOtherDeviceKey = 'auth.resetLink.otherDevice';

/// Schlüssel für ein geschlossenes Konto, das gerade gelöscht wird (P79). Die
/// PWA kennt den Fall nicht.
const String authAccountClosedKey = 'login.errAccountClosed';

/// Der i18n-Schlüssel, der [error] dem Nutzer erklärt.
///
/// Nimmt bewusst `Object` und nicht [AuthFailure]: im Fehlerkanal der
/// Notifier liegen auch die Eingabeprüfungen, und ein unerwarteter Fehler soll
/// nicht in einer Typprüfung stecken bleiben, sondern eine Meldung bekommen.
///
/// Die rohe Meldung des Backends erscheint nie, auch nicht im Restfall
/// (`cross-cutting-concerns.md`: "Sensitive backend details are never shown
/// to users"). Seit Oktober sieht die PWA das genauso (`screen-auth.jsx:159`).
String authFailureTextKey(Object error) {
  return switch (error) {
    // Eingabeprüfungen der Bildschirme. Sie reisen im Fehlerkanal mit, siehe
    // die Begründung in `LoginNotifier` und `SignupNotifier`.
    LoginInputIncomplete() || SignupInputIncomplete() => authRequiredKey,
    SignupTermsNotAccepted() => authTermsNotAcceptedKey,
    SignupAgeNotConfirmed() => authAgeNotConfirmedKey,
    SignupUsernameUnusable(:final UsernameStatus status) => switch (status) {
      UsernameStatus.idle => authUsernameMissingKey,
      UsernameStatus.checking => authUsernameCheckingKey,
      _ => authUsernameUnusableKey,
    },
    NewPasswordTooShort() => newPasswordTooShortKey,
    NewPasswordMismatch() => newPasswordMismatchKey,
    PasswordTooLong() => passwordTooLongKey,
    PasswordResetEmailMissing() => passwordResetEmailMissingKey,
    // Antworten des Backends.
    AuthResetLinkInvalid() => resetLinkInvalidKey,
    AuthResetLinkOtherDevice() => resetLinkOtherDeviceKey,
    AuthInvalidCredentials() => authInvalidLoginKey,
    AuthEmailNotConfirmed() => authEmailNotConfirmedKey,
    AuthAccountClosed() => authAccountClosedKey,
    AuthEmailAlreadyRegistered() => authAlreadyRegisteredKey,
    AuthPasswordRejected() => authPasswordRejectedKey,
    AuthRateLimited() => authRateLimitKey,
    AuthInvalidEmail() => authInvalidEmailKey,
    AuthBackendUnavailable() => authNetworkKey,
    // `AuthRequestRejected` und alles Unerwartete.
    _ => authGenericKey,
  };
}

/// Wie [authFailureTextKey], für „Mail noch einmal senden“ (P117).
///
/// Die Sätze der Anmeldung passen hier nicht: „Zu viele Versuche“ sagt nicht,
/// dass es um die Mail geht, und bremsen kann auch die Obergrenze des ganzen
/// Projekts.
String confirmationMailFailureTextKey(Object error) => switch (error) {
  AuthRateLimited() => 'login.confirmResendRateLimit',
  AuthBackendUnavailable() => 'login.confirmResendNetwork',
  _ => authFailureTextKey(error),
};

/// Die Platzhalter, die der Text zu [error] braucht.
///
/// Nur das zu kurze Passwort hat einen (`{n}`). `AppStrings.text` wirft, wenn
/// ein Platzhalter fehlt; deshalb steht die Zuordnung hier neben der des
/// Schlüssels und nicht in jeder Seite.
Map<String, String> authFailureTextParams(Object error) => switch (error) {
  NewPasswordTooShort(:final int minLength) => <String, String>{
    'n': '$minLength',
  },
  _ => const <String, String>{},
};
