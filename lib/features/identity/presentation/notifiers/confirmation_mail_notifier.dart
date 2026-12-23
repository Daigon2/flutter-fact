import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie lange nach einer Bestätigungsmail keine zweite an dieselbe Adresse geht
/// (P117, J112).
///
/// Dieselbe Minute, die GoTrue ab Werk zwischen zwei Mails an ein Konto
/// verlangt. Wer früher fragt, bekommt dort nur `over_email_send_rate_limit`.
const Duration confirmationMailPause = Duration(minutes: 1);

/// Die Uhr der Sperre, für Tests austauschbar.
final confirmationMailClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Wann an welche Adresse zuletzt eine Bestätigungsmail ging.
///
/// **Nicht** `isAutoDispose`: die Sperre soll das Verlassen der Seite
/// überstehen. Sie lebt so lange wie die App. Danach fängt sie der Server ab.
final confirmationMailLockProvider =
    NotifierProvider<ConfirmationMailLock, Map<String, DateTime>>(
      ConfirmationMailLock.new,
    );

/// Siehe [confirmationMailLockProvider].
class ConfirmationMailLock extends Notifier<Map<String, DateTime>> {
  @override
  Map<String, DateTime> build() => const <String, DateTime>{};

  /// Eine Mail an [address] geht gerade raus.
  void start(String address) => state = <String, DateTime>{
    ...state,
    _key(address): ref.read(confirmationMailClockProvider)(),
  };

  /// Es ging doch keine raus.
  void release(String address) =>
      state = <String, DateTime>{...state}..remove(_key(address));

  /// Wie lange [address] noch gesperrt ist, sonst [Duration.zero].
  Duration remaining(String address) {
    final DateTime? since = state[_key(address)];
    if (since == null) {
      return Duration.zero;
    }
    final Duration passed = ref
        .read(confirmationMailClockProvider)()
        .difference(since);
    // Negativ heißt: die Uhr des Handys wurde zurückgestellt. Dann lieber
    // freigeben als jemanden stundenlang aussperren.
    return passed.isNegative || passed >= confirmationMailPause
        ? Duration.zero
        : confirmationMailPause - passed;
  }

  static String _key(String address) => address.trim().toLowerCase();
}

/// „Mail noch einmal senden“. Der Wert ist die Adresse der letzten Mail,
/// `null` heißt: auf dieser Seite noch keine.
final confirmationMailProvider =
    AsyncNotifierProvider<ConfirmationMailNotifier, String?>(
      ConfirmationMailNotifier.new,
      isAutoDispose: true,
    );

/// Siehe [confirmationMailProvider].
class ConfirmationMailNotifier extends AsyncNotifier<String?> {
  @override
  String? build() => null;

  /// Schickt die Bestätigungsmail an [email] noch einmal. `true`, wenn der
  /// Server die Anfrage angenommen hat.
  ///
  /// Das heißt **nicht**, dass es das Konto gibt: GoTrue antwortet bei einer
  /// unbekannten und einer längst bestätigten Adresse genauso.
  Future<bool> resend({required String email}) async {
    final String address = email.trim();
    // Vor dem ersten `await`: danach kann der Notifier entsorgt sein.
    final ConfirmationMailLock lock = ref.read(
      confirmationMailLockProvider.notifier,
    );
    if (state.isLoading || lock.remaining(address) > Duration.zero) {
      return false;
    }
    state = const AsyncLoading<String?>();
    // Schon jetzt: wer mitten im Senden geht und wiederkommt, soll nicht
    // gleich noch einmal senden können.
    lock.start(address);
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.resendConfirmationMail(email: address);
    } catch (error, stackTrace) {
      if (error is! AuthRateLimited) {
        lock.release(address);
      }
      if (ref.mounted) {
        state = AsyncError<String?>(error, stackTrace);
      }
      return false;
    }
    if (ref.mounted) {
      state = AsyncData<String?>(address);
    }
    return true;
  }
}
