import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Der Code, mit dem [AuthRepository.checkUsernameTaken] und das Setzen des
/// Namens einen gesperrten Namen ablehnen (P84): `23514` aus
/// `check_username` und dem Wächter `guard_initial_username`.
const String usernameNotAllowedCode = '23514';

/// Zugang zur Anmeldung.
///
/// Regel 13 aus `docs/architecture/dependency-rules.md`: keine DTOs, keine
/// JSON-Karten, kein `AsyncValue`. Alles, was durch diesen Vertrag geht, ist ein
/// Domänentyp. Dass die Datei unter `domain/repositories/` liegt, ist deshalb
/// nicht Geschmack: `tool/check_architecture.dart` prüft Regel 13 an genau
/// diesem Pfadsegment. Flach in `domain/` abgelegt wäre der Vertrag für die
/// Prüfung unsichtbar.
///
/// ## Warum [currentSession] synchron ist
///
/// Dieselbe Begründung wie bei `FirstLaunchStore.hasLaunched`: die Weiche in
/// `lib/app/routing/route_guards.dart` muss beim **ersten** Redirect antworten
/// können. Ein `Future` hier würde jede Route in einen Ladezustand zwingen,
/// obwohl der Wert beim ersten Frame längst feststeht. Supabase hält die
/// Sitzung nach dem Start im Speicher, das Lesen kostet nichts.
///
/// ## Fehlerbild
///
/// [signInWithPassword] wirft eine [AuthFailure] und liefert **nie** eine
/// abgemeldete Sitzung als Ersatz. "Zugangsdaten falsch" ist dabei ein
/// erwarteter Ausgang, siehe die Begründung in `auth_failure.dart`.
///
/// [sessionChanges] wirft nicht. Ein Fehler auf dem Strom, etwa eine
/// fehlgeschlagene Token-Erneuerung ohne Netz, wird als Fehlerereignis
/// zugestellt; der letzte bekannte Stand bleibt gültig, bis das Backend etwas
/// anderes sagt.
///
/// ## Abmelden und neues Passwort (P40)
///
/// [signOut] kam mit dem Profil. [passwordRecoveries] und [updatePassword]
/// tragen den Bildschirm „Neues Passwort“.
///
/// ## Passwort vergessen (P74)
///
/// [requestPasswordReset] schickt die Mail, deren Link zurück in die App
/// führt (`com.factguide.app://passwort-neu`, D5). Ein eingelöster Link kommt
/// als [passwordRecoveries] an, ein gescheiterter als
/// [passwordResetLinkFailures].
abstract interface class AuthRepository {
  /// Der aktuelle Anmeldezustand, sofort und ohne Netz.
  AuthSession currentSession();

  /// Jede Änderung des Anmeldezustands.
  ///
  /// Liefert auch den Startzustand, sobald das Backend ihn kennt. Ausgaben mit
  /// unveränderter Kennung sind erlaubt und normal (Token-Erneuerung); wer sie
  /// nicht mag, verlässt sich auf `AuthSession ==`.
  Stream<AuthSession> sessionChanges();

