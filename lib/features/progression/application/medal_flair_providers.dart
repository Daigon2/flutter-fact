import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_seen_store.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Adapter auf die Vitrine. Die Komposition setzt den echten ein.
final showcaseRepositoryProvider = Provider<ShowcaseRepository>(
  (ref) => unavailableShowcaseRepository,
);

/// Der Merkzettel für den Aufstiegs-Hinweis. Die Komposition setzt den
/// Gerätespeicher ein; ohne ihn vergisst die App nach jedem Neustart und
/// beginnt still beim dann gültigen Stand.
final medalSeenStoreProvider = Provider<MedalSeenStore>(
  (ref) => InMemoryMedalSeenStore(),
);

/// Was die Vitrine gerade zeigt.
final class ShowcaseState {
  /// Erzeugt den Zustand.
  const ShowcaseState({
    required this.showcase,
    this.saving = false,
    this.failed = false,
  });

  /// Der Stand des Servers.
  final MedalShowcase showcase;

  /// Ob eine Änderung unterwegs ist. Solange bleibt die Auswahl gesperrt.
  final bool saving;

  /// Ob die letzte Änderung gescheitert ist.
  final bool failed;
}

/// Die Vitrine eines Kontos (P62), je Konto geführt wie die Medaillen
/// (E-100).
final myShowcaseProvider = AsyncNotifierProvider.autoDispose
    .family<ShowcaseNotifier, ShowcaseState, String>(
      ShowcaseNotifier.new,
      retry: leaveToLoadRecovery,
    );

/// Liest die Vitrine und ändert sie über den Server.
class ShowcaseNotifier extends AsyncNotifier<ShowcaseState> {
  /// [account] ist das angemeldete Konto.
  ShowcaseNotifier(this.account);

  /// Wessen Vitrine das ist.
  final String account;

  @override
  Future<ShowcaseState> build() async => ShowcaseState(
    showcase: await loadWithRecovery(
      ref,
      () => ref.watch(showcaseRepositoryProvider).mine(account),
    ),
  );

  /// Stellt [key] hinein oder nimmt es heraus, `toggle` in `ProfShowcase`.
  ///
  /// Ist die Vitrine voll, passiert nichts, wie in der Quelle. Scheitert der
  /// Server, gilt sein neu gelesener Stand und [ShowcaseState.failed] steht.
  /// Die PWA kann nicht scheitern, sie schreibt nur ins Gerät.
  ///
  /// Der Server zählt Vitrine und Ausrüstung mit **einer** Fassung. Nach einem
  /// Kauf im Kiosk ist die hier gemerkte also veraltet, obwohl an der Vitrine
  /// niemand war; dann geht derselbe Wunsch einmal mit der neuen Fassung
  /// (P115). Hat jemand die Vitrine geändert, bleibt es beim Hinweis.
  Future<void> toggle(String key) async {
    final ShowcaseState? now = state.value;
    if (now == null || now.saving || state.hasError) {
      return;
    }
    final bool selected = !now.showcase.contains(key);
    if (selected && !now.showcase.canAdd(key)) {
      return;
    }
    final ShowcaseRepository repository = ref.read(showcaseRepositoryProvider);
    state = AsyncData<ShowcaseState>(
      ShowcaseState(showcase: now.showcase, saving: true),
    );
    try {
      final MedalShowcase next = await _select(
        repository,
        now.showcase,
        key: key,
        selected: selected,
      );
      if (ref.mounted) {
        state = AsyncData<ShowcaseState>(ShowcaseState(showcase: next));
      }
    } on ShowcaseUnavailable {
      MedalShowcase fresh = now.showcase;
      try {
        fresh = await repository.mine(account);
      } on ShowcaseUnavailable {
        // Dann bleibt der vorige Stand; der Hinweis sagt, dass es nicht ging.
      }
      if (ref.mounted) {
        state = AsyncData<ShowcaseState>(
          ShowcaseState(showcase: fresh, failed: true),
        );
      }
    }
  }

