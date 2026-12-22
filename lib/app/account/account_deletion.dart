import 'dart:async';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob „Konto löschen“ in der App den Server ruft (P14) oder per E-Mail
/// beantragt wird (P73).
///
/// **Der eine Schalter für den Rückweg.** Dairen (D10, 21.12.2026): die
/// Migration `20261216120000_delete_account.sql` geht so nicht live (seit P91
/// ist sie leer, der Server hat `delete_my_account` nicht), und bis
/// der neue Löschweg läuft, darf die App das Löschen nicht als betriebsbereit
/// zeigen. Steht der neue Weg, wird hier `true` gesetzt; Profil und
/// [AccountDeletionNotifier] lesen nur [inAppAccountDeletionProvider]. Der
/// Test `der Standard ist aus, solange D10 offen ist` in
/// `test/app/account/account_deletion_test.dart` fällt dann absichtlich und
/// wird mit umgestellt.
const bool inAppAccountDeletionLive = false;

/// [inAppAccountDeletionLive] als Provider, damit Tests den P14-Weg
/// weiter prüfen können, solange er in der App nicht erreichbar ist.
final Provider<bool> inAppAccountDeletionProvider = Provider<bool>(
  (ref) => inAppAccountDeletionLive,
);

/// Wo das Löschen des Kontos steht. Alles außer [idle] zeigt
/// `AccountDeletionOverlay` über der App.
enum AccountDeletionStatus {
  /// Nichts zu zeigen.
  idle,

  /// Läuft.
  running,

  /// Konto und Daten am Gerät sind weg, niemand ist mehr angemeldet.
  deleted,

  /// Das Konto besteht nachweislich noch.
  notDeleted,

  /// Der Server war schon vorher nicht zu erreichen, es ging nichts hinaus.
  offline,

  /// Das Konto hat noch eine Redaktionsrolle und muss sie erst abgeben.
  hasRole,

  /// Der Auftrag ging hinaus, die Antwort fehlt, und nachfragen ging nicht.
  unknown,
}

/// Konto löschen, P14. Ablauf und Fehlerbild stehen in
/// `docs/rebuild/p14-konto-loeschen.md`, Abschnitt 5.
///
/// Behauptet weder Erfolg noch Fehlschlag, ohne es zu wissen: nach jeder
/// unklaren Antwort fragt er den Server, ob es das Konto noch gibt.
final accountDeletionProvider =
    NotifierProvider<AccountDeletionNotifier, AccountDeletionStatus>(
      AccountDeletionNotifier.new,
    );

/// Besitzer des Vorgangs „Konto löschen“.
class AccountDeletionNotifier extends Notifier<AccountDeletionStatus> {
  /// Wie lange das Abmelden nach dem Löschen höchstens aufhält. Am Gerät ist
  /// die Sitzung sofort weg, gewartet wird nur auf den Widerruf beim Server.
  static const Duration signOutLimit = Duration(seconds: 4);

  @override
  AccountDeletionStatus build() => AccountDeletionStatus.idle;

  /// Die Meldung ist gelesen.
  void acknowledge() {
    if (state != AccountDeletionStatus.running) {
      state = AccountDeletionStatus.idle;
    }
  }

  /// Löscht das angemeldete Konto. Die Bestätigung holt der Aufrufer ein.
  ///
  /// Tut nichts, solange [inAppAccountDeletionProvider] aus ist (P73): kein
  /// Aufruf am Profil vorbei soll den alten Server-Weg erreichen.
  Future<void> delete() async {
    if (!ref.read(inAppAccountDeletionProvider)) return;
    final String? userId = ref.read(authSessionProvider).userId;
    if (userId == null || state == AccountDeletionStatus.running) {
      return;
    }
    state = AccountDeletionStatus.running;
    final AccountDeletionStatus outcome = await _delete(userId);
    if (ref.mounted) {
      state = outcome;
    }
  }