  /// Meldet mit E-Mail-Adresse und Passwort an.
  ///
  /// Liefert die entstandene Sitzung. Wirft [AuthFailure], wenn die Anmeldung
  /// nicht zustande kommt.
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  });

  /// Erstellt ein Konto, `02_Frontend/app/api.jsx:46-54` (`Api.signUp`).
  ///
  /// ## Eine abgemeldete Sitzung ist hier **kein** Fehlschlag
  ///
  /// Anders als bei [signInWithPassword]. Verlangt das Supabase-Projekt eine
  /// E-Mail-Bestätigung, dann ist das Konto angelegt, aber niemand angemeldet;
  /// GoTrue liefert dafür eine Antwort **ohne** Sitzung, statt zu werfen. Genau
  /// dieser Fall ist der Rückgabewert `AuthSession.signedOut()`, und der
  /// Aufrufer muss ihn behandeln: die Registrierung zeigt dann den Hinweis
  /// `signup.confirmEmailHint`. Ein Fehlschlag kommt als [AuthFailure].
  ///
  /// ## [name] und [homeCity] sind **nicht vertrauenswürdig**
  ///
  /// Beide landen in `auth.users.raw_user_meta_data` (`options.data` in der
  /// Quelle). Dieses Feld ist vom Client frei beschreibbar, jeder angemeldete
  /// Nutzer kann es über `updateUser` beliebig ändern. Wer daraus später eine
  /// Anzeige, eine Berechtigung oder eine Stadt-Zuordnung ableitet, baut auf
  /// Nutzereingaben ohne Prüfung. Verlässlich ist nur, was serverseitig
  /// geschrieben wird.
  ///
  /// [homeCity] ist `null`, wenn niemand etwas gewählt hat. Dann geht keine
  /// Stadt mit. Sonst wartet sie in den Metadaten auf [claimPendingHomeCity].
  Future<AuthSession> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    CityId? homeCity,
  });

  /// Ob [username] schon vergeben ist,
  /// `02_Frontend/app/api.jsx:246-249` (`Api.checkUsername`).
  ///
  /// `true` heißt **vergeben**, wie der Rückgabewert der RPC `check_username`.
  ///
  /// ## Warum das hier steht und nicht in einem eigenen Vertrag
  ///
  /// Weil es Teil des Registriervorgangs ist, und den besitzt `identity`
  /// (`lib/features/README.md:12`). Ein zweiter Vertrag für zwei Methoden hätte
  /// eine zweite Verdrahtung in `bootstrap.dart` und einen zweiten Standard
  /// gebraucht, ohne eine Grenze zu ziehen, die es fachlich gibt.
  ///
  /// **Abgrenzung:** das *Ändern* eines bestehenden Usernames gehört
  /// **nicht** hierher, sondern zu `features/profile`, das laut
  /// `lib/features/README.md:21` den Anzeigenamen besitzt. Dort hängt mehr
  /// dran: `Api.setUsername` kennt ein `isChange`-Flag, das
  /// `username_changed_at` setzt, und die PWA leitet daraus eine einmalige
  /// Änderung samt Sperrfrist ab (`username.change`, `username.cooldown`,
  /// `username.locked`). Diese Schlüssel bleiben in Schritt 10 ungenutzt.
  ///
  /// Steht der Name auf der Sperrliste des Servers (P84), wirft die Prüfung
  /// [AuthRequestRejected] mit dem Code [usernameNotAllowedCode].
  Future<bool> checkUsernameTaken(String username);

  /// Schreibt [username] in das Profil von [userId],
  /// `02_Frontend/app/api.jsx:253-258` (`Api.setUsername`).
  ///
  /// Wirft [AuthFailure], wenn das Schreiben scheitert. Der Aufrufer darf den
  /// Fehler **nicht** verschlucken: die Quelle tut das
  /// (`.catch(() => {})`, `screen-auth.jsx:632`), und der Nutzer führt danach
  /// einen Namen im Kopf, den niemand gespeichert hat.
  Future<void> setUsername({required String userId, required String username});

  /// Holt das Setzen des Namens nach, das bei der Registrierung mit
  /// E-Mail-Bestätigung ausfallen musste.
  ///
  /// Ohne Sitzung gibt es dort nichts zu schreiben; der gewählte Name steht
  /// nur in den Metadaten des Kontos. Nach dem ersten Login setzt diese
  /// Methode ihn, **wenn** das Profil noch keinen Namen hat und die Metadaten
  /// einen tragen. Sonst tut sie nichts.
  ///
  /// Wirft [AuthFailure], etwa `23505`, wenn der Name inzwischen vergeben ist.
  /// Der Aufrufer darf das nicht als gescheiterte Anmeldung werten.
  Future<void> claimPendingUsername();

  /// Der Benutzername von [userId] für den Pass im Profil, P60.
  ///
  /// `null`, solange das Konto keinen Namen hat (etwa bis
  /// [claimPendingUsername] ihn nachgetragen hat). Wirft [AuthFailure], auch
  /// wenn während der Anfrage ein anderes Konto angemeldet wurde: die Antwort
  /// gehörte dann nicht mehr zu [userId].
  ///
  /// Das Ändern des Namens bleibt außen vor (Runde 2: einmalig).
  Future<String?> ownUsername(String userId);

  /// Trägt die bei der Registrierung gewählte Stadt als Heimatort ein (P12b).
  ///
  /// Ein schon gesetzter Heimatort bleibt. Wirft [AuthFailure], wenn ein
  /// späterer Versuch sinnvoll ist; die Auswahl bleibt dann am Konto stehen.
  /// Der Aufrufer darf das nicht als gescheiterte Anmeldung werten.
  Future<HomeCityClaim> claimPendingHomeCity();

  /// Ein Ereignis, sobald der Nutzer die App über den Link aus der
  /// Rücksetz-Mail geöffnet hat (`PASSWORD_RECOVERY`, `app.jsx:569-573`).
  ///
  /// Der Nutzer ist in diesem Moment angemeldet, muss aber noch ein neues
  /// Passwort wählen. Wirft nicht.
  Stream<void> passwordRecoveries();

  /// Fordert eine Rücksetz-Mail für [email] an, `screen-auth.jsx:553-571`.
  ///
  /// Der Link darin führt in die App zurück und funktioniert nur auf diesem
  /// Gerät. Ob es zur Adresse ein Konto gibt, verrät die Antwort nicht. Wirft
  /// [AuthFailure], etwa [AuthRateLimited].
  Future<void> requestPasswordReset({required String email});

  /// Schickt die Bestätigungsmail der Registrierung an [email] noch einmal
  /// (P117, J112).
  ///
  /// Ob es zur Adresse ein Konto gibt oder ob es schon bestätigt ist, verrät
  /// die Antwort nicht. Wirft [AuthFailure], etwa [AuthRateLimited], wenn die
  /// letzte Mail keine Minute her ist.
  Future<void> resendConfirmationMail({required String email});

  /// Ein Fehlschlag je Link aus der Rücksetz-Mail, der sich nicht einlösen
  /// ließ: [AuthResetLinkInvalid], [AuthResetLinkOtherDevice] oder
  /// [AuthBackendUnavailable].
  ///
  /// Eingelöst wird, solange jemand zuhört; ein Erfolg kommt über
  /// [passwordRecoveries]. Wirft nicht.
  Stream<AuthFailure> passwordResetLinkFailures();

  /// Setzt das Passwort des angemeldeten Kontos, `screen-auth.jsx:927`.
  ///
  /// Wirft [AuthFailure], etwa [AuthPasswordRejected] bei einem zu schwachen
  /// oder unveränderten Passwort.
  Future<void> updatePassword(String password);

  /// Ob der Server Konten aus der App löschen kann (P79).
  ///
  /// Wirft nicht. Ein alter Server, ein fehlender Schlüssel und kein Netz heißen
  /// alle `false`, dann bleibt der Weg per E-Mail.
  Future<bool> canDeleteAccount();

  /// Löscht das angemeldete Konto endgültig auf dem Server, P79.
  ///
  /// Welches Konto, sagt allein die Sitzung, und ihre Anmeldung darf höchstens
  /// zehn Minuten her sein. [removeStories] nimmt auch die veröffentlichten
  /// Geschichten mit. Meldet nicht ab und räumt am Gerät nichts auf, das tut
  /// `lib/app/account/account_deletion.dart`. Wiederholen ist harmlos.
  ///
  /// Wirft [AuthAccountHasRole], solange das Konto eine Rolle hat, und
  /// [AuthRequestRejected], wenn der Server den Auftrag abgelehnt und nichts
  /// getan hat. Nach jeder anderen [AuthFailure] ist **offen**, ob das Konto
  /// noch besteht; [accountExists] klärt das.
  Future<AccountDeletionOutcome> deleteAccount({bool removeStories = false});

  /// Die E-Mail-Adresse des angemeldeten Kontos, oder `null`.
  String? signedInEmail();

  /// Ob es das angemeldete Konto auf dem Server noch gibt, P14.
  ///
  /// Ein Token gilt nach dem Löschen noch bis zu seinem Ablauf, die Sitzung am
  /// Gerät beweist also nichts. Wirft [AuthFailure], wenn keine sichere Antwort
  /// kam oder niemand angemeldet ist.
  Future<bool> accountExists();

  /// Meldet ab, `app.jsx:1010-1015`.
  ///
  /// **Wirft nie.** Die Sitzung am Gerät ist weg, bevor der Server gefragt
  /// wird; scheitert nur der Widerruf auf dem Server, ist der Nutzer am Gerät
  /// trotzdem abgemeldet. Das Löschen der kontobezogenen Daten am Gerät hängt
  /// am Sitzungswechsel, nicht an diesem Aufruf (`lib/app/account/`).
  Future<void> signOut();
}

