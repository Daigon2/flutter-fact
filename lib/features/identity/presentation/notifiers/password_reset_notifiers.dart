import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Vergessen?“ auf der Anmeldung, `screen-auth.jsx:553-571`
/// (`handleForgot`), P74.
///
/// Der Zustand ist die Adresse, an die zuletzt eine Mail ging, oder `null`,
/// solange keine ging. Die Seite zeigt daraus `login.resetSent`.
final passwordResetRequestProvider =
    AsyncNotifierProvider<PasswordResetRequestNotifier, String?>(
      PasswordResetRequestNotifier.new,
      isAutoDispose: true,
    );

/// „Vergessen?“ ohne eingegebene Adresse, `login.errResetNoEmail`
/// (`screen-auth.jsx:555-557`).
final class PasswordResetEmailMissing implements Exception {
  /// Erzeugt die Meldung.
  const PasswordResetEmailMissing();

  @override
  String toString() => 'PasswordResetEmailMissing()';
}

/// Besitzer von [passwordResetRequestProvider].
class PasswordResetRequestNotifier extends AsyncNotifier<String?> {
  @override
  String? build() => null;

  /// Fordert die Mail für [email] an. `true`, wenn sie unterwegs ist.
  ///
  /// Wie die Anmeldung legt jeder Fehlschlag sich in den Zustand, statt zu
  /// werfen; ein zweiter Tipp während des Sendens tut nichts.
  Future<bool> request({required String email}) async {
    if (state.isLoading) {
      return false;
    }
    final String address = email.trim();
    if (address.isEmpty) {
      state = AsyncError<String?>(
        const PasswordResetEmailMissing(),
        StackTrace.current,
      );
      return false;
    }
    state = const AsyncLoading<String?>();
    // Vor dem ersten `await`: danach kann der Notifier entsorgt sein.
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.requestPasswordReset(email: address);
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<String?>(error, stackTrace);
      }
      return false;
    }
    if (!ref.mounted) {
      return false;
    }
    state = AsyncData<String?>(address);
    return true;
  }
}

/// Der letzte Link aus der Rücksetz-Mail, der sich nicht einlösen ließ, P74.
///
/// `null`, solange keiner scheiterte, nachdem ein Link doch noch klappte,
/// oder nachdem die Anmeldung die Meldung verbraucht hat. Die Weiche in
/// `lib/app/routing/app_router.dart` hört darauf und öffnet die Anmeldung,
/// dort steht die Meldung über den Feldern.
///
/// Solange dieser Provider lebt, werden Links eingelöst: er hört auf
/// `AuthRepository.passwordResetLinkFailures`, und das Repository tauscht nur
/// mit Hörer. Der Router hält ihn ab dem Start am Leben.
final passwordResetLinkFailureProvider =
    NotifierProvider<PasswordResetLinkFailureNotifier, AuthFailure?>(
      PasswordResetLinkFailureNotifier.new,
    );

/// Besitzer von [passwordResetLinkFailureProvider].
class PasswordResetLinkFailureNotifier extends Notifier<AuthFailure?> {
  @override
  AuthFailure? build() {
    final repository = ref.watch(authRepositoryProvider);
    final failures = repository.passwordResetLinkFailures().listen((
      AuthFailure failure,
    ) {
      if (ref.mounted) {
        state = failure;
      }
    });
    ref.onDispose(failures.cancel);
    // Ein späterer Link hat geklappt: die alte Meldung stimmt nicht mehr.
    final recoveries = repository.passwordRecoveries().listen((_) {
      if (ref.mounted) {
        state = null;
      }
    });
    ref.onDispose(recoveries.cancel);
    return null;
  }

  /// Der Nutzer hat die Meldung gesehen und handelt: neue Mail, Anmelden oder
  /// Zurück.
  void dismiss() => state = null;
}
