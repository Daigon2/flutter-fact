import 'dart:async';

import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Steuerbarer Ersatz für [AuthRepository].
///
/// Ein Fake und kein Mock: `docs/engineering/testing.md` §5 verlangt für
/// Repositories und zustandstragende Mitspieler einen Fake. Er zählt Aufrufe,
/// weil die Zahl an einer Stelle Verhalten ist (ein gesperrter Knopf darf
/// `signIn` nicht zweimal starten), aber er prüft keine Aufrufreihenfolgen.
///
/// Liegt beim besitzenden Feature, wie es `testing.md` §Fixtures verlangt.
class FakeAuthRepository implements AuthRepository {
  /// [initial] ist der Zustand, den [currentSession] vor der ersten Ausgabe
  /// liefert.
  FakeAuthRepository({AuthSession initial = const AuthSession.signedOut()})
    : _current = initial;

  final StreamController<AuthSession> _sessions =
      StreamController<AuthSession>.broadcast();

  AuthSession _current;

  /// Was [signInWithPassword] wirft, oder `null` für Erfolg.
  AuthFailure? failure;

  /// Kennung, die eine erfolgreiche Anmeldung liefert.
  String userId = 'user-1';

  /// Solange gesetzt und nicht erfüllt, hängt [signInWithPassword]. Damit ist
  /// der Ladezustand prüfbar, ohne mit Zeit zu arbeiten
  /// (`testing.md`: "Do not use arbitrary delays").
  Completer<void>? gate;

  /// Wie oft [signInWithPassword] gerufen wurde.
  int signInCount = 0;

  /// Was [signUpWithPassword] wirft, oder `null` für Erfolg.
  AuthFailure? signUpFailure;

  /// Ob die Registrierung eine Sitzung liefert.
  ///
  /// `false` ist der Bestätigungsfall: das Konto ist angelegt, niemand ist
  /// angemeldet. Der Vertrag liefert dafür eine abgemeldete Sitzung, statt zu
  /// werfen.
  bool signUpCreatesSession = true;

  /// Wie [gate], nur für [signUpWithPassword].
  Completer<void>? signUpGate;

  /// Wie oft [signUpWithPassword] gerufen wurde.
  int signUpCount = 0;

  /// Womit [signUpWithPassword] zuletzt gerufen wurde.
  String? lastSignUpEmail;

  /// Siehe [lastSignUpEmail].
  String? lastSignUpPassword;

  /// Siehe [lastSignUpEmail]. Prüft, dass der Username als Name mitgeht.
  String? lastSignUpName;

  /// Siehe [lastSignUpEmail]. Prüft, dass die gewählte Stadt mitgeht.
  CityId? lastSignUpHomeCity;

  /// Die Antwort von [checkUsernameTaken]. `true` heißt vergeben.
  bool usernameTaken = false;

  /// Was [checkUsernameTaken] wirft, oder `null` für eine Antwort.
  AuthFailure? checkUsernameFailure;

  /// Wie [gate], nur für [checkUsernameTaken].
  Completer<void>? checkUsernameGate;

  /// Jeder geprüfte Wert, in der Reihenfolge der Aufrufe.
  ///
  /// Eine Liste und kein Zähler: bei der Prüfung mit Verzögerung ist die
  /// **Zahl** der Aufrufe Verhalten (vor Ablauf keiner, danach genau einer), und
  /// bei einem Wettlauf zusätzlich, **welcher** Wert geprüft wurde.
  final List<String> checkedUsernames = <String>[];

  /// Was [setUsername] wirft, oder `null` für Erfolg.
  AuthFailure? setUsernameFailure;

  /// Wie oft [setUsername] gerufen wurde.
  int setUsernameCount = 0;

  /// Womit [setUsername] zuletzt gerufen wurde.
  String? lastSetUsernameUserId;

  /// Siehe [lastSetUsernameUserId].
  String? lastSetUsernameValue;

  /// Womit zuletzt gerufen wurde. Prüft, dass die Adresse getrimmt und das
  /// Passwort **nicht** getrimmt ankommt.
  String? lastEmail;

  /// Siehe [lastEmail].
  String? lastPassword;

  /// Ob noch jemand am Sitzungsstrom hängt. Zeigt, ob `ref.onDispose` das
  /// Abonnement wirklich abgeräumt hat.
  bool get hasSessionListeners => _sessions.hasListener;

  /// Schickt [session] über den Strom, wie Supabase es bei
  /// `onAuthStateChange` tut.
  void emit(AuthSession session) {
    _current = session;
    _sessions.add(session);
  }

  /// Schickt einen Fehler über den Strom, wie der Vendor es bei einer
  /// fehlgeschlagenen Token-Erneuerung tut.
  void emitError(Object error) => _sessions.addError(error);