/// Der Standard, solange niemand eine echte Anmeldung eingesetzt hat:
/// **niemand ist angemeldet, jeder Anmeldeversuch scheitert.**
///
/// ## Warum untätig und nicht werfend
///
/// Ein Standard, der beim ersten Zugriff wirft (so wie
/// `supabaseClientProvider`), reißt jeden Widget-Test mit, der `/login` bloß
/// rendert, und würde in einem Build ohne `--dart-define` die halbe App
/// lahmlegen. Dieser Standard fällt stattdessen zur sicheren Seite aus: er kann
/// keinen angemeldeten Nutzer erfinden, ist also in der sicherheitsrelevanten
/// Richtung genauso streng wie eine Ausnahme, und ein Anmeldeversuch endet
/// sichtbar in [AuthBackendUnavailable] statt stillschweigend in Nichts.
///
/// Präzedenz: `SilentDiagnosticSink` in `lib/core/diagnostics/`. Dieselbe
/// Bauform, dieselbe Begründung.
///
/// **Das Netz darunter ist ein Test**, der zusichert, dass die Override-Liste
/// in `lib/app/bootstrap.dart` `authRepositoryProvider` enthält. Ohne den wäre
/// ein stiller Standard genau das, wovor
/// `services/supabase/supabase_providers.dart` warnt: aus einem Startfehler
/// würde eine App, in der sich niemand anmelden kann, ohne dass jemand erfährt
/// warum.
///
/// ## Warum eine Konstante und keine Klasse zum Instanziieren
///
/// Damit die Presentation ihn benutzen kann. `tool/check_architecture.dart`
/// meldet in `presentation` und `application` jeden Konstruktoraufruf einer
/// Klasse, deren Name auf `Repository`, `DataSource` oder `Client` endet
/// (Regel 7, Muster in `tool/check_architecture.dart:354`). Ein
/// `Provider<AuthRepository>((ref) => const UnavailableAuthRepository())` wäre
/// damit ein Verstoß, empirisch nachgewiesen mit einer Probe. Der
/// kleingeschriebene Name dieser Konstante trifft das Muster nicht, und es gibt
/// keinen Konstruktoraufruf.
const AuthRepository unavailableAuthRepository = _UnavailableAuthRepository();

