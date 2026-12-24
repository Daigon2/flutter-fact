import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob das Konto im Argument in der Rangliste steht (P10b).
///
/// Das Konto ist der Schlüssel, aus demselben Grund wie bei
/// `progressProvider`: mit `ref.watch` darauf sähe B bis zur Antwort die
/// Einstellung von A (E-100).
final rankingVisibilityProvider = AsyncNotifierProvider.autoDispose
    .family<RankingVisibilityNotifier, RankingVisibility, String>(
      RankingVisibilityNotifier.new,
      retry: leaveToLoadRecovery,
    );

/// Der Stand des Schalters.
final class RankingVisibility {
  /// Erzeugt den Stand.
  const RankingVisibility({
    required this.visible,
    this.isSaving = false,
    this.saveFailed = false,
  });

  /// Was der Server zuletzt bestätigt hat, nie der bloße Wunsch.
  final bool visible;

  /// Eine Änderung ist unterwegs.
  final bool isSaving;

  /// Die letzte Änderung ist nicht angekommen.
  final bool saveFailed;
}

/// Liest und ändert die Sichtbarkeit.
class RankingVisibilityNotifier extends AsyncNotifier<RankingVisibility> {
  /// [account] ist die Kennung des angemeldeten Kontos.
  RankingVisibilityNotifier(this.account);

  /// Wessen Einstellung das ist.
  final String account;

  @override
  Future<RankingVisibility> build() async => RankingVisibility(
    visible: await loadWithRecovery(
      ref,
      () => ref.watch(leaderboardRepositoryProvider).isVisible(account),
    ),
  );

  /// Speichert [visible]. Bis zur Antwort bleibt der bestätigte Stand stehen.
  Future<void> change({required bool visible}) async {
    final RankingVisibility? before = state.value;
    if (before == null || before.isSaving || before.visible == visible) {
      return;
    }
    // Wer das Profil vorher verlässt, sähe im Reisebuch sonst weiter den
    // alten Platz.
    final link = ref.keepAlive();
    try {
      state = AsyncData<RankingVisibility>(
        RankingVisibility(visible: before.visible, isSaving: true),
      );
      final bool confirmed = await _save(visible) ?? before.visible;
      if (!ref.mounted) {
        return;
      }
      state = AsyncData<RankingVisibility>(
        RankingVisibility(visible: confirmed, saveFailed: confirmed != visible),
      );
      if (confirmed != before.visible) {
        ref
          ..invalidate(leaderboardProvider)
          ..invalidate(ownRankedPlayerProvider);
      }
    } finally {
      link.close();
    }
  }

  /// Der Stand auf dem Server nach dem Versuch, `null`, wenn er unbekannt ist.
  Future<bool?> _save(bool visible) async {
    final LeaderboardRepository repository = ref.read(
      leaderboardRepositoryProvider,
    );
    try {
      return await repository.setVisible(account, visible: visible);
    } on LeaderboardUnavailable {
      // Vielleicht ging nur die Antwort verloren, also nachlesen.
      try {
        return await repository.isVisible(account);
      } on LeaderboardUnavailable {
        return null;
      }
    }
  }
}
