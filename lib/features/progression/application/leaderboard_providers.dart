import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag. `bootstrap()` setzt den Supabase-Adapter ein.
final leaderboardRepositoryProvider = Provider<LeaderboardRepository>(
  (ref) => unavailableLeaderboardRepository,
);

/// Wie viele Plätze die Liste zeigt, `LIMIT 10` der PWA
/// (`supabase-schema.sql`, `get_leaderboard`).
const int leaderboardSize = 10;

/// Die ersten Plätze, geladen für das Konto im Argument.
///
/// Die Liste ist für alle gleich. Das Konto ist trotzdem der Schlüssel: ein
/// anderes Konto hat damit einen eigenen, leeren Stand. Mit `ref.watch` auf
/// das Konto behielte Riverpod beim Neuladen den vorigen Wert.
final leaderboardProvider = FutureProvider.autoDispose
    .family<List<RankedPlayer>, String>((ref, account) {
      _reloadOnNewScore(ref, account);
      return ref
          .watch(leaderboardRepositoryProvider)
          .top(limit: leaderboardSize);
    });

/// Der eigene Eintrag des Kontos im Argument, `null`, wenn es nicht gelistet
/// ist.
final ownRankedPlayerProvider = FutureProvider.autoDispose
    .family<RankedPlayer?, String>((ref, account) {
      _reloadOnNewScore(ref, account);
      return ref.watch(leaderboardRepositoryProvider).own(account);
    });

/// Der eigene Platz für die Pille im Reisebuch.
///
/// `null` für Gäste, beim Laden, ohne Netz und ohne Punkte: der Server setzt
/// ein Konto ohne Punkte mit allen anderen auf denselben Platz, zum Start
/// also auf Platz 1.
final ownRankProvider = Provider.autoDispose<int?>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return null;
  }
  final RankedPlayer? own = ref
      .watch(ownRankedPlayerProvider(account))
      .valueIfCurrent;
  return own != null && own.score > 0 ? own.rank : null;
});

/// Der frische Eintrag zu einer öffentlichen Kennung, für die Spielerkarte.
final playerCardProvider = FutureProvider.autoDispose
    .family<RankedPlayer?, String>(
      (ref, handle) => ref.watch(leaderboardRepositoryProvider).card(handle),
    );

/// Der Wert, aber nicht der von vor einem gescheiterten Neuladen.
///
/// `value` behält ihn in diesem Fall. Wer sich eben ausgeblendet hat (P10b),
/// sähe ohne Netz sonst weiter seinen alten Platz.
extension CurrentValue<T> on AsyncValue<T> {
  /// `null` beim ersten Laden und nach einem Fehler.
  T? get valueIfCurrent => hasError ? null : value;
}

/// Lädt neu, wenn sich der eigene Punktestand ändert, etwa nach dem Sammeln.
/// Das erste Laden des Stands zählt nicht als Änderung.
void _reloadOnNewScore(Ref ref, String account) {
  ref.listen<int?>(
    progressProvider(account).select((progress) => progress.value?.score),
    (int? before, int? after) {
      if (before != null && after != null) {
        ref.invalidateSelf();
      }
    },
  );
}
