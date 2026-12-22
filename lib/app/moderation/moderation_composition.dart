/// Melden und Blockieren an Akte und Spielerkarte (P84).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`: die Akte
/// gehört `facts`, die Spielerkarte `progression`, Melden und Blockieren
/// `moderation`. Nur `lib/app/` darf alle drei sehen. Hier steht auch, was
/// nach einem Block neu geladen wird.
library;

import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Melden unter jeder Geschichte, Blockieren nur unter einer aus der
/// Community: eine redaktionelle hat niemanden, den man blockieren könnte.
///
/// Nach einem Block fehlt die Geschichte in `public.facts`. Die Karte lädt
/// neu, und die Akte geht zurück, wenn es ein Zurück gibt.
Widget storyModerationActions(BuildContext context, WidgetRef ref, Fact fact) =>
    ModerationActions(
      key: ValueKey<int>(fact.id.value),
      target: StoryTarget(fact.id.value),
      canBlock: fact.isUserCreated,
      onBlocked: () {
        ref
          ..invalidate(allFactsProvider)
          ..invalidate(fetchedFactProvider(fact.id));
        if (context.mounted && context.canPop()) {
          context.pop();
        }
      },
    );

/// Melden und Blockieren auf der Karte eines anderen. Nach einem Block lädt
/// die Rangliste neu, ohne ihn, und die Karte schließt sich.
Widget playerModerationActions(
  BuildContext sheetContext,
  WidgetRef ref,
  RankedPlayer player,
) => ModerationActions(
  target: PlayerTarget(player.handle),
  playerName: player.username,
  onBlocked: () {
    ref
      ..invalidate(leaderboardProvider)
      ..invalidate(playerCardProvider(player.handle));
    if (sheetContext.mounted) {
      sheetContext.pop();
    }
  },
);
