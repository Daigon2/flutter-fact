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
/// App-Komposition verbindet ihn mit der Sitzung. **Er ist auch der
/// Schutz gegen fremde Zahlen nach einem Kontowechsel**: ändert er sich,
/// baut [progressProvider] neu und vergisst den alten Stand.
final progressionAccountProvider = Provider<String?>((ref) => null);

/// Münzstand, XP und Ranglistenpunkte des angemeldeten Kontos.
///
/// Gäste stehen bei [ProgressSnapshot.zero], ohne Netz (Runde 2: Münzen
/// gibt es erst mit Konto).
final progressProvider =
    AsyncNotifierProvider<ProgressNotifier, ProgressSnapshot>(
      ProgressNotifier.new,
    );

/// Der Stand, den die Karte anzeigt: bis zur ersten Antwort und bei einem
/// Fehler der zuletzt bekannte, sonst 0. Eine Münzpille, die flackert oder
/// einen Fehler zeigt, hilft niemandem.
final shownProgressProvider = Provider<ProgressSnapshot>(
  (ref) => ref.watch(progressProvider).value ?? ProgressSnapshot.zero,
);

/// Das Level zum angezeigten Stand.
final shownLevelProvider = Provider<LevelInfo>(
  (ref) => levelForXp(ref.watch(shownProgressProvider).xp),
);

/// Hält den Stand und übernimmt die Antwort eines Sammelns.
class ProgressNotifier extends AsyncNotifier<ProgressSnapshot> {
  @override
  Future<ProgressSnapshot> build() async {
    final String? account = ref.watch(progressionAccountProvider);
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
}