  Future<MedalShowcase> _select(
    ShowcaseRepository repository,
    MedalShowcase known, {
    required String key,
    required bool selected,
  }) async {
    try {
      return await repository.select(
        account,
        key: key,
        selected: selected,
        expectedVersion: known.version,
      );
    } on ShowcaseUnavailable catch (failure) {
      if (failure.code != 'conflict') {
        rethrow;
      }
      final MedalShowcase fresh = await repository.mine(account);
      if (!fresh.holdsSameAs(known)) {
        rethrow;
      }
      return repository.select(
        account,
        key: key,
        selected: selected,
        expectedVersion: fresh.version,
      );
    }
  }
}

/// Die Hinweise beim Aufstieg (P62), eine Warteschlange für das angemeldete
/// Konto. Die App-Shell zeigt die erste und nimmt sie nach der Zeit weg.
///
/// Geprüft wird jedes Mal, wenn der Server neue Medaillen liefert; der liest
/// nach jedem Sammeln und Lösen neu (`myMedalsProvider`). Ein Kontowechsel
/// leert die Schlange, B sieht nie die Meldung von A.
final medalRankUpProvider =
    NotifierProvider<MedalRankUpNotifier, List<MedalRankUp>>(
      MedalRankUpNotifier.new,
    );

/// Vergleicht neue Stände mit dem Merkzettel und reiht Aufstiege ein.
class MedalRankUpNotifier extends Notifier<List<MedalRankUp>> {
  @override
  List<MedalRankUp> build() {
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return const <MedalRankUp>[];
    }
    ref.listen<AsyncValue<MedalBoard>>(myMedalsProvider(account), (
      _,
      AsyncValue<MedalBoard> next,
    ) {
      if (next.valueIfCurrent case final MedalBoard board) {
        _check(account, board);
      }
    }, fireImmediately: true);
    return const <MedalRankUp>[];
  }

  void _check(String account, MedalBoard board) {
    final MedalSeenStore store = ref.read(medalSeenStoreProvider);
    final Map<String, int>? before = store.read(account);
    final MedalRankUpCheck check = checkMedalRankUps(
      seen: before,
      board: board,
    );
    if (before == null || !_same(before, check.marks)) {
      unawaited(store.write(account, check.marks));
    }
    if (check.rankUps.isNotEmpty) {
      state = <MedalRankUp>[...state, ...check.rankUps];
    }
  }

  static bool _same(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length &&
      a.entries.every((MapEntry<String, int> e) => b[e.key] == e.value);

  /// Nimmt die vorderste Meldung weg.
  void dismiss() {
    if (state.isNotEmpty) {
      state = state.sublist(1);
    }
  }
}

/// Was andere Features von den eigenen Medaillen zeigen: Rahmen und Vitrine
/// im Profil, Siegel am Buchdeckel (P62).
final class MedalFlair {
  /// Erzeugt die Angaben.
  const MedalFlair({
    required this.bestTier,
    required this.sealedCitySlugs,
    required this.showcase,
  });

  /// Ohne Konto, beim Laden und nach einem Fehler: nichts.
  static const MedalFlair none = MedalFlair(
    bestTier: null,
    sealedCitySlugs: <String>{},
    showcase: <MedalProgress>[],
  );

  /// Die höchste Stufe, Farbe des Profilrahmens.
  final MedalTier? bestTier;

  /// Städte mit Stadtsiegel.
  final Set<String> sealedCitySlugs;

  /// Die Medaillen der Vitrine, nur verdiente, in Platzfolge.
  final List<MedalProgress> showcase;
}

/// [MedalFlair] des angemeldeten Kontos.
final ownMedalFlairProvider = Provider.autoDispose<MedalFlair>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return MedalFlair.none;
  }
  final MedalBoard? board = ref.watch(myMedalsProvider(account)).valueIfCurrent;
  if (board == null) {
    return MedalFlair.none;
  }
  final MedalShowcase? showcase = ref
      .watch(myShowcaseProvider(account))
      .valueIfCurrent
      ?.showcase;
  return MedalFlair(
    bestTier: board.bestTier,
    sealedCitySlugs: board.sealedCitySlugs,
    showcase: showcase?.shownFrom(board) ?? const <MedalProgress>[],
  );
});