  Future<AccountDeletionStatus> _delete(String userId) async {
    final AuthRepository auth = ref.read(authRepositoryProvider);
    final AccountDeletionMarker marker = ref.read(
      accountDeletionMarkerProvider,
    );
    // Ein früherer Versuch ging hinaus, und sein Ausgang ist offen. Dann
    // beweist auch eine fehlende Antwort von jetzt nicht, dass das Konto noch
    // besteht.
    final bool wasPending = marker.read() == userId;
    // Erst fragen, dann löschen: ohne Netz geht so gar nichts hinaus, und wir
    // können sagen, dass nichts gelöscht ist.
    final bool hadProfile;
    try {
      hadProfile = await auth.accountExists();
    } on AuthBackendUnavailable {
      return wasPending
          ? AccountDeletionStatus.unknown
          : AccountDeletionStatus.offline;
    } on Object {
      return wasPending
          ? AccountDeletionStatus.unknown
          : AccountDeletionStatus.notDeleted;
    }

    await marker.write(userId);
    try {
      await auth.deleteAccount();
    } on AuthAccountHasRole {
      await marker.clear();
      return AccountDeletionStatus.hasRole;
    } on Object {
      // Auch eine Absage kann von einem Server unterwegs stammen, der nicht
      // weiß, was die Datenbank getan hat. Nachfragen hilft nur, wenn das
      // Profil vorher da war: sonst sagt sein Fehlen nichts über den Login.
      return hadProfile ? _ask(userId) : AccountDeletionStatus.unknown;
    }
    return _finish(userId);
  }

  Future<AccountDeletionStatus> _ask(String userId) async {
    final bool exists;
    try {
      exists = await ref.read(authRepositoryProvider).accountExists();
    } on Object {
      return AccountDeletionStatus.unknown;
    }
    if (!exists) {
      return _finish(userId);
    }
    await ref.read(accountDeletionMarkerProvider).clear();
    return AccountDeletionStatus.notDeleted;
  }

  /// Das Konto ist weg: abmelden, dann am Gerät aufräumen. In dieser
  /// Reihenfolge, damit kein laufender Abgleich nach dem Aufräumen noch einmal
  /// in die Sammlung des Kontos schreibt.
  Future<AccountDeletionStatus> _finish(String userId) async {
    // Fehlt die Merkung, weil das Konto auf einem anderen Gerät gelöscht wurde,
    // hielte der Wächter das hier für ein gewöhnliches Abmelden und hübe
    // unbestätigte Funde auf.
    await ref.read(accountDeletionMarkerProvider).write(userId);
    if (ref.read(authSessionProvider).userId == userId) {
      await ref
          .read(signOutProvider.notifier)
          .signOut()
          .timeout(signOutLimit, onTimeout: () {});
    }
    if (ref.mounted) {
      await purgeAccountData(ref, userId);
    }
    return AccountDeletionStatus.deleted;
  }

  /// Bringt ein Löschen zu Ende, dessen Ausgang offen blieb.
  ///
  /// Ist das Konto nicht mehr angemeldet, wird aufgeräumt, ohne zu fragen:
  /// fragen kann nur das Konto selbst, und sein Besitzer hat dem Verlust
  /// zugestimmt.
  Future<void> settlePending() async {
    final AccountDeletionMarker marker = ref.read(
      accountDeletionMarkerProvider,
    );
    final String? pending = marker.read();
    if (pending == null || state == AccountDeletionStatus.running) {
      return;
    }
    if (ref.read(authSessionProvider).userId != pending) {
      await purgeAccountData(ref, pending);
      return;
    }
    final bool exists;
    try {
      exists = await ref.read(authRepositoryProvider).accountExists();
    } on Object {
      // Bleibt gemerkt, der nächste Anlass fragt wieder.
      return;
    }
    // Inzwischen kann ein neuer Versuch laufen, dem gehört die Merkung.
    if (!ref.mounted || state == AccountDeletionStatus.running) {
      return;
    }
    if (exists) {
      await marker.clear();
      state = AccountDeletionStatus.notDeleted;
      return;
    }
    // Das Profil fehlt, ob auch der Login weg ist, bestätigt nur der Server.
    // Wiederholen ist harmlos.
    try {
      await ref.read(authRepositoryProvider).deleteAccount();
    } on Object {
      return;
    }
    if (!ref.mounted || state == AccountDeletionStatus.running) {
      return;
    }
    state = AccountDeletionStatus.running;
    final AccountDeletionStatus outcome = await _finish(pending);
    if (ref.mounted) {
      state = outcome;
    }
  }
}

/// Fragt nach einem offenen Löschen beim Start und jedes Mal, wenn die App
/// nach vorn kommt. Die App-Wurzel hält den Provider wach.
final accountDeletionFollowUpProvider = Provider<void>((ref) {
  void settle() => reportDetached(
    ref.read(accountDeletionProvider.notifier).settlePending(),
    origin: 'app.account.deletion_follow_up',
  );
  ref.listen<bool>(appForegroundProvider, (bool? _, bool inForeground) {
    if (inForeground) {
      settle();
    }
  });
  // Erst nach dem Aufbau: `settlePending` darf Zustand ändern.
  unawaited(
    Future<void>.microtask(() {
      if (ref.mounted) {
        settle();
      }
    }),
  );
});
