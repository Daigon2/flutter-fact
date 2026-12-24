import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/repositories/last_standing_store.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag. `bootstrap()` setzt den Supabase-Adapter ein.
final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => unavailableProgressRepository,
);

/// Wer angemeldet ist, `null` für Gäste.
///
/// Eigener Provider statt eines Imports aus `identity` (Regel 10); die
/// App-Komposition verbindet ihn mit der Sitzung.
final progressionAccountProvider = Provider<String?>((ref) => null);

/// Münzstand, XP und Ranglistenpunkte des Kontos im Argument.
///
/// Das Konto ist der Schlüssel und nicht nur eine Abhängigkeit: mit
/// `ref.watch` darauf behielte Riverpod beim Neuladen den vorigen Wert, und B
/// sähe die Münzen von A (E-100). `autoDispose`, damit ein Konto, das
/// zurückkommt, frisch gelesen wird.
///
/// Gäste stehen bei [ProgressSnapshot.zero], ohne Netz (Runde 2: Münzen
/// gibt es erst mit Konto).
final progressProvider = AsyncNotifierProvider.autoDispose
    .family<ProgressNotifier, ProgressSnapshot, String?>(
      ProgressNotifier.new,
      retry: leaveToLoadRecovery,
    );

/// Der letzte bekannte Stand je Konto. Die Komposition setzt den
/// Gerätespeicher ein.
final lastStandingStoreProvider = Provider<LastStandingStore>(
  (ref) => InMemoryLastStandingStore(),
);

/// Der Stand, wie die Oberfläche ihn zeigen darf: vom Server, sonst der letzte
/// bekannte vom Gerät, sonst `null` für „unbekannt“ (P117, E-330).
///
/// `null` heißt nicht 0. Wer eine Zahl zeigt, zeigt dann einen Strich. Ein
/// Gast steht wirklich bei 0.
final knownProgressProvider = Provider<ProgressSnapshot?>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  final ProgressSnapshot? current = ref.watch(progressProvider(account)).value;
  return current ??
      (account == null
          ? ProgressSnapshot.zero
          : ref.watch(lastStandingStoreProvider).readProgress(account));
});

/// Ob der gezeigte Stand gerade nicht vom Server bestätigt ist, weil das Laden
/// scheiterte. Während des ersten Ladens `false`.
final progressLoadFailedProvider = Provider<bool>(
  (ref) => ref
      .watch(progressProvider(ref.watch(progressionAccountProvider)))
      .hasError,
);

/// Das Level zu [knownProgressProvider], `null` wenn unbekannt.
final knownLevelProvider = Provider<LevelInfo?>(
  (ref) => switch (ref.watch(knownProgressProvider)?.xp) {
    null => null,
    final int xp => levelForXp(xp),
  },
);

/// Hält den Stand und übernimmt die Antwort eines Sammelns.
class ProgressNotifier extends AsyncNotifier<ProgressSnapshot> {
  /// [account] ist `null` für Gäste.
  ProgressNotifier(this.account);

  /// Wessen Stand das ist.
  final String? account;

  /// Ein Zeichen für den heutigen Stand, das mit jedem neuen wechselt. Wer eine
  /// Buchung abschickt, holt es vorher und gibt es bei [applyServerTotals] mit.
  Object get standing => _standing;
  Object _standing = Object();

  /// Die letzte Buchung, die während des Lesens ankam.
  ProgressSnapshot? _bookedMeanwhile;

  @override
  Future<ProgressSnapshot> build() async {
    final String? account = this.account;
    if (account == null) {
      return ProgressSnapshot.zero;
    }
    _standing = Object();
    _bookedMeanwhile = null;
    // Vielleicht wurde inzwischen am zweiten Gerät gesammelt (E-680).
    refreshAfterAbsence(ref);
    final ProgressSnapshot progress = await loadWithRecovery(
      ref,
      () => ref.watch(progressRepositoryProvider).read(account),
    );
    // Gelesen wurde vielleicht vor der Buchung, also gilt sie (E-631).
    if (_bookedMeanwhile case final ProgressSnapshot booked) {
      return booked;
    }
    _remember(progress);
    return progress;
  }

  /// Hält [progress] für einen Start ohne Netz fest (P117, E-330).
  ///
  /// Nur solange das Konto noch angemeldet ist: eine Antwort, die nach dem
  /// Abmelden kommt, schriebe sonst zurück, was `wipeAccountData` eben
  /// gelöscht hat.
  void _remember(ProgressSnapshot progress) {
    final String? account = this.account;
    if (account == null ||
        !ref.mounted ||
        ref.read(progressionAccountProvider) != account) {
      return;
    }
    reportDetached(
      ref.read(lastStandingStoreProvider).writeProgress(account, progress),
      origin: 'progression.last_progress',
    );
  }

  /// Übernimmt, was der Server nach einer Buchung meldet.
  ///
  /// Die Zahlen kommen aus derselben Transaktion wie die Buchung und sind
  /// damit genauer als ein erneutes Lesen der Views.
  ///
  /// [sentAt] ist [standing] vom Abschicken. Hat sich der Stand seitdem
  /// geändert, kann diese Antwort die ältere von zweien sein, dann wird neu
  /// gelesen statt übernommen (E-631).
  void applyServerTotals({
    required int coinBalance,
    required int xp,
    required int score,
    Object? sentAt,
  }) {
    if (sentAt != null && sentAt != _standing) {
      ref.invalidateSelf();
      return;
    }
    _set(ProgressSnapshot(coinBalance: coinBalance, xp: xp, score: score));
  }

  /// Übernimmt das Guthaben nach einem Kauf im Kiosk (P44b), XP und Punkte
  /// bleiben. Ohne bekannten Stand wird neu gelesen.
  void applyCoinBalance(int coinBalance) {
    final ProgressSnapshot? current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    _set(
      ProgressSnapshot(
        coinBalance: coinBalance,
        xp: current.xp,
        score: current.score,
      ),
    );
  }

  void _set(ProgressSnapshot progress) {
    _standing = Object();
    _bookedMeanwhile = progress;
    state = AsyncData<ProgressSnapshot>(progress);
    _remember(progress);
  }
}
