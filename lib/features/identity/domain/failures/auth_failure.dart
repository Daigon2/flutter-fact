/// Erwartete Fehlschläge der Anmeldung.
///
/// Aufgebaut wie `FactFailure` in `features/facts`, aus denselben Gründen:
///
/// * **Keine Vendor-Objekte.** Eine `AuthException` verlässt die Datenschicht
///   nicht (`api-and-domain-design.md`: "Do not expose vendor SDK types outside
///   adapters").
/// * **Kein Oberflächentext.** `data-flow.md` §5: "domain failures contain no
///   localized text." Welcher Satz erscheint, entscheidet
///   `presentation/formatting/auth_failure_text.dart`.
/// * **Nicht die Meldung des Backends.** `cross-cutting-concerns.md`:
///   "Sensitive backend details are never shown to users." Übrig bleiben ein
///   technischer [AuthFailure.code] und die Stapelspur.
///
/// ## Geworfen, nicht als `Result` geliefert
///
/// `implements Exception` und ein `throw` im Vertrag, genau wie bei
/// `FactFailure`. Ein `Result`-Typ wäre die andere vertretbare Wahl, aber die
/// Auswahl einer Result-Bibliothek ist eine offene Entscheidung, und dieser
/// Schritt nimmt sie nicht vorweg.
///
/// **Folge, die man kennen muss:** "Zugangsdaten falsch" ist ein *erwarteter*
/// Ausgang der Anmeldung und landet trotzdem in `AsyncError`. Ein `AsyncError`
/// heißt hier also nicht "etwas ist kaputt", sondern "die Anmeldung ist nicht
/// zustande gekommen". Wer diese Zustände auswertet, darf daraus keine
/// Absturzmeldung machen.
library;

/// Basis aller erwarteten Fehlschläge der Anmeldung.
sealed class AuthFailure implements Exception {
  /// [code] ist ein technischer Diagnosecode, wenn das Backend einen geliefert
  /// hat, etwa `invalid_credentials` oder ein HTTP-Status.
  const AuthFailure({this.code, this.stackTrace});

  /// Technischer Code, falls vorhanden. Nie ein Oberflächentext.
  final String? code;

  /// Stapelspur der Ursache, wo eine sinnvoll ist.
  final StackTrace? stackTrace;

  /// Kurzname für Diagnose und Tests.
  String get kind;

  @override
  String toString() => 'AuthFailure($kind${code == null ? '' : ', $code'})';
}

/// E-Mail-Adresse oder Passwort passen nicht.
///
/// Absichtlich **nicht** getrennt in "Konto existiert nicht" und "Passwort
/// falsch". Supabase trennt das ebenfalls nicht, und das ist richtig: die
/// Unterscheidung wäre eine Auskunft darüber, welche Adressen ein Konto haben.
final class AuthInvalidCredentials extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthInvalidCredentials({super.code, super.stackTrace});

  @override
  String get kind => 'invalidCredentials';
}

/// Das Konto existiert, die E-Mail-Adresse ist aber noch nicht bestätigt.
final class AuthEmailNotConfirmed extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthEmailNotConfirmed({super.code, super.stackTrace});

  @override
  String get kind => 'emailNotConfirmed';
}

/// Das Backend hat geantwortet und die Anfrage abgelehnt.
///
/// Deckt alles, was eine Antwort hatte, aber keiner der beiden Fälle oben ist:
/// Ratenbegrenzung, abgeschaltete Anmeldeart, fehlgeschlagene Captcha-Prüfung,
/// Validierungsfehler des Servers. Ein Wiederholen hilft meistens nicht.
final class AuthRequestRejected extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthRequestRejected({super.code, super.stackTrace});

  @override
  String get kind => 'requestRejected';
}

/// Zu viele Versuche in kurzer Zeit, P40.
///
/// Eigener Fall, weil der Nutzer daraus etwas anderes macht als aus „hat nicht
/// geklappt“: warten statt sofort wiederholen. Die PWA zeigt dafür
/// `auth.error.rateLimit` (`screen-auth.jsx:171`).
final class AuthRateLimited extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthRateLimited({super.code, super.stackTrace});

  @override
  String get kind => 'rateLimited';
}

/// Der Server hält die E-Mail-Adresse für ungültig, P40.
///
/// Der Client prüft das Format weiterhin **nicht** selbst; dieser Fall kommt
/// nur aus der Antwort des Servers (`screen-auth.jsx:178`).
final class AuthInvalidEmail extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthInvalidEmail({super.code, super.stackTrace});

  @override
  String get kind => 'invalidEmail';
}

