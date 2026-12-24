import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/identity/data/datasources/remote/auth_remote_data_source.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/supabase/edge_function_call.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Die Anmeldung über Supabase Auth, `02_Frontend/app/api.jsx:56-59`.
///
/// ADR-001: Supabase-spezifischer Code ist in der Datenschicht erlaubt und nur
/// dort. Diese Datei ist die einzige im Feature `identity`, die den
/// Vendor-Client überhaupt sieht, und die einzige Stelle im Projekt, an der eine
/// `AuthException` auf eine [AuthFailure] abgebildet wird
/// (`cross-cutting-concerns.md`: "Infrastructure exceptions are translated at
/// the data/service boundary").
///
/// ## Warum hier der ganze [SupabaseClient] steht
///
/// Die Anmeldung allein bräuchte nur den [GoTrueClient]. Die Registrierung
/// braucht mehr: die Username-Prüfung ist eine RPC (`check_username`), und
/// auch das Setzen des Usernames geht über PostgREST, nicht über GoTrue. Die
/// Alternative wären zwei Konstruktorparameter für denselben Client.
///
/// ## Es gibt hier absichtlich keinen Provider
///
/// Anders als bei `factRemoteDataSourceProvider`. Ein Provider neben der
/// Implementierung ist genau das, was `presentation` nicht lesen darf, und ein
/// Provider, den niemand lesen darf, wird beim nächsten Verdrahten falsch
/// benutzt. Die Verdrahtung steht in `lib/app/bootstrap.dart`, also in der
/// App-Komposition, die laut `dependency-rules.md` als einzige Schicht "all
/// public feature entry points" kennen darf.
class SupabaseAuthRemoteDataSource implements AuthRemoteDataSource {
  /// [_client] kommt aus `supabaseClientProvider`.
  ///
  /// Die Zeitlimits sind nur für Tests verstellbar; die App nimmt
  /// [authTimeout] und [shortAuthTimeout].
  ///
  /// `passwordResetLinks` sind die Rücksprünge aus der Passwort-Mail, in der
  /// App aus `PasswordResetLinkInbox.links` (P74). Ohne sie kommt nie einer.
  SupabaseAuthRemoteDataSource(
    this._client, {
    this._timeout = authTimeout,
    this._shortTimeout = shortAuthTimeout,
    this._passwordResetLinks = const Stream<Uri>.empty(),
  });

  /// Fehlercode für falsche Zugangsdaten.
  ///
  /// ## Warum ein Vergleich gegen eine Zeichenkette und nicht gegen `ErrorCode`
  ///
  /// Nachgesehen in `gotrue 2.27.2` (transitiv über `supabase_flutter 2.17.2`):
  /// `AuthException.code` ist ein `String?` und trägt den Rohwert aus der
  /// Antwort (`fetch.dart:74-82`, Feld `code` ab API-Version 2024-01-01, davor
  /// `error_code`). Die Aufzählung `ErrorCode` in `types/error_code.dart` ist
  /// nur eine **Momentaufnahme** der Serverliste: sie enthält
  /// `email_not_confirmed`, aber **nicht** `invalid_credentials`. Ein Vergleich
  /// über die Aufzählung würde also genau den häufigsten Fall nicht erkennen.
  static const String invalidCredentialsCode = 'invalid_credentials';

  /// Fehlercode für eine unbestätigte E-Mail-Adresse,
  /// `ErrorCode.emailNotConfirmed` in `gotrue 2.27.2`.
  static const String emailNotConfirmedCode = 'email_not_confirmed';

  /// GoTrues Kürzel für einen gesperrten Login. Gesperrt wird nur ein Konto,
  /// das geschlossen ist und gerade gelöscht wird (P79).
  static const String accountClosedCode = 'user_banned';

  /// Rückfallebene für falsche Zugangsdaten, wenn das Backend keinen Code
  /// liefert.
  ///
  /// Derselbe Teilstring wie in der PWA (`screen-auth.jsx:476`). Die
  /// vollständige Meldung des Servers lautet "Invalid login credentials".
  /// **Dieser Vergleich steht hier und an keiner zweiten Stelle im Projekt.**
  static const String invalidCredentialsMessage = 'Invalid login';

  /// Rückfallebene für eine unbestätigte E-Mail-Adresse, PWA
  /// `screen-auth.jsx:477`.
  static const String emailNotConfirmedMessage = 'Email not confirmed';

  /// Fehlercodes von GoTrue für "diese Adresse hat schon ein Konto".
  ///
  /// Zwei, weil GoTrue zwei kennt: `user_already_exists` bei
  /// `signUp` und `email_exists` beim Ändern einer Adresse
  /// (`gotrue 2.27.2`, `types/error_code.dart:9` und `:53`). Beide hier, damit
  /// eine Änderung der Serverantwort nicht auf den Sammelfall fällt.
  static const Set<String> alreadyRegisteredCodes = <String>{
    'user_already_exists',
    'email_exists',
  };

