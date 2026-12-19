import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/level.dart';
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
    .family<ProgressNotifier, ProgressSnapshot, String?>(ProgressNotifier.new);

/// Der Stand, den die Karte anzeigt: bis zur ersten Antwort und bei einem
/// Fehler der zuletzt bekannte, sonst 0. Eine Münzpille, die flackert oder
/// einen Fehler zeigt, hilft niemandem.
final shownProgressProvider = Provider<ProgressSnapshot>(
  (ref) =>
      ref
          .watch(progressProvider(ref.watch(progressionAccountProvider)))
          .value ??
      ProgressSnapshot.zero,
);

/// Das Level zum angezeigten Stand.
final shownLevelProvider = Provider<LevelInfo>(
  (ref) => levelForXp(ref.watch(shownProgressProvider).xp),
);

/// Hält den Stand und übernimmt die Antwort eines Sammelns.
class ProgressNotifier extends AsyncNotifier<ProgressSnapshot> {
  /// [account] ist `null` für Gäste.
  ProgressNotifier(this.account);

  /// Wessen Stand das ist.
  final String? account;

  @override
  Future<ProgressSnapshot> build() async {
    final String? account = this.account;
    if (account == null) {
      return ProgressSnapshot.zero;
    }
    return ref.watch(progressRepositoryProvider).read(account);
  }

  /// Übernimmt, was der Server nach einer Buchung meldet.
  ///
  /// Die Zahlen kommen aus derselben Transaktion wie die Buchung und sind
  /// damit genauer als ein erneutes Lesen der Views.
  void applyServerTotals({
    required int coinBalance,
    required int xp,
    required int score,
  }) {
    state = AsyncData<ProgressSnapshot>(
      ProgressSnapshot(coinBalance: coinBalance, xp: xp, score: score),
    );
  }

  /// Übernimmt das Guthaben nach einem Kauf im Kiosk (P44b), XP und Punkte
  /// bleiben. Ohne bekannten Stand wird neu gelesen.
  void applyCoinBalance(int coinBalance) {
    final ProgressSnapshot? current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData<ProgressSnapshot>(
      ProgressSnapshot(
        coinBalance: coinBalance,
        xp: current.xp,
        score: current.score,
      ),
    );
  }
}
