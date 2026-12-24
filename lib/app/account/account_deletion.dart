import 'dart:async';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob die App das Löschen überhaupt anbieten darf (P79).
///
/// **Der eine Schalter**, an seit dem 24.12.2026. Er darf vor dem Server an
/// sein: die App fragt ihn erst, und solange die Function fehlt oder nicht
/// eingerichtet ist, bleibt es beim Weg per E-Mail (D10), siehe
/// [inAppAccountDeletionProvider].
const bool inAppAccountDeletionLive = true;

/// [inAppAccountDeletionLive] als Provider, damit Tests ihn umlegen können.
final Provider<bool> inAppAccountDeletionSwitchProvider = Provider<bool>(
  (ref) => inAppAccountDeletionLive,
);

/// Ob der Server gerade sagt, dass er Konten löschen kann. Ein Ja gilt, bis
/// jemand anderes angemeldet ist, ein Nein wird beim nächsten Öffnen des
/// Profils neu gefragt.
final accountDeletionReadyProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  if (ref.watch(authSessionProvider.select((session) => session.userId)) ==
      null) {
    return false;
  }
  final bool ready = await ref.watch(authRepositoryProvider).canDeleteAccount();
  if (ready) {
    ref.keepAlive();
  }
  return ready;
});

/// Ob „Konto löschen“ in der App den Server ruft (P79) oder per E-Mail
/// beantragt wird (P73). Solange der Server nicht geantwortet hat, gilt die
/// E-Mail: sie stimmt immer.
final inAppAccountDeletionProvider = Provider.autoDispose<bool>(
  (ref) =>
      ref.watch(inAppAccountDeletionSwitchProvider) &&
      (ref.watch(accountDeletionReadyProvider).value ?? false),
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

  /// Das Konto ist endgültig zu und am Gerät ist alles weg. Den Rest löscht
  /// der Server von selbst (P79).
  closed,

  /// Wie [closed], aber am Gerät ließ sich nicht alles entfernen. Die Merkung
  /// bleibt, der nächste Start räumt weiter auf.
  leftoversOnDevice,

  /// Das Konto besteht nachweislich noch.
  notDeleted,

  /// Der Server war schon vorher nicht zu erreichen, es ging nichts hinaus.
  offline,

  /// Das Konto hat noch eine Redaktionsrolle und muss sie erst abgeben.
  hasRole,

  /// Der Auftrag ging hinaus, die Antwort fehlt, und nachfragen ging nicht.
  unknown,
}