  /// Fehlercode für ein abgelehntes Passwort, `ErrorCode.weakPassword`.
  ///
  /// Denselben Code trägt `AuthWeakPasswordException`
  /// (`types/auth_exception.dart:93-100`), der Vergleich fängt also beide
  /// Formen.
  static const String weakPasswordCode = 'weak_password';

  /// Rückfallebene für ein vorhandenes Konto, wenn kein Code kommt.
  ///
  /// Derselbe Teilstring wie in der PWA (`screen-auth.jsx:640`). Die
  /// vollständige Meldung des Servers lautet "User already registered".
  static const String alreadyRegisteredMessage = 'already registered';

  /// Rückfallebene für ein abgelehntes Passwort, PWA `screen-auth.jsx:641`.
  ///
  /// Die vollständige Meldung lautet "Password should be at least 6
  /// characters".
  static const String weakPasswordMessage = 'Password should';

  /// Meldungsteile für ein abgelehntes Passwort ohne Code, PWA
  /// `screen-auth.jsx:177`, klein geschrieben.
  static const List<String> weakPasswordMessages = <String>[
    'password should',
    'password is too',
  ];

  /// Codes für ein abgelehntes Passwort: zu schwach, oder beim Neusetzen
  /// dasselbe wie vorher (`same_password`, PWA `screen-auth.jsx:177`).
  static const Set<String> passwordRejectedCodes = <String>{
    weakPasswordCode,
    'same_password',
  };

  /// Code für eine ungültige Adresse, `ErrorCode.emailAddressInvalid`.
  static const String invalidEmailCode = 'email_address_invalid';

  /// Sammelcode von GoTrue für Eingabefehler. Nur zusammen mit
  /// [invalidEmailMessages] eine ungültige Adresse.
  static const String validationFailedCode = 'validation_failed';

  /// Meldungsteile für eine ungültige Adresse, PWA `screen-auth.jsx:178`.
  static const List<String> invalidEmailMessages = <String>[
    'invalid email',
    'unable to validate email',
    'invalid format',
  ];

  /// HTTP-Status der Ratenbegrenzung.
  static const String rateLimitStatus = '429';

  /// Codes der Ratenbegrenzung, PWA `screen-auth.jsx:171`, dazu die
  /// SMS-Variante aus `ErrorCode`.
  static const Set<String> rateLimitCodes = <String>{
    'over_email_send_rate_limit',
    'over_request_rate_limit',
    'over_sms_send_rate_limit',
  };

  /// Meldungsteile der Ratenbegrenzung ohne Code, PWA `screen-auth.jsx:171`.
  static const List<String> rateLimitMessages = <String>[
    'rate limit',
    'too many',
  ];

  /// Meldungsteile für „keine Verbindung“ ohne Code, PWA
  /// `screen-auth.jsx:167-168`.
  static const List<String> networkMessages = <String>[
    'failed to fetch',
    'fetch failed',
    'network',
    'load failed',
  ];

  /// Code einer [AuthBackendUnavailable] nach Ablauf des Zeitlimits.
  static const String timeoutCode = 'timeout';

  /// Zeitlimit für Anmelden, Registrieren und neues Passwort, 15000 ms wie
  /// `authWithTimeout` der PWA (`screen-auth.jsx:186`). Ohne Limit hängt der
  /// Knopf in einem Funkloch für immer auf „Lädt …“.
  static const Duration authTimeout = Duration(seconds: 15);

  /// Zeitlimit für Namensprüfung und Namen setzen, 8000 ms wie
  /// `screen-auth.jsx:701` und `:743`.
  static const Duration shortAuthTimeout = Duration(seconds: 8);

  /// Die View, aus der [setUsername] die Profilversion liest.
  ///
  /// In Dairens Schema ist `public.profiles` eine View über `app.profiles`
  /// mit reinem Leserecht (Migration `20261021225153_foundation.sql:175`).
  /// Deshalb kein `update` darauf: das scheitert mit `42501`, und die
  /// Registrierung bräche am Ende ab.
  static const String profilesView = 'profiles';

  /// Namensspalte in [profilesView].
  static const String usernameColumn = 'username';

  /// Versionsspalte in [profilesView], Grundlage der optimistischen Sperre.
  static const String versionColumn = 'version';

  /// Primärschlüssel von [profilesView], gleich `auth.users.id`.
  static const String profileIdColumn = 'id';

  /// Die RPC, die den Namen setzt, `public.set_username`.
  ///
  /// Sie normalisiert auf Kleinbuchstaben, verlangt `^[a-z0-9_]{3,24}$`,
  /// setzt den Namen genau einmal (`55000` beim zweiten Mal) und meldet einen
  /// vergebenen Namen mit `23505`, eine veraltete Version mit `40001`.
  static const String setUsernameFunction = 'set_username';

  /// Name der RPC hinter [checkUsernameTaken],
  /// `03_Backend/supabase-schema.sql:521`.
  static const String checkUsernameFunction = 'check_username';

  /// Parametername der RPC. PostgREST bildet Argumente über den Namen ab, ein
  /// Tippfehler hier ist keine Ausnahme, sondern ein `null`-Argument.
  static const String checkUsernameParameter = 'p_username';