/// Das Konto hat noch eine Redaktionsrolle und lässt sich so nicht löschen,
/// P14. Erst muss jemand die Rolle entziehen.
final class AuthAccountHasRole extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthAccountHasRole({super.code, super.stackTrace});

  @override
  String get kind => 'accountHasRole';
}

/// Das Konto ist geschlossen und wird gerade gelöscht (P79). Anmelden geht
/// nicht mehr, die Adresse wird frei, sobald der Login weg ist.
final class AuthAccountClosed extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthAccountClosed({super.code, super.stackTrace});

  @override
  String get kind => 'accountClosed';
}

/// Es kam gar keine brauchbare Antwort.
///
/// Kein Netz, Zeitüberschreitung (Code `timeout`, nach 15 bzw. 8 Sekunden wie
/// `authWithTimeout` der PWA), Serverfehler, und der Fall "es gibt hier
/// überhaupt keine Anmeldung", siehe `unavailableAuthRepository` in
/// `domain/repositories/auth_repository.dart`.
///
/// Warum nicht feiner: "offline" von "Server kaputt" zu trennen bräuchte ein
/// Konnektivitätssignal, und ein Paket dafür ist eine Entscheidung der Stufe 3.
/// Dieselbe Begründung wie bei `FactBackendUnreachable`.
final class AuthBackendUnavailable extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthBackendUnavailable({super.code, super.stackTrace});

  @override
  String get kind => 'backendUnavailable';
}

/// Zu dieser E-Mail-Adresse gibt es schon ein Konto.
///
/// Eigener Fall und nicht [AuthRequestRejected], weil die Registrierung dafür
/// einen eigenen Satz zeigt (`onboarding.errAlreadyRegistered`).
///
/// **Das ist eine Auskunft darüber, welche Adressen ein Konto haben**, und damit
/// genau die Unterscheidung, die [AuthInvalidCredentials] bewusst *nicht* macht.
/// Der Unterschied ist nicht Inkonsequenz, sondern die Quelle: GoTrue antwortet
/// bei der Registrierung von sich aus mit `user_already_exists`, sobald die
/// Bestätigungspflicht im Projekt aus ist. Wer diese Auskunft schließen will,
/// muss das im Supabase-Projekt tun (Einstellung "Confirm email"), nicht im
/// Client. Die PWA zeigt denselben Satz (`screen-auth.jsx:640`).
final class AuthEmailAlreadyRegistered extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthEmailAlreadyRegistered({super.code, super.stackTrace});

  @override
  String get kind => 'emailAlreadyRegistered';
}

/// Der Server hat das Passwort abgelehnt, in der Regel als zu kurz.
///
/// Die Mindestlänge kennt nur der Server (im Projekt sechs Zeichen, siehe
/// `onboarding.errPassword`). Der Client prüft sie ausdrücklich **nicht**, damit
/// eine serverseitig geänderte Regel nicht zwei Wahrheiten hat; dieselbe
/// Begründung wie beim Verzicht auf eine Formatprüfung der E-Mail-Adresse.
final class AuthPasswordRejected extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthPasswordRejected({super.code, super.stackTrace});

  @override
  String get kind => 'passwordRejected';
}

/// Der Link aus der Rücksetz-Mail ließ sich nicht einlösen: abgelaufen, schon
/// benutzt oder kein Link, den diese App annimmt (P74).
///
/// Ein neuer Link hilft, deshalb sagt der Text das. Ein Link mit fertigem
/// Token statt Code fällt absichtlich auch hierher, siehe
/// `SupabaseAuthRemoteDataSource.redeemPasswordResetLink`.
final class AuthResetLinkInvalid extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthResetLinkInvalid({super.code, super.stackTrace});

  @override
  String get kind => 'resetLinkInvalid';
}

/// Der Link aus der Rücksetz-Mail kam auf einem Gerät an, das ihn nicht
/// angefordert hat (P74).
///
/// PKCE legt den Schlüssel zum Einlösen auf dem anfordernden Gerät ab. Ein
/// neuer Link, auf demselben fremden Gerät angefordert, funktioniert dort;
/// der alte nur auf dem Gerät, von dem er kam.
final class AuthResetLinkOtherDevice extends AuthFailure {
  /// Siehe [AuthFailure].
  const AuthResetLinkOtherDevice({super.code, super.stackTrace});

  @override
  String get kind => 'resetLinkOtherDevice';
}
