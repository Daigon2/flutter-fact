import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abmelden über den Knopf im Profil, `handleSignOut` in `app.jsx:1010-1015`,
/// P40.
///
/// Der Zustand sagt nur, ob der Vorgang läuft (Knopf gesperrt). Navigieren
/// tut der Aufrufer (Regel 12); die Weiche schickt nach dem Abmelden ohnehin
/// auf den Startbildschirm, weil die Erstlauf-Merkung fehlt.
///
/// **Was hier nicht passiert: das Löschen der Kontodaten am Gerät.** Das hängt
/// am Wechsel der Sitzung (`lib/app/account/account_data_wipe.dart`), damit es
/// auch greift, wenn der Server die Sitzung beendet (`SIGNED_OUT`,
/// `app.jsx:567-568`) und nicht nur nach diesem Knopf.
final signOutProvider = NotifierProvider<SignOutNotifier, bool>(
  SignOutNotifier.new,
);

/// Besitzer des Abmeldevorgangs.
class SignOutNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Meldet ab und vergisst die Erstlauf-Merkung.
  ///
  /// Die Merkung zuerst: solange noch jemand angemeldet ist, ändert das an
  /// der Weiche nichts, und das Abmelden danach führt in **einem** Schritt
  /// auf den Startbildschirm. Andersherum stünde für einen Frame die Karte
  /// eines Gastes da.
  Future<void> signOut() async {
    if (state) {
      return;
    }
    state = true;
    try {
      await ref.read(firstLaunchProvider.notifier).forget();
      // Vor dem Abmelden: daran erkennt `account_data_wipe.dart`, dass hier
      // jemand gehen will und nicht der Server die Sitzung beendet hat.
      await ref.read(signedInAccountStoreProvider).clear();
      await ref.read(authRepositoryProvider).signOut();
    } finally {
      if (ref.mounted) {
        state = false;
      }
    }
  }
}