  final SupabaseClient _client;
  final Duration _timeout;
  final Duration _shortTimeout;
  final Stream<Uri> _passwordResetLinks;

  GoTrueClient get _auth => _client.auth;

  /// Bildet die Sitzung des Vendors auf den Domänentyp ab.
  ///
  /// Die ganze Abbildung: Nutzerkennung mitnehmen, alles andere liegen lassen.
  /// Access-Token, Refresh-Token und Ablaufzeitpunkt bleiben beim Client, siehe
  /// die Begründung in [AuthSession].
  @visibleForTesting
  static AuthSession toAuthSession(Session? session) => session == null
      ? const AuthSession.signedOut()
      : AuthSession.signedIn(userId: session.user.id);

  /// Bildet einen Fehlschlag des Vendors auf eine [AuthFailure] ab.
  ///
  /// Die Abbildung deckt die ganze Tabelle von `authErrorText` der PWA
  /// (`screen-auth.jsx:161-180`). Die Reihenfolge ist die eigentliche Regel:
  ///
  /// 1. Zeitlimit ([TimeoutException], gesetzt von [authTimeout] und
  ///    [shortAuthTimeout]): [AuthBackendUnavailable] mit Code `timeout`.
  /// 2. `AuthRetryableFetchException` und `AuthUnknownException`: es kam keine
  ///    verwertbare Antwort. [AuthBackendUnavailable].
  /// 3. Status 429 oder ein Code aus [rateLimitCodes]: [AuthRateLimited],
  ///    egal was sonst in der Antwort steht.
  /// 4. Der maschinenlesbare `code` aus der Antwort. Ist er da, entscheidet nur
  ///    er. Einzige Ausnahme ist `validation_failed`: GoTrue meldet damit
  ///    mehrere Fehler, und nur die Meldung sagt, ob die Adresse gemeint ist.
  /// 5. Ein unbekannter Code heißt "das Backend hat geantwortet und
  ///    abgelehnt", also [AuthRequestRejected], und **nicht** eine Suche in der
  ///    Meldung. Sonst bekäme ein Server, der Code und Meldung uneinheitlich
  ///    setzt, zwei verschiedene Antworten auf denselben Fehler.
  /// 6. Erst ohne Code wird die Meldung durchsucht, ohne Rücksicht auf
  ///    Groß- und Kleinschreibung wie in der PWA. Das ist die Rückfallebene
  ///    für älteren oder selbst betriebenen GoTrue, der `error_code` nicht
  ///    füllt.
  /// 7. Alles übrige: [AuthBackendUnavailable] mit dem Typnamen als Code.
  ///
  /// Was **nicht** mitgeht: die Meldung des Backends. Sie kann Interna
  /// enthalten, und `cross-cutting-concerns.md` verlangt, dass Backend-Details
  /// den Nutzer nicht erreichen. Der Code genügt zur Diagnose.
  @visibleForTesting
  static AuthFailure translateError(Object error, StackTrace stackTrace) {
    if (error is TimeoutException) {
      return AuthBackendUnavailable(code: timeoutCode, stackTrace: stackTrace);
    }
    if (error is AuthRetryableFetchException || error is AuthUnknownException) {
      final failed = error as AuthException;
      return AuthBackendUnavailable(
        code: failed.statusCode ?? failed.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
    if (error is! AuthException) {
      return AuthBackendUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
    final String? code = error.code;
    if (error.statusCode == rateLimitStatus || rateLimitCodes.contains(code)) {
      return AuthRateLimited(
        code: code ?? error.statusCode,
        stackTrace: stackTrace,
      );
    }
    final String message = error.message.toLowerCase();
    if (code != null) {
      if (code == invalidCredentialsCode) {
        return AuthInvalidCredentials(code: code, stackTrace: stackTrace);
      }
      if (code == accountClosedCode) {
        return AuthAccountClosed(code: code, stackTrace: stackTrace);
      }
      if (code == emailNotConfirmedCode) {
        return AuthEmailNotConfirmed(code: code, stackTrace: stackTrace);
      }
      if (alreadyRegisteredCodes.contains(code)) {
        return AuthEmailAlreadyRegistered(code: code, stackTrace: stackTrace);
      }
      if (passwordRejectedCodes.contains(code)) {
        return AuthPasswordRejected(code: code, stackTrace: stackTrace);
      }
      if (code == invalidEmailCode ||
          (code == validationFailedCode &&
              _mentions(message, invalidEmailMessages))) {
        return AuthInvalidEmail(code: code, stackTrace: stackTrace);
      }
      return AuthRequestRejected(code: code, stackTrace: stackTrace);
    }
    final String? status = error.statusCode;
    if (_mentions(message, networkMessages)) {
      return AuthBackendUnavailable(code: status, stackTrace: stackTrace);
    }
    if (_mentions(message, rateLimitMessages)) {
      return AuthRateLimited(code: status, stackTrace: stackTrace);
    }
    if (message.contains(invalidCredentialsMessage.toLowerCase())) {
      return AuthInvalidCredentials(code: status, stackTrace: stackTrace);
    }
    if (message.contains(emailNotConfirmedMessage.toLowerCase())) {
      return AuthEmailNotConfirmed(code: status, stackTrace: stackTrace);
    }
    if (message.contains(alreadyRegisteredMessage.toLowerCase())) {
      return AuthEmailAlreadyRegistered(code: status, stackTrace: stackTrace);
    }
    if (_mentions(message, weakPasswordMessages)) {
      return AuthPasswordRejected(code: status, stackTrace: stackTrace);
    }
    if (_mentions(message, invalidEmailMessages)) {
      return AuthInvalidEmail(code: status, stackTrace: stackTrace);
    }
    return AuthRequestRejected(code: status, stackTrace: stackTrace);
  }

  /// Ob [message] (schon klein geschrieben) eine der [needles] enthält.
  static bool _mentions(String message, List<String> needles) =>
      needles.any(message.contains);

  @override
  AuthSession currentSession() => toAuthSession(_auth.currentSession);

  /// `onAuthStateChange` feuert auch bei `initialSession`, `tokenRefreshed` und
  /// `userUpdated`, also mehrfach mit derselben Kennung. Hier wird bewusst
  /// **nicht** entdoppelt: das erledigt `AuthSession ==` an der Stelle, die es
  /// braucht.
  ///
  /// Fehlerereignisse gehen unverändert durch. Der Strom des Vendors meldet
  /// eine fehlgeschlagene Token-Erneuerung als Fehler, und wer ihn abonniert,
  /// muss das behandeln, siehe `AuthSessionNotifier`.
  @override
  Stream<AuthSession> sessionChanges() =>
      _auth.onAuthStateChange.map((state) => toAuthSession(state.session));

  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final AuthResponse response;
    try {
      response = await _auth
          .signInWithPassword(email: email, password: password)
          .timeout(_timeout);
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
    final session = toAuthSession(response.session);
    if (!session.isSignedIn) {
      // Kommt vor, wenn das Projekt eine Bestätigung verlangt und GoTrue eine
      // Antwort ohne Sitzung liefert, statt zu werfen. Ohne Sitzung ist niemand
      // angemeldet, und das darf nicht als Erfolg durchgehen.
      throw const AuthBackendUnavailable(code: 'missing_session');
    }
    return session;
  }

  /// `sb.auth.signUp({ email, password, options: { data: … } })` aus
  /// `api.jsx:46-54`. Statt des Freitexts `hometown` der Quelle geht die
  /// Stadt-ID mit, und ohne Auswahl gar nichts (P12b).
  ///
  /// **Hier fehlt jede Prüfung wie oben.** Eine Antwort ohne Sitzung ist bei der
  /// Registrierung der Bestätigungsfall und geht als `signedOut` durch, siehe
  /// `AuthRepository.signUpWithPassword`.
  ///
  /// Mit einer Ausnahme: hat die Adresse schon ein bestätigtes Konto, antwortet
  /// GoTrue bei Bestätigungspflicht mit einem erfundenen Nutzer ohne
  /// `identities` statt mit einem Fehler, und es geht keine Mail raus. Ein neues
  /// Konto hat immer eine Identität (gemessen, E-321).
  ///
  /// [name] und [homeCity] gehen in `raw_user_meta_data` und sind vom Client
  /// frei beschreibbar, also **nicht vertrauenswürdig**.
  @override
  Future<AuthSession> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    CityId? homeCity,
  }) async {
    final AuthResponse response;
    try {
      response = await _auth
          .signUp(
            email: email,
            password: password,
            data: <String, dynamic>{
              pendingUsernameMetadataKey: name,
              pendingHomeCityMetadataKey: ?homeCity?.value,
            },
          )
          .timeout(_timeout);
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
    if (response.session == null &&
        (response.user?.identities?.isEmpty ?? false)) {
      throw const AuthEmailAlreadyRegistered(code: 'user_without_identities');
    }
    return toAuthSession(response.session);
  }

  /// Das Ereignis `passwordRecovery` des Vendors, P40.
  ///
  /// GoTrue meldet es, wenn der Code aus der Rücksetz-Mail eingetauscht ist
  /// (`gotrue_client.dart:458-459` in `gotrue 2.27.2`). Eingetauscht wird seit
  /// P74 in [passwordResetLinkFailures], nicht mehr im SDK.
  @override
  Stream<void> passwordRecoveries() => _auth.onAuthStateChange
      .where(
        (AuthState state) => state.event == AuthChangeEvent.passwordRecovery,
      )
      .map((AuthState _) {});

  /// `resetPasswordForEmail`, `screen-auth.jsx:553-571`, P74.
  ///
  /// Die PWA schickt ihre Web-Adresse als Rücksprung mit. Hier ist es
  /// [passwordResetRedirectUrl], und das ist Pflicht und nicht Geschmack:
  /// `supabase_flutter` fordert die Mail im PKCE-Ablauf an und legt den
  /// Code-Verifier auf **diesem** Gerät ab (`gotrue_client.dart:1113-1130`).
  /// Ein Link, der woanders landet, lässt sich nicht eintauschen.
  @override
  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _auth
          .resetPasswordForEmail(email, redirectTo: passwordResetRedirectUrl)
          .timeout(_timeout);
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
  }

  /// Ohne eigenen Rücksprung, genau wie [signUpWithPassword]: der Link
  /// bestätigt das Konto auf dem Server und öffnet danach die „Site URL“ des
  /// Projekts.
  @override
  Future<void> resendConfirmationMail({required String email}) async {
    try {
      await _auth.resend(type: OtpType.signup, email: email).timeout(_timeout);
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
  }

  /// Meldung von GoTrue, wenn der Code-Verifier fehlt
  /// (`gotrue_client.dart:431` in `gotrue 2.27.2`). Die Ausnahme trägt keinen
  /// Code, nur diesen Text.
  static const String missingCodeVerifierMessage =
      'Code verifier could not be found in local storage.';

  /// Parameter, die einen Link mit fertiger Sitzung statt Code ausmachen.
  static const List<String> implicitGrantParameters = <String>[
    'access_token',
    'refresh_token',
  ];

  /// Parameter, mit denen GoTrue einen Link als gescheitert zurückschickt.
  static const List<String> linkErrorParameters = <String>[
    'error',
    'error_code',
    'error_description',
  ];

  /// Löst jeden Rücksprung aus [_passwordResetLinks] ein und meldet die, die
  /// scheitern, P74.
  ///
  /// Ein Erfolg kommt nicht hier an, sondern als `PASSWORD_RECOVERY` auf
  /// [passwordRecoveries]: GoTrue meldet ihn beim Eintauschen selbst.
  ///
  /// Eingelöst wird nur, solange jemand zuhört. Bis dahin hält
  /// `PasswordResetLinkInbox` die Links fest.
  @override
  Stream<AuthFailure> passwordResetLinkFailures() =>
      _passwordResetLinks.asyncExpand((Uri link) async* {
        try {
          await redeemPasswordResetLink(link);
        } on AuthFailure catch (failure) {
          yield failure;
        }
      });

  /// Tauscht den Code aus [link] gegen eine Sitzung, P74.
  ///
  /// ## Nur Code, nie ein fertiges Token
  ///
  /// `getSessionFromUrl` nimmt auch im PKCE-Modus einen Link mit
  /// `access_token` an und meldet den Nutzer damit an, ohne zu prüfen, wer
  /// ihn angefordert hat (`gotrue_client.dart:1014-1060`). Das Schema
  /// `com.factguide.app` kann jede App und jede Webseite aufrufen; ein
  /// untergeschobenes Token meldete den Nutzer im Konto eines Fremden an. Ein
  /// solcher Link wird deshalb nicht eingelöst, sondern als ungültig gemeldet.
  /// Die Mail unseres Projekts trägt im PKCE-Ablauf immer einen Code.
  ///
  /// ## Fehlerbild
  ///
  /// - kein Netz, Zeitlimit: [AuthBackendUnavailable], wie überall;
  /// - zu viele Versuche: [AuthRateLimited];
  /// - Verifier fehlt, also anderes Gerät: [AuthResetLinkOtherDevice];
  /// - alles andere (abgelaufen, benutzt, Fehler im Link): [AuthResetLinkInvalid].
  @visibleForTesting
  Future<void> redeemPasswordResetLink(Uri link) async {
    final Map<String, String> parameters = <String, String>{
      ...Uri.splitQueryString(link.fragment),
      ...link.queryParameters,
    };
    if (implicitGrantParameters.any(parameters.containsKey)) {
      throw const AuthResetLinkInvalid(code: 'implicit_grant_refused');
    }
    // GoTrue schickt einen abgelaufenen oder benutzten Link mit Fehler statt
    // Code zurück, etwa `error_code=otp_expired`. Das ist immer der Link und
    // nie das Netz, auch wenn der Beschreibungstext anderes nahelegt.
    if (linkErrorParameters.any(parameters.containsKey)) {
      throw AuthResetLinkInvalid(
        code: parameters['error_code'] ?? parameters['error'],
      );
    }
    try {
      await _auth.getSessionFromUrl(link).timeout(_timeout);
    } catch (error, stackTrace) {
      if (error is AuthException &&
          error.message == missingCodeVerifierMessage) {
        throw AuthResetLinkOtherDevice(
          code: 'code_verifier_missing',
          stackTrace: stackTrace,
        );
      }
      final AuthFailure failure = translateError(error, stackTrace);
      if (failure is AuthBackendUnavailable || failure is AuthRateLimited) {
        throw failure;
      }
      throw AuthResetLinkInvalid(code: failure.code, stackTrace: stackTrace);
    }
  }

  /// `sb.auth.updateUser({ password })`, `screen-auth.jsx:927`, mit dem
  /// Zeitlimit der PWA.
  @override
  Future<void> updatePassword(String password) async {
    try {
      await _auth
          .updateUser(UserAttributes(password: password))
          .timeout(_timeout);
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
  }

  /// Meldet ab, `api.jsx:62-65`, und wirft nie.
  ///
  /// `GoTrueClient.signOut` entfernt die Sitzung **zuerst** am Gerät und
  /// meldet `signedOut`, erst danach widerruft es sie auf dem Server
  /// (`gotrue_client.dart:1085-1109` in `gotrue 2.27.2`). Scheitert der
  /// Widerruf (kein Netz, Zeitlimit), ist der Nutzer am Gerät trotzdem
  /// abgemeldet; die PWA verschluckt den Fehler deshalb ebenso
  /// (`app.jsx:1011`). Der Rest des Tokens läuft auf dem Server von selbst ab.
  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut().timeout(_timeout);
    } on Object {
      // Siehe oben: am Gerät ist schon abgemeldet.
    }
  }

  /// Die Edge Function hinter „Konto löschen“ (P79). Die App ruft nur sie, nie
  /// die Datenbank: die Schritte danach brauchen den geheimen Schlüssel.
  static const String deleteAccountFunction = 'delete-account';

  /// Das Kürzel der Function, solange das Konto eine aktive Rolle hat.
  static const String activeRoleCode = 'active_role';

  /// Das Kürzel, wenn dem Server der Schlüssel oder die Migration fehlt. Er
  /// prüft das, bevor er etwas tut.
  static const String notConfiguredCode = 'not_configured';

  @override
  String? signedInEmail() => _auth.currentUser?.email;

  @override
  Future<bool> canDeleteAccount() async {
    try {
      final Object? answer = await _askDeletion(const <String, Object?>{
        'action': 'ready',
      }, _shortTimeout);
      return answer is Map && answer['state'] == 'ready';
    } on AuthFailure {
      return false;
    }
  }

  /// Welches Konto, entnimmt der Server dem Token. Mit dem langen Zeitlimit:
  /// geschlossen ist das Konto gleich, danach löscht die Function noch. Dauert
  /// es länger, sagt [accountExists], ob es geschlossen ist.
  @override
  Future<AccountDeletionOutcome> deleteAccount({
    bool removeStories = false,
  }) async {
    _signedInUserId();
    final Object? answer = await _askDeletion(<String, Object?>{
      'operation_id': newOperationId(),
      if (removeStories) 'remove_stories': true,
    }, _timeout);
    return switch (answer) {
      {'state': 'deleted'} => AccountDeletionOutcome.deleted,
      {'state': 'closed'} => AccountDeletionOutcome.closed,
      _ => throw const AuthBackendUnavailable(
        code: 'delete_account_unconfirmed',
      ),
    };
  }

  Future<Object?> _askDeletion(
    Map<String, Object?> question,
    Duration timeout,
  ) async {
    try {
      return await EdgeFunctionCall(
        _client.functions,
        deleteAccountFunction,
        question: question,
        timeout: timeout,
      ).answer;
    } on EdgeFunctionFailure catch (failure, stackTrace) {
      final String code = failure.code ?? failure.trouble.name;
      if (failure.code == activeRoleCode) {
        throw AuthAccountHasRole(code: code, stackTrace: stackTrace);
      }
      final int? status = failure.status;
      throw status != null && status < 500 || code == notConfiguredCode
          ? AuthRequestRejected(code: code, stackTrace: stackTrace)
          : AuthBackendUnavailable(code: code, stackTrace: stackTrace);
    }
  }

  @override
  Future<bool> accountExists() async {
    final String userId = _signedInUserId();
    bool exists = true;
    await _translateDataFailures(() async {
      final List<Map<String, dynamic>> rows = await _client
          .from(profilesView)
          .select(profileIdColumn)
          .eq(profileIdColumn, userId);
      exists = rows.isNotEmpty;
      return null;
    }, _shortTimeout);
    // Endete die Sitzung währenddessen, fragte der Client ohne Konto, und
    // keine Zeile heißt dann nichts.
    if (!_isSignedInAs(userId)) {
      throw const AuthRequestRejected(code: 'not_signed_in');
    }
    return exists;
  }

  String _signedInUserId() =>
      _auth.currentUser?.id ??
      (throw const AuthRequestRejected(code: 'not_signed_in'));

  /// Die RPC [checkUsernameFunction], `api.jsx:246-249`.
  ///
  /// Die Funktion ist `SECURITY DEFINER` und vergleicht
  /// `lower(username) = lower(p_username)`
  /// (`03_Backend/supabase-schema.sql:521-526`), die Prüfung ist also
  /// **unabhängig von der Groß- und Kleinschreibung**. Der Eindeutigkeitsindex
  /// auf der Spalte ist es nicht (`username TEXT UNIQUE`, `:201`). Das ist eine
  /// Asymmetrie des Backends und wird hier nicht ausgeglichen: sie zu
  /// "verbessern" hieße, im Client eine Regel zu erfinden, die der Server nicht
  /// kennt.
  ///
  /// Eine Antwort, die kein `bool` ist, wird ein Fehlschlag statt einer
  /// stillschweigenden `false`. Fehler-Isolation durch Konstruktion, wie im
  /// Fakt-Mapper: eine erfundene "Name ist frei"-Antwort wäre der teuerste
  /// Ausgang, weil das Schreiben danach am Eindeutigkeitsindex scheitert.
  @override
  Future<bool> checkUsernameTaken(String username) async {
    final Object? answer = await _translateDataFailures(
      () => _client.rpc<Object?>(
        checkUsernameFunction,
        params: <String, dynamic>{checkUsernameParameter: username},
      ),
      _shortTimeout,
    );
    if (answer is bool) {
      return answer;
    }
    throw AuthBackendUnavailable(
      code: 'check_username_returned_${answer.runtimeType}',
    );
  }

  /// `sb.from('profiles').update({ username }).eq('id', userId)` aus
  /// `api.jsx:253-258`, mit `isChange = false`.
  ///
  /// `username_changed_at` bleibt deshalb leer, und das ist die Absicht der
  /// Quelle: die einmalige Änderung soll nach der Registrierung noch verfügbar
  /// sein.
  ///
  /// **Das ist ein direkter Schreibzugriff des Clients auf `profiles`.** Ob die
  /// RLS-Policy dort ein `WITH CHECK` hat, entscheidet, ob ein Nutzer damit nur
  /// sein eigenes Profil ändern kann. Das ist die offene Entscheidung E-24 in
  /// `REBUILD_STATUS.md` und wird hier nicht gelöst, sondern gemeldet: der
  /// Client bleibt unvertraut, die Grenze liegt im Backend.
  @override
  Future<void> setUsername({
    required String userId,
    required String username,
  }) async {
    // Eine Kennung pro Aufruf. Ein erneuter Versuch nach einem Fehlschlag
    // ist ein neuer Aufruf mit frisch gelesener Version; die Kennung schützt
    // hier vor dem doppelten Senden innerhalb des Clients, nicht vor einem
    // Wiederholen durch den Nutzer, das der Server mit `55000` beantwortet.
    final String operation = newOperationId();
    await _translateDataFailures(() async {
      final List<Map<String, dynamic>> rows = await _client
          .from(profilesView)
          .select(versionColumn)
          .eq(profileIdColumn, userId);
      if (rows.isEmpty) {
        throw const AuthRequestRejected(code: 'profile_missing');
      }
      await _client.rpc<Object?>(
        setUsernameFunction,
        params: <String, dynamic>{
          checkUsernameParameter: username,
          'p_expected_version': rows.single[versionColumn],
          'p_operation': operation,
        },
      );
      return null;
    }, _shortTimeout);
  }

  /// Metadaten-Schlüssel des Namens aus [signUpWithPassword].
  static const String pendingUsernameMetadataKey = 'name';

  /// Setzt den Namen aus den Metadaten, wenn das Profil noch keinen hat.
  ///
  /// Die Metadaten sind vom Client frei beschreibbar. Das ist hier kein
  /// Problem: sie stammen vom selben Nutzer, und `set_username` prüft Form,
  /// Eindeutigkeit und Einmaligkeit auf dem Server.
  @override
  Future<String?> ownUsername(String userId) async {
    String? name;
    await _translateDataFailures(() async {
      final List<Map<String, dynamic>> rows = await _client
          .from(profilesView)
          .select(usernameColumn)
          .eq(profileIdColumn, userId);
      final Object? value = rows.isEmpty ? null : rows.single[usernameColumn];
      name = value is String && value.isNotEmpty ? value : null;
      return null;
    }, _shortTimeout);
    // Die eigene Zeile aus `public.profiles`, die RLS `own_profile` erlaubt
    // nur sie. Endete die Sitzung währenddessen, fragte der Client ohne
    // Konto, und keine Zeile hieße dann nichts.
    if (!_isSignedInAs(userId)) {
      throw const AuthRequestRejected(code: 'not_signed_in');
    }
    return name;
  }

  @override
  Future<void> claimPendingUsername() async {
    final User? user = _auth.currentUser;
    final Object? wanted = user?.userMetadata?[pendingUsernameMetadataKey];
    if (user == null || wanted is! String || wanted.isEmpty) {
      return;
    }
    // Google und Apple schreiben den bürgerlichen Namen unter denselben
    // Schlüssel. Der wird nie von selbst zum öffentlichen Benutzernamen.
    if (user.appMetadata['providers'] case final List<dynamic> providers
        when providers.any((Object? provider) => provider != 'email')) {
      return;
    }
    final String operation = newOperationId();
    await _translateDataFailures(() async {
      final List<Map<String, dynamic>> rows = await _client
          .from(profilesView)
          .select('$usernameColumn,$versionColumn')
          .eq(profileIdColumn, user.id);
      if (rows.isEmpty || rows.single[usernameColumn] != null) {
        return null;
      }
      await _client.rpc<Object?>(
        setUsernameFunction,
        params: <String, dynamic>{
          checkUsernameParameter: wanted,
          'p_expected_version': rows.single[versionColumn],
          'p_operation': operation,
        },
      );
      return null;
    }, _shortTimeout);
  }

  /// Metadaten-Schlüssel der Stadt aus [signUpWithPassword]. Heißt wie die
  /// Spalte, in der sie landet.
  static const String pendingHomeCityMetadataKey = 'hometown_city_id';

  /// Liest Sprache, Heimatort und Version des eigenen Kontos,
  /// `20261211133903_private_account_preferences.sql`.
  static const String getPreferencesFunction = 'get_account_preferences';

  /// Schreibt Sprache **und** Heimatort, mit erwarteter Version.
  static const String setPreferencesFunction = 'set_account_preferences';

  /// Die Meldung hinter `22023`, wenn die Stadt nicht `live` ist. Der Code
  /// allein genügt nicht, er trägt noch zwei andere Fehler. Ein Test liest den
  /// Text in der Migration nach.
  static const String cityNotSelectableMessage =
      'selectable city or NULL required';

  /// Der Ablauf steht in `docs/rebuild/p12b-heimatort.md`, Abschnitt 3.
  ///
  /// Die Auswahl liegt in den Metadaten des Kontos und nirgends am Gerät, ein
  /// anderes Konto kann sie also nicht erben. Bleibt der Kontowechsel mitten
  /// im Vorgang: vor jedem Schreiben prüft [_isSignedInAs], ob noch dasselbe
  /// Konto angemeldet ist, denn der Client sendet mit dem Token, das gerade
  /// gilt.
  @override
  Future<HomeCityClaim> claimPendingHomeCity() async {
    final User? user = _auth.currentUser;
    final Object? wanted = user?.userMetadata?[pendingHomeCityMetadataKey];
    if (user == null || wanted is! String || wanted.isEmpty) {
      return HomeCityClaim.nothingPending;
    }
    HomeCityClaim outcome = HomeCityClaim.nothingPending;
    await _translateDataFailures(() async {
      outcome = await _storeHomeCity(wanted, userId: user.id);
      return null;
    }, _shortTimeout);

    if (outcome != HomeCityClaim.nothingPending && _isSignedInAs(user.id)) {
      // Verbraucht, auch wenn die Stadt weg ist. `null` entfernt den Schlüssel.
      await _translateDataFailures(
        () => _auth.updateUser(
          UserAttributes(
            data: <String, Object?>{pendingHomeCityMetadataKey: null},
          ),
        ),
        _shortTimeout,
      );
    }
    return outcome;
  }

  Future<HomeCityClaim> _storeHomeCity(
    String cityId, {
    required String userId,
  }) async {
    final Object? preferences = await _client.rpc<Object?>(
      getPreferencesFunction,
      // Ohne diese Angabe schickt der Client `null` als Rumpf.
      params: const <String, dynamic>{},
    );
    if (!_isSignedInAs(userId)) {
      return HomeCityClaim.nothingPending;
    }
    if (preferences is! Map<String, dynamic>) {
      throw AuthBackendUnavailable(
        code: 'preferences_returned_${preferences.runtimeType}',
      );
    }
    if (preferences['hometown_city_id'] != null) {
      return HomeCityClaim.alreadySet;
    }
    try {
      await _client.rpc<Object?>(
        setPreferencesFunction,
        params: <String, dynamic>{
          // Unverändert zurück: die Funktion schreibt beide Felder.
          'p_content_language': preferences['content_language'],
          'p_hometown_city_id': cityId,
          'p_expected_version': preferences['version'],
          'p_operation': newOperationId(),
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == '22023' && error.message == cityNotSelectableMessage) {
        return HomeCityClaim.cityUnavailable;
      }
      rethrow;
    }
    return HomeCityClaim.stored;
  }

  bool _isSignedInAs(String userId) => _auth.currentUser?.id == userId;

  /// Führt [request] aus und übersetzt jeden Fehlschlag in eine [AuthFailure].
  ///
  /// Nötig, weil die beiden Username-Operationen über PostgREST laufen und
  /// deshalb `PostgrestException` werfen, nicht `AuthException`. Dieselbe
  /// Zuordnung wie in `SupabaseFactRemoteDataSource._translateFailures`, nur mit
  /// dem Fehlerbild dieses Features:
  ///
  /// * `PostgrestException`: das Backend hat geantwortet und abgelehnt, also
  ///   [AuthRequestRejected]. Deckt eine abgelehnte RLS-Policy (`42501`), einen
  ///   Verstoß gegen den Eindeutigkeitsindex (`23505`) und ein verschobenes
  ///   Schema. Nicht feiner, weil die Oberfläche daraus keine unterschiedliche
  ///   Handlung ableiten kann: für alle drei gibt es denselben Satz.
  /// * `AuthException`: über [translateError], damit ein abgelaufenes Token
  ///   dieselbe Antwort bekommt wie überall sonst.
  /// * alles übrige: [AuthBackendUnavailable].
  ///
  /// Die Meldung des Backends geht nicht mit. Sie kann Spaltennamen tragen.
  static Future<Object?> _translateDataFailures(
    Future<Object?> Function() request,
    Duration timeout,
  ) async {
    try {
      return await request().timeout(timeout);
    } on PostgrestException catch (error, stackTrace) {
      throw AuthRequestRejected(code: error.code, stackTrace: stackTrace);
    } on AuthFailure {
      // Schon übersetzt, etwa die fehlende Profilzeile.
      rethrow;
    } catch (error, stackTrace) {
      throw translateError(error, stackTrace);
    }
  }
}