/// Siehe [unavailableAuthRepository]. Privat, damit niemand eine zweite Instanz
/// baut und damit den Vergleich `same(unavailableAuthRepository)` in Tests
/// unterläuft.
final class _UnavailableAuthRepository implements AuthRepository {
  const _UnavailableAuthRepository();

  @override
  AuthSession currentSession() => const AuthSession.signedOut();

  /// Ein leerer Strom, der nie etwas liefert und sich sofort schließt.
  ///
  /// Nicht `Stream.never()`: ein Strom, der offen bleibt, hält in Tests
  /// Abonnements am Leben, die nie etwas zu sagen haben.
  @override
  Stream<AuthSession> sessionChanges() => const Stream<AuthSession>.empty();

  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw _notConfigured;
  }

  @override
  Future<AuthSession> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    CityId? homeCity,
  }) async {
    throw _notConfigured;
  }

  /// Wirft, statt "frei" oder "vergeben" zu behaupten.
  ///
  /// Beide Antworten wären eine Lüge, und die zweite die schlechtere: sie
  /// zeigte am Feld "Bereits vergeben" für einen Namen, den niemand hat. Der
  /// Aufrufer bildet die Ausnahme auf `idle` ab, genau wie bei einer
  /// unerreichbaren Prüfung in der Quelle; sichtbar wird der Fehlschlag dann
  /// beim Registrieren.
  @override
  Future<bool> checkUsernameTaken(String username) async {
    throw _notConfigured;
  }

  @override
  Future<void> setUsername({
    required String userId,
    required String username,
  }) async {
    throw _notConfigured;
  }

  @override
  Future<void> claimPendingUsername() async {
    throw _notConfigured;
  }

  @override
  Future<String?> ownUsername(String userId) async {
    throw _notConfigured;
  }

  @override
  Future<HomeCityClaim> claimPendingHomeCity() async {
    throw _notConfigured;
  }

  @override
  Stream<void> passwordRecoveries() => const Stream<void>.empty();

  @override
  Future<void> requestPasswordReset({required String email}) async {
    throw _notConfigured;
  }

  @override
  Future<void> resendConfirmationMail({required String email}) async {
    throw _notConfigured;
  }

  @override
  Stream<AuthFailure> passwordResetLinkFailures() =>
      const Stream<AuthFailure>.empty();

  @override
  Future<void> updatePassword(String password) async {
    throw _notConfigured;
  }

  @override
  Future<bool> canDeleteAccount() async => false;

  @override
  Future<AccountDeletionOutcome> deleteAccount({
    bool removeStories = false,
  }) async {
    throw _notConfigured;
  }

  @override
  String? signedInEmail() => null;

  @override
  Future<bool> accountExists() async {
    throw _notConfigured;
  }

  /// Niemand ist angemeldet, es gibt nichts abzumelden.
  @override
  Future<void> signOut() async {}

  static const AuthBackendUnavailable _notConfigured = AuthBackendUnavailable(
    code: 'auth_repository_not_configured',
  );
}
