import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Die Anmeldeschnittstelle des Backends, aus Sicht der Datenschicht.
///
/// Regel 14 aus `docs/architecture/dependency-rules.md`: keine
/// Präsentationsmodelle. Hier gehen ausschließlich Domänentypen durch, und
/// **kein** Vendor-Typ: eine `Session`, ein `AuthResponse` oder eine
/// `AuthException` von Supabase erscheint in diesem Vertrag nicht.
///
/// ## Warum dieser Vertrag anders aussieht als `FactRemoteDataSource`
///
/// Der Fakten-Vertrag liefert `Object?`, also die Rohantwort, weil dort die
/// eigentliche Arbeit im Abbilden von Zeilen liegt und diese Arbeit prüfbar
/// getrennt gehört. Bei der Anmeldung gibt es keine Zeilen: die Antwort ist
/// eine Sitzung, und die einzige Abbildung ist "nimm die Nutzerkennung, lass
/// das Token liegen". Diese eine Zeile in eine eigene Mapper-Datei zu legen
/// würde die Grenze nicht schärfer machen, sondern nur die Zahl der Dateien
/// erhöhen.
abstract interface class AuthRemoteDataSource {
  /// Der aktuelle Anmeldezustand, aus dem Speicher des Clients.
  AuthSession currentSession();

  /// Jede Änderung des Anmeldezustands, inklusive Fehlerereignissen.
  Stream<AuthSession> sessionChanges();

  /// Meldet an. Wirft [AuthFailure].
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  });

  /// Legt ein Konto an. Wirft [AuthFailure].
  ///
  /// Eine abgemeldete Sitzung ist der Bestätigungsfall und **kein** Fehlschlag,
  /// siehe `AuthRepository.signUpWithPassword`.
  Future<AuthSession> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    CityId? homeCity,
  });

  /// Ein Ereignis je geöffnetem Link aus der Rücksetz-Mail, P40.
  Stream<void> passwordRecoveries();

  /// Fordert die Rücksetz-Mail an, P74. Wirft [AuthFailure].
  Future<void> requestPasswordReset({required String email});

  /// Schickt die Bestätigungsmail noch einmal, P117. Wirft [AuthFailure].
  Future<void> resendConfirmationMail({required String email});

  /// Löst Links aus der Rücksetz-Mail ein und meldet die gescheiterten, P74.
  Stream<AuthFailure> passwordResetLinkFailures();

  /// Setzt das Passwort des angemeldeten Kontos. Wirft [AuthFailure].
  Future<void> updatePassword(String password);

  /// Meldet ab. Wirft nicht, siehe `AuthRepository.signOut`.
  Future<void> signOut();

  /// `true` heißt vergeben. Wirft [AuthFailure].
  Future<bool> checkUsernameTaken(String username);

  /// Schreibt den Username in das Profil. Wirft [AuthFailure].
  Future<void> setUsername({required String userId, required String username});

  /// Siehe `AuthRepository.canDeleteAccount`. Wirft nicht.
  Future<bool> canDeleteAccount();

  /// Löscht das angemeldete Konto. Wirft [AuthFailure], siehe
  /// `AuthRepository.deleteAccount`.
  Future<AccountDeletionOutcome> deleteAccount({bool removeStories = false});

  /// `AuthRepository.signedInEmail`.
  String? signedInEmail();

  /// Ob es das angemeldete Konto noch gibt. Wirft [AuthFailure].
  Future<bool> accountExists();

  /// Setzt den bei der Registrierung gewählten Namen, falls das Profil noch
  /// keinen hat. Wirft [AuthFailure].
  Future<void> claimPendingUsername();

  /// Der Benutzername von [userId], `null` ohne Namen. Wirft [AuthFailure].
  Future<String?> ownUsername(String userId);

  /// Trägt die bei der Registrierung gewählte Stadt ein. Wirft [AuthFailure],
  /// siehe `AuthRepository.claimPendingHomeCity`.
  Future<HomeCityClaim> claimPendingHomeCity();
}