/// Konto löschen, P14 und P79. Ablauf und Fehlerbild stehen in
/// `docs/rebuild/p14-konto-loeschen.md`, Abschnitt 5. Seit P79 schließt der
/// Server das Konto zuerst und leert es danach: ein Profil, das er nicht mehr
/// zeigt, heißt „geschlossen“, nicht schon „gelöscht“.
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

  /// Wie lange ein Auftrag ohne Antwort noch ankommen kann. Bis dahin beweist
  /// ein Konto, das es noch gibt, nichts. Danach fragt die App von selbst.
  static const Duration mayStillArrive = Duration(minutes: 1);

  Timer? _onItsWay;

  @override
  AccountDeletionStatus build() {
    ref.onDispose(() => _onItsWay?.cancel());
    return AccountDeletionStatus.idle;
  }

  /// Die Meldung ist gelesen.
  void acknowledge() {
    if (state != AccountDeletionStatus.running) {
      state = AccountDeletionStatus.idle;
    }
  }

  /// Meldet das angemeldete Konto mit [password] neu an, denn der Server löscht
  /// nur nach einer Anmeldung der letzten zehn Minuten. Liefert den Schlüssel
  /// der Meldung, oder `null`, wenn es weitergehen kann.
  ///
  /// Das Passwort geht nur an den Anmeldedienst und bleibt nirgends liegen.
  Future<String?> confirmPassword(String password) async {
    final AuthRepository auth = ref.read(authRepositoryProvider);
    try {
      await auth.signInWithPassword(
        email: auth.signedInEmail() ?? '',
        password: password,
      );
      return null;
    } on AuthAccountClosed {
      // Schon geschlossen, etwa von einem anderen Gerät. Dafür verlangt der
      // Server keine frische Anmeldung mehr, und [delete] räumt hier auf.
      return null;
    } on AuthInvalidCredentials {
      return 'profil.deleteWrongPassword';
    } on Object catch (error) {
      return authFailureTextKey(error);
    }
  }

  /// Schickt eine Mail für ein neues Passwort an das angemeldete Konto.
  /// Liefert den Schlüssel der Meldung, oder `null`, wenn sie unterwegs ist.
  Future<String?> requestPasswordReset() async {
    final AuthRepository auth = ref.read(authRepositoryProvider);
    try {
      await auth.requestPasswordReset(email: auth.signedInEmail() ?? '');
      return null;
    } on Object catch (error) {
      return authFailureTextKey(error);
    }
  }

  /// Löscht das angemeldete Konto, mit [removeStories] auch seine
  /// veröffentlichten Geschichten. Die Bestätigung holt der Aufrufer ein.
  ///
  /// Tut nichts, solange [inAppAccountDeletionProvider] aus ist (P73): kein
  /// Aufruf am Profil vorbei soll einen Server erreichen, der es nicht kann.
  Future<void> delete({bool removeStories = false}) async {
    if (!ref.read(inAppAccountDeletionProvider)) return;
    final String? userId = ref.read(authSessionProvider).userId;
    if (userId == null || state == AccountDeletionStatus.running) {
      return;
    }
    state = AccountDeletionStatus.running;
    AccountDeletionStatus outcome = AccountDeletionStatus.unknown;
    try {
      outcome = await _delete(userId, removeStories: removeStories);
    } finally {
      // Auch nach einem unerwarteten Fehler: sonst bliebe die App gesperrt.
      if (ref.mounted) {
        state = outcome;
      }
    }
  }

  Future<AccountDeletionStatus> _delete(
    String userId, {
    required bool removeStories,
  }) async {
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
    final AccountDeletionOutcome outcome;
    try {
      outcome = await auth.deleteAccount(removeStories: removeStories);
    } on AuthAccountHasRole {
      await marker.clear();
      return AccountDeletionStatus.hasRole;
    } on Object catch (error) {
      // Eine Absage sagt, dass dieser Auftrag nichts getan hat, über einen
      // früheren sagt sie nichts. Ohne Antwort kann er noch ankommen.
      final bool isRefusal = error is AuthRequestRejected && !wasPending;
      if (!isRefusal) {
        _waitForArrival();
      }
      // Nachfragen hilft nur, wenn das Profil vorher da war: sonst sagt sein
      // Fehlen nichts über den Login.
      return hadProfile ? _ask(userId) : AccountDeletionStatus.unknown;
    }
    return _finish(userId, outcome);
  }

  void _waitForArrival() {
    _onItsWay?.cancel();
    _onItsWay = Timer(
      mayStillArrive,
      () => reportDetached(
        settlePending(),
        origin: 'app.account.deletion_follow_up',
      ),
    );
  }

  Future<AccountDeletionStatus> _ask(String userId) async {
    final bool exists;
    try {
      exists = await ref.read(authRepositoryProvider).accountExists();
    } on Object {
      return AccountDeletionStatus.unknown;
    }
    if (!exists) {
      return _finish(userId, AccountDeletionOutcome.closed);
    }
    if (_onItsWay?.isActive ?? false) {
      return AccountDeletionStatus.unknown;
    }
    await ref.read(accountDeletionMarkerProvider).clear();
    return AccountDeletionStatus.notDeleted;
  }

  /// Das Konto ist zu oder weg: abmelden, dann am Gerät aufräumen. In dieser
  /// Reihenfolge, damit kein laufender Abgleich nach dem Aufräumen noch einmal
  /// in die Sammlung des Kontos schreibt.
  Future<AccountDeletionStatus> _finish(
    String userId,
    AccountDeletionOutcome outcome,
  ) async {
    _onItsWay?.cancel();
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
      try {
        await purgeAccountData(ref, userId);
      } on Object catch (error, stackTrace) {
        reportDetached(
          Future<void>.error(error, stackTrace),
          origin: 'app.account.deletion_purge',
        );
        return AccountDeletionStatus.leftoversOnDevice;
      }
    }
    return switch (outcome) {
      AccountDeletionOutcome.deleted => AccountDeletionStatus.deleted,
      AccountDeletionOutcome.closed => AccountDeletionStatus.closed,
    };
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
      if (_onItsWay?.isActive ?? false) {
        return;
      }
      await marker.clear();
      state = AccountDeletionStatus.notDeleted;
      return;
    }
    // Das Profil fehlt, ob auch der Login weg ist, bestätigt nur der Server.
    // Wiederholen ist harmlos.
    final AccountDeletionOutcome deletion;
    try {
      deletion = await ref.read(authRepositoryProvider).deleteAccount();
    } on Object {
      return;
    }
    if (!ref.mounted || state == AccountDeletionStatus.running) {
      return;
    }
    state = AccountDeletionStatus.running;
    AccountDeletionStatus outcome = AccountDeletionStatus.unknown;
    try {
      outcome = await _finish(pending, deletion);
    } finally {
      if (ref.mounted) {
        state = outcome;
      }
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