  /// Schließt den Strom. Für [close_sinks] und damit kein Test einen offenen
  /// Controller hinterlässt.
  Future<void> close() async {
    await _sessions.close();
    await _resetLinkFailures.close();
  }

  @override
  AuthSession currentSession() => _current;

  @override
  Stream<AuthSession> sessionChanges() => _sessions.stream;

  /// Wie oft [checkUsernameTaken] gerufen wurde.
  int get checkUsernameCount => checkedUsernames.length;

  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    signInCount++;
    lastEmail = email;
    lastPassword = password;
    final open = gate;
    if (open != null) {
      await open.future;
    }
    final problem = failure;
    if (problem != null) {
      throw problem;
    }
    final session = AuthSession.signedIn(userId: userId);
    emit(session);
    return session;
  }

  @override
  Future<AuthSession> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    CityId? homeCity,
  }) async {
    signUpCount++;
    lastSignUpEmail = email;
    lastSignUpPassword = password;
    lastSignUpName = name;
    lastSignUpHomeCity = homeCity;
    final open = signUpGate;
    if (open != null) {
      await open.future;
    }
    final problem = signUpFailure;
    if (problem != null) {
      throw problem;
    }
    if (!signUpCreatesSession) {
      // Kein `emit`: es ist niemand angemeldet, der Sitzungsstrom hat nichts zu
      // melden.
      return const AuthSession.signedOut();
    }
    final session = AuthSession.signedIn(userId: userId);
    emit(session);
    return session;
  }

  @override
  Future<bool> checkUsernameTaken(String username) async {
    checkedUsernames.add(username);
    final open = checkUsernameGate;
    if (open != null) {
      await open.future;
    }
    final problem = checkUsernameFailure;
    if (problem != null) {
      throw problem;
    }
    return usernameTaken;
  }

  /// Was [claimPendingUsername] wirft, oder `null` für Erfolg.
  AuthFailure? claimPendingUsernameFailure;

  /// Wie oft [claimPendingUsername] gerufen wurde.
  int claimPendingUsernameCount = 0;

  /// Was [ownUsername] je Konto liefert; fehlt das Konto, `null`.
  final Map<String, String?> ownUsernames = <String, String?>{};

  /// Jede Anfrage an [ownUsername], in Reihenfolge.
  final List<String> ownUsernameRequests = <String>[];

  /// Hält die Antwort von [ownUsername] zurück.
  Completer<void>? ownUsernameGate;

  /// Der Fehler, den [ownUsername] wirft, etwa ohne Netz.
  Object? ownUsernameFailure;

  @override
  Future<String?> ownUsername(String userId) async {
    ownUsernameRequests.add(userId);
    await ownUsernameGate?.future;
    if (ownUsernameFailure case final Object failure) {
      throw failure;
    }
    return ownUsernames[userId];
  }

  @override
  Future<void> claimPendingUsername() async {
    claimPendingUsernameCount++;
    final problem = claimPendingUsernameFailure;
    if (problem != null) {
      throw problem;
    }
  }

  /// Was [claimPendingHomeCity] wirft, oder `null` für [homeCityClaim].
  AuthFailure? claimPendingHomeCityFailure;

  /// Der Ausgang von [claimPendingHomeCity].
  HomeCityClaim homeCityClaim = HomeCityClaim.nothingPending;

  /// Wie oft [claimPendingHomeCity] gerufen wurde.
  int claimPendingHomeCityCount = 0;

  @override
  Future<HomeCityClaim> claimPendingHomeCity() async {
    claimPendingHomeCityCount++;
    final problem = claimPendingHomeCityFailure;
    if (problem != null) {
      throw problem;
    }
    return homeCityClaim;
  }

  @override
  Future<void> setUsername({
    required String userId,
    required String username,
  }) async {
    setUsernameCount++;
    lastSetUsernameUserId = userId;
    lastSetUsernameValue = username;
    final problem = setUsernameFailure;
    if (problem != null) {
      throw problem;
    }
  }

  final StreamController<void> _recoveries = StreamController<void>.broadcast();

  /// Meldet ein PASSWORD_RECOVERY wie nach dem Link aus der Mail.
  void emitPasswordRecovery() => _recoveries.add(null);

  @override
  Stream<void> passwordRecoveries() => _recoveries.stream;

  final StreamController<AuthFailure> _resetLinkFailures =
      StreamController<AuthFailure>.broadcast();

  /// Meldet einen Link aus der Rücksetz-Mail, der nicht einzulösen war (P74).
  void emitPasswordResetLinkFailure(AuthFailure failure) =>
      _resetLinkFailures.add(failure);

  @override
  Stream<AuthFailure> passwordResetLinkFailures() => _resetLinkFailures.stream;

  /// Was [requestPasswordReset] wirft, oder `null` für Erfolg.
  AuthFailure? passwordResetFailure;

  /// Hält [requestPasswordReset] an, bis der Test ihn freigibt.
  Completer<void>? passwordResetGate;

  /// Alle Adressen, für die eine Rücksetz-Mail angefordert wurde.
  final List<String> passwordResetRequests = <String>[];

  @override
  Future<void> requestPasswordReset({required String email}) async {
    passwordResetRequests.add(email);
    final open = passwordResetGate;
    if (open != null) {
      await open.future;
    }
    final problem = passwordResetFailure;
    if (problem != null) {
      throw problem;
    }
  }

  /// Was [resendConfirmationMail] wirft, oder `null` für Erfolg.
  AuthFailure? confirmationMailFailure;

  /// Hält [resendConfirmationMail] an, bis der Test ihn freigibt.
  Completer<void>? confirmationMailGate;

  /// Alle Adressen, an die die Bestätigungsmail noch einmal ging.
  final List<String> confirmationMails = <String>[];

  @override
  Future<void> resendConfirmationMail({required String email}) async {
    confirmationMails.add(email);
    final open = confirmationMailGate;
    if (open != null) {
      await open.future;
    }
    final problem = confirmationMailFailure;
    if (problem != null) {
      throw problem;
    }
  }

  /// Was [updatePassword] wirft, oder `null` für Erfolg.
  AuthFailure? updatePasswordFailure;

  /// Hält [updatePassword] an, bis der Test ihn freigibt.
  Completer<void>? updatePasswordGate;

  /// Alle Passwörter, die [updatePassword] bekommen hat.
  final List<String> updatedPasswords = <String>[];

  @override
  Future<void> updatePassword(String password) async {
    updatedPasswords.add(password);
    final open = updatePasswordGate;
    if (open != null) {
      await open.future;
    }
    final problem = updatePasswordFailure;
    if (problem != null) {
      throw problem;
    }
  }

  /// Ob es das Konto auf dem Server noch gibt.
  bool accountIsThere = true;

  /// Was [accountExists] nacheinander wirft; `null` heißt: antworten. Ist die
  /// Liste leer, antwortet es immer.
  final List<Object?> accountExistsFailures = <Object?>[];

  /// Wie oft [accountExists] gerufen wurde.
  int accountExistsCount = 0;

  @override
  Future<bool> accountExists() async {
    accountExistsCount++;
    if (accountExistsFailures.isNotEmpty) {
      final Object? problem = accountExistsFailures.removeAt(0);
      if (problem != null) {
        throw problem;
      }
    }
    return accountIsThere;
  }

  /// Was [canDeleteAccount] antwortet.
  bool serverCanDelete = true;

  /// Wie oft [canDeleteAccount] gerufen wurde.
  int canDeleteAccountCount = 0;

  @override
  Future<bool> canDeleteAccount() async {
    canDeleteAccountCount++;
    return serverCanDelete;
  }

  /// Was [deleteAccount] antwortet, wenn es nicht wirft.
  AccountDeletionOutcome deleteAccountOutcome = AccountDeletionOutcome.deleted;

  /// Was [deleteAccount] wirft, oder `null` für Erfolg.
  AuthFailure? deleteAccountFailure;

  /// Ob das Konto trotz [deleteAccountFailure] gelöscht ist: die Antwort ging
  /// verloren.
  bool deletesDespiteFailure = false;

  /// Hält [deleteAccount] an, bis der Test ihn freigibt.
  Completer<void>? deleteAccountGate;

  /// Wie oft [deleteAccount] gerufen wurde.
  int deleteAccountCount = 0;

  /// Ob zuletzt auch die veröffentlichten Geschichten gehen sollten.
  bool? lastRemoveStories;

  @override
  String? signedInEmail() =>
      _current.isSignedIn ? '${_current.userId}@fact.test' : null;

  @override
  Future<AccountDeletionOutcome> deleteAccount({
    bool removeStories = false,
  }) async {
    deleteAccountCount++;
    lastRemoveStories = removeStories;
    await deleteAccountGate?.future;
    final problem = deleteAccountFailure;
    if (problem == null || deletesDespiteFailure) {
      accountIsThere = false;
    }
    if (problem != null) {
      throw problem;
    }
    return deleteAccountOutcome;
  }

  /// Läuft zu Beginn von [signOut]: was vorher schon erledigt sein muss.
  Future<void> Function()? onSignOut;

  /// Wie oft [signOut] gerufen wurde.
  int signOutCount = 0;

  @override
  Future<void> signOut() async {
    signOutCount++;
    await onSignOut?.call();
    emit(const AuthSession.signedOut());
  }
}
