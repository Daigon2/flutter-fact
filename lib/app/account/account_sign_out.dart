import 'dart:async';

import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abmelden aus dem Profil, mit einem letzten Abgleich der Sammlung, P40, und
/// dem Abschied aus einer Runde mit Freunden, P126.
///
/// Fakten, die in einem Funkloch gesammelt wurden, liegen nur am Gerät, bis
/// der Abgleich sie nachträgt, und der läuft sonst erst beim nächsten Start.
/// Deshalb ein Versuch vor dem Abmelden. Schlägt er fehl, bleiben die
/// unbestätigten Funde für das nächste Anmelden liegen
/// (`account_data_wipe.dart`), wie es der Dialog verspricht
/// (`profil.signOutConfirmBody`).
///
/// Der Zustand sagt, ob der Vorgang läuft.
final accountSignOutProvider = NotifierProvider<AccountSignOutNotifier, bool>(
  AccountSignOutNotifier.new,
);

/// Besitzer des Vorgangs „Abmelden aus dem Profil“.
class AccountSignOutNotifier extends Notifier<bool> {
  /// Wie lange der letzte Abgleich das Abmelden höchstens aufhält.
  static const Duration syncLimit = Duration(seconds: 4);

  @override
  bool build() => false;

  /// Gleicht ab, so gut es geht, und meldet dann ab.
  Future<void> signOut() async {
    if (state) {
      return;
    }
    state = true;
    try {
      await Future.wait(<Future<void>>[_leaveRound(), _syncOnce()]);
      await ref.read(signOutProvider.notifier).signOut();
    } finally {
      if (ref.mounted) {
        state = false;
      }
    }
  }

  /// Wer sich abmeldet, spielt nicht weiter mit (P126). Ohne Netz bleibt der
  /// Platz in der Runde stehen; was am Gerät noch wartet, löscht
  /// `account_data_wipe.dart`.
  Future<void> _leaveRound() async {
    if (!ref.read(roundIsActiveProvider)) {
      return;
    }
    try {
      await ref
          .read(roundActionsProvider.notifier)
          .perform(const LeaveRound())
          .timeout(syncLimit);
    } on RallyFailure {
      // Kein Netz, oder die Runde ist inzwischen vorbei.
    } on TimeoutException {
      // Wie beim Abgleich.
    }
  }

  /// Ein Fehlschlag hält das Abmelden nicht auf: wer sich abmelden will,
  /// muss das auch ohne Netz können.
  Future<void> _syncOnce() async {
    try {
      await ref.refresh(collectionSyncProvider.future).timeout(syncLimit);
    } on Object {
      // Kein Netz oder Zeitlimit. Der Abgleich meldet seine Fehler selbst.
    }
  }
}
