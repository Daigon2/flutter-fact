import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Warum es keine Coins gibt, in einem Satz.
String refusalText(
  AppStrings strings,
  RewardRefusal reason, {
  bool isPlanned = false,
}) => strings.text(
  switch (reason) {
    RewardRefusal.guest => 'rally.reward.guestBody',
    RewardRefusal.notPlaying => 'rally.reward.notPlaying',
    RewardRefusal.placesOpen => 'rally.reward.placesOpen',
    RewardRefusal.left => 'rally.reward.left',
    RewardRefusal.alone => 'rally.reward.alone',
    // Geplant zählen nur FACT-Rätsel, nicht jede Station.
    RewardRefusal.tooFewStations when isPlanned => 'rally.reward.tooFewFact',
    RewardRefusal.tooFewStations => 'rally.reward.tooFew',
    RewardRefusal.tooManyReported => 'rally.reward.tooManyReported',
    RewardRefusal.joinedLate => 'rally.reward.joinedLate',
    RewardRefusal.alreadyToday => 'rally.reward.alreadyToday',
  },
  params: const <String, String>{'n': '${RoundRules.rewardMinStations}'},
);

/// Der Bonus der Runde. Wartet er noch, holt die Karte ihn ab.
///
/// „Auf deinem Konto“ steht erst da, wenn der Server es gesagt hat.
class RewardCard extends ConsumerStatefulWidget {
  /// Erzeugt die Karte.
  const RewardCard({
    required this.reward,
    required this.onCreateAccount,
    this.planned,
    super.key,
  });

  /// Was der Server sagt.
  final RoundReward reward;

  /// Was die Runde zu einer geplanten macht.
  final PlannedRound? planned;

  /// Führt zum Anlegen eines Kontos.
  final VoidCallback onCreateAccount;

  @override
  ConsumerState<RewardCard> createState() => _RewardCardState();
}

class _RewardCardState extends ConsumerState<RewardCard> {
  Timer? _retry;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.reward is RewardWaiting) {
      // Nach dem Bild: ein Notifier darf nicht beim Bauen geändert werden.
      WidgetsBinding.instance.addPostFrameCallback((_) => _claim());
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  void _claim() {
    if (mounted && widget.reward is RewardWaiting) {
      reportDetached(_claimNow(), origin: 'rally.reward.claim');
    }
  }

  static bool _isSwitchedOff(CurrentRound round) =>
      round.sync == RoundSync.switchedOff;

  Future<void> _claimNow() async {
    try {
      await ref
          .read(roundActionsProvider.notifier)
          .perform(const ClaimReward());
    } on RallyFailure {
      if (mounted) {
        setState(() => _hasFailed = true);
        // Ausgeschaltet fragt erst der nächste Stand wieder, siehe [build].
        if (!_isSwitchedOff(ref.read(currentRoundProvider))) {
          _retry = Timer(RoundRules.retryOffline, _claim);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<RoundSync>(
      currentRoundProvider.select((CurrentRound round) => round.sync),
      (_, RoundSync sync) {
        if (_hasFailed && sync == RoundSync.live) {
          _retry?.cancel();
          _claim();
        }
      },
    );
    final bool isSwitchedOff = ref.watch(
      currentRoundProvider.select(_isSwitchedOff),
    );
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final RoundReward reward = widget.reward;
    if (reward case RewardRefused(:final RewardRefusal reason)) {
      final bool isGuest = reason == RewardRefusal.guest;
      return PlayCard(
        accent: isGuest ? colors.gold : null,
        children: <Widget>[
          PlayTitle(
            strings.text(
              isGuest ? 'rally.reward.guestTitle' : 'rally.reward.none',
            ),
            size: 19,
          ),
          const SizedBox(height: 6),
          PlayText(
            refusalText(strings, reason, isPlanned: widget.planned != null),
          ),
          if (isGuest) ...<Widget>[
            const SizedBox(height: 14),
            PlayMainButton(
              strings.text('rally.play.end.signup'),
              key: RoundPageKeys.createAccount,
              onPressed: widget.onCreateAccount,
            ),
          ],
        ],
      );
    }
    final (int coins, String body) = switch (reward) {
      RewardPaid(:final int coins) => (coins, 'rally.reward.paid'),
      RewardWaiting(:final int coins) => (
        coins,
        !_hasFailed
            ? 'rally.reward.claiming'
            : isSwitchedOff
            ? 'rally.reward.later'
            : 'rally.reward.waiting',
      ),
      RewardRefused() => throw StateError('oben behandelt'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(colors.coinSoft, colors.surface),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: colors.coin),
      ),
      child: MergeSemantics(
        child: Semantics(
          liveRegion: true,
          child: Column(
            children: <Widget>[
              Text(
                strings.plural('rally.reward.coins', coins),
                textAlign: TextAlign.center,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 22,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 4),
              PlayText(strings.text(body), textAlign: TextAlign.center),
              // Ein Handy je Team: Die anderen fragen sonst, wo ihre sind.
              if (widget.planned?.isTeamPhones ?? false) ...<Widget>[
                const SizedBox(height: 4),
                PlayText(
                  strings.text('rally.reward.phoneOnly'),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
