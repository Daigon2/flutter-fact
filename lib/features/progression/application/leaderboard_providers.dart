import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag. `bootstrap()` setzt den Supabase-Adapter ein.
final leaderboardRepositoryProvider = Provider<LeaderboardRepository>(
  (ref) => unavailableLeaderboardRepository,
);

/// Wie viele Plätze die Liste zeigt, `LIMIT 10` der PWA
/// (`supabase-schema.sql`, `get_leaderboard`).
const int leaderboardSize = 10;

/// Welche Liste für welches Konto: der Schlüssel aller Stände der Rangliste.
typedef LeaderboardKey = ({String account, LeaderboardFilter filter});

/// Die Auswahl über der Liste, Woche oder Gesamt und die Stadt (P24).
///
/// Vorgabe wie in der PWA: Woche, global. Sie gilt, solange die Rangliste
/// offen ist, und ist kein Kontostand: die Listen selbst hängen am Konto.
final leaderboardFilterProvider =
    NotifierProvider.autoDispose<LeaderboardFilterNotifier, LeaderboardFilter>(
      LeaderboardFilterNotifier.new,
    );

/// Hält die Auswahl.
class LeaderboardFilterNotifier extends Notifier<LeaderboardFilter> {
  @override
  LeaderboardFilter build() => LeaderboardFilter.initial;

  /// Woche oder Gesamt.
  void selectPeriod(RankingPeriod period) => state = state.withPeriod(period);

  /// Eine Stadt, `null` für global.
  void selectCity(CityId? city) => state = state.withCity(city);
}

/// Die ersten Plätze einer Liste, geladen für das Konto im Schlüssel.
///
/// Die Liste ist für alle gleich. Das Konto ist trotzdem Teil des Schlüssels:
/// ein anderes Konto hat damit einen eigenen, leeren Stand. Mit `ref.watch`
/// auf das Konto behielte Riverpod beim Neuladen den vorigen Wert (E-100).
final leaderboardProvider = FutureProvider.autoDispose
    .family<List<RankedPlayer>, LeaderboardKey>((ref, key) {
      _reloadOnNewScore(ref, key.account);
      return loadWithRecovery(
        ref,
        () => ref
            .watch(leaderboardRepositoryProvider)
            .top(filter: key.filter, limit: leaderboardSize),
      );
    }, retry: leaveToLoadRecovery);

/// Der eigene Eintrag in einer Liste, `null`, wenn das Konto dort keinen
/// Platz hat.
final ownRankedPlayerProvider = FutureProvider.autoDispose
    .family<RankedPlayer?, LeaderboardKey>((ref, key) {
      _reloadOnNewScore(ref, key.account);
      return loadWithRecovery(
        ref,
        () => ref
            .watch(leaderboardRepositoryProvider)
            .own(key.account, filter: key.filter),
      );
    }, retry: leaveToLoadRecovery);

/// Der eigene Platz für die Pille im Reisebuch: global, diese Woche, wie
/// `getMyRank('global', 'weekly')` der PWA.
///
/// `null` für Gäste, beim Laden, ohne Netz und ohne Punkte in dieser Woche.
final ownRankProvider = Provider.autoDispose<int?>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return null;
  }
  final RankedPlayer? own = ref
      .watch(
        ownRankedPlayerProvider((
          account: account,
          filter: LeaderboardFilter.globalWeek,
        )),
      )
      .valueIfCurrent;
  return own != null && own.score > 0 ? own.rank : null;
});

/// Der frische Eintrag zu einer öffentlichen Kennung, für die Spielerkarte.
final playerCardProvider = FutureProvider.autoDispose
    .family<RankedPlayer?, String>(
      (ref, handle) => loadWithRecovery(
        ref,
        () => ref.watch(leaderboardRepositoryProvider).card(handle),
      ),
      retry: leaveToLoadRecovery,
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
