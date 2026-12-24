import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/session_claim.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Versuch, den Benutzernamen nachzutragen, ist gescheitert. Der nächste
/// folgt mit der Verbindung oder dem nächsten Start.
const String usernameClaimFailedEvent = 'identity.username.claim_failed';

/// Trägt den Benutzernamen aus der Registrierung nach, sobald jemand
/// angemeldet ist (P121, E-555). Die App-Wurzel hält den Provider wach.
///
/// Bis dahin hing das am Anmeldeknopf. Wer nach dem Bestätigen zuerst sein
/// Passwort zurücksetzte, kam ohne diesen Knopf hinein und stand ohne den
/// Namen da, den er gewählt hatte. An der Sitzung zählt jeder Weg hinein.
final Provider<void> usernameClaimProvider = Provider<void>((ref) {
  claimForEachSession(
    ref,
    token: usernameClaimProvider,
    failedEvent: usernameClaimFailedEvent,
    claim: (String userId) async {
      // Die Registrierung mit sofortiger Sitzung schreibt ihn gerade selbst und
      // sagt, wenn er vergeben ist.
      final bool isSigningUp =
          ref.exists(signupProvider) && ref.read(signupProvider).isLoading;
      if (isSigningUp ||
          ref.read(lastUsernameStoreProvider).read(userId) != null) {
        return;
      }
      await ref.read(authRepositoryProvider).claimPendingUsername();
      if (ref.mounted) {
        ref.invalidate(ownUsernameProvider(userId));
      }
    },
  );
});
