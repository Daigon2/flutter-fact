/// Der einmalige Hinweis auf den Kiosk (P131e), `app.jsx:318-324`.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_nudge_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab so vielen Coins, wie in der Quelle.
const int kioskNudgeCoins = 100;

/// Merkzettel. `bootstrap()` setzt den Gerätespeicher ein.
final Provider<KioskNudgeStore> kioskNudgeStoreProvider =
    Provider<KioskNudgeStore>((ref) => InMemoryKioskNudgeStore());

/// Ob der Hinweis ansteht. Wo und wann er zu sehen ist, entscheidet die Karte.
final NotifierProvider<KioskNudgeNotifier, bool> kioskNudgeProvider =
    NotifierProvider<KioskNudgeNotifier, bool>(KioskNudgeNotifier.new);

/// Besitzer von [kioskNudgeProvider].
class KioskNudgeNotifier extends Notifier<bool> {
  /// Das Konto, dem der Hinweis gerade gezeigt wird. Er bleibt stehen, auch
  /// wenn sich die Coins ändern, bis ihn jemand schließt.
  String? _showingTo;

  @override
  bool build() {
    final String? account = ref.watch(progressionAccountProvider);
    // Der Stand vom Server oder der letzte bekannte. Ein Gast hat keine Coins.
    final bool enough = ref.watch(
      knownProgressProvider.select(
        (ProgressSnapshot? progress) =>
            (progress?.coinBalance ?? 0) >= kioskNudgeCoins,
      ),
    );
    if (account == null) {
      return false;
    }
    return _showingTo == account ||
        (enough && !ref.watch(kioskNudgeStoreProvider).wasShown(account));
  }

  /// Der Hinweis ist zu sehen. Ab jetzt kommt er nicht wieder.
  void shown() {
    final String? account = ref.read(progressionAccountProvider);
    if (state && account != null && _showingTo != account) {
      _showingTo = account;
      _remember(account);
    }
  }

  /// Weg damit: geschlossen, oder jemand hat den Kiosk selbst gefunden.
  void dismiss() {
    _showingTo = null;
    final String? account = ref.read(progressionAccountProvider);
    if (account != null) {
      _remember(account);
    }
    state = false;
  }

  void _remember(String account) => reportDetached(
    ref.read(kioskNudgeStoreProvider).markShown(account),
    origin: 'progression.kiosk_nudge',
  );
}
