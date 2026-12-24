import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/signed_in_account_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wer zuletzt angemeldet war. `bootstrap()` setzt den Gerätespeicher ein.
final signedInAccountStoreProvider = Provider<SignedInAccountStore>(
  (ref) => InMemorySignedInAccountStore(),
);

/// Das Konto, dessen Sitzung von außen geendet hat und dessen Besitzer das
/// noch nicht weiß, sonst `null` (P121, E-690).
///
/// Von außen heißt: der Server nimmt den Schlüssel nicht mehr an, etwa weil
/// das Passwort auf einem anderen Gerät geändert wurde. Ohne Netz passiert das
/// nicht: dann meldet Supabase einen Fehler auf dem Strom und behält die
/// Sitzung, siehe `AuthSessionNotifier`.
///
/// Der Router öffnet darauf die Anmeldung, dort steht der Hinweis.
final endedSessionProvider = NotifierProvider<EndedSessionNotifier, String?>(
  EndedSessionNotifier.new,
);

/// Besitzer von [endedSessionProvider].
class EndedSessionNotifier extends Notifier<String?> {
  @override
  String? build() {
    final SignedInAccountStore store = ref.watch(signedInAccountStoreProvider);
    ref.listen(authSessionProvider, (_, AuthSession next) {
      state = _noteOf(store, next);
    });
    return _noteOf(store, ref.read(authSessionProvider));
  }

  String? _noteOf(SignedInAccountStore store, AuthSession session) {
    final String? userId = session.userId;
    if (userId == null) {
      return store.read();
    }
    reportDetached(store.write(userId), origin: 'identity.signed_in_account');
    return null;
  }

  /// Der Hinweis ist gelesen, jemand macht als Gast weiter.
  void dismiss() {
    if (state == null) {
      return;
    }
    state = null;
    reportDetached(
      ref.read(signedInAccountStoreProvider).clear(),
      origin: 'identity.signed_in_account',
    );
  }
}
