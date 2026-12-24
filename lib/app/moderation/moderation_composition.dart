/// Melden und Blockieren an Akte und Spielerkarte (P84).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`: die Akte
/// gehört `facts`, die Spielerkarte `progression`, Melden und Blockieren
/// `moderation`. Nur `lib/app/` darf alle drei sehen. Hier steht auch, was
/// nach einem Block neu geladen wird.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/comments/application/comment_news.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/application/user_photo_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

/// Lädt neu, was ein Block mit diesem Bereich ausblendet (P98).
///
/// Karte, Reisebuch, Merkliste, Jagd und Stadtzahlen lesen alle
/// [allFactsProvider], das Reisebuch dazu [myArchivedFactsProvider] und eine
/// offene Akte [fetchedFactProvider]. Akten und
/// Spielerkarten laden als ganze Familie neu: ein Block nennt weder die
/// Geschichten noch die Kennung der Person.
///
/// Auch ein Block der Person selbst betrifft die Geschichten: der Server nennt
/// ihren Namen dort nicht mehr (`author_name`, P108).
void Function(BlockScope) reloadHiddenByBlock(Ref ref) => (BlockScope scope) {
  _reload(ref.invalidate, scope);
  _silence(ref.read(factSpeechProvider.notifier));
};

/// Wer jemanden blockiert, will ihn nicht weiter hören (P131b). Die laufende
/// Geschichte nennt ihren Erzähler nicht, also endet jede.
void _silence(FactSpeechNotifier story) =>
    reportDetached(story.stop(), origin: 'app.moderation.silence');

/// Dasselbe aus einem Widget heraus.
void reloadAfterBlock(WidgetRef ref, BlockScope scope) {
  _reload(ref.invalidate, scope);
  _silence(ref.read(factSpeechProvider.notifier));
}

void _reload(
  void Function(ProviderOrFamily provider) invalidate,
  BlockScope scope,
) {
  if (scope == BlockScope.player) {
    invalidate(leaderboardProvider);
    invalidate(playerCardProvider);
    // P129d: ihre Kommentare, samt Zahl. Ohne offene Liste tut das nichts.
    invalidate(commentThreadProvider);
    invalidate(commentNewsProvider);
  }
  invalidate(allFactsProvider);
  invalidate(myArchivedFactsProvider);
  invalidate(fetchedFactProvider);
  // P127: das Foto einer blockierten Person liefert der Server nicht mehr.
  invalidate(userPhotoProvider);
}

/// Melden unter jeder Geschichte, Blockieren nur unter einer aus der
/// Community: eine redaktionelle hat niemanden, den man blockieren könnte.
///
/// Unter der **eigenen** Geschichte steht nichts von beidem, also `null`
/// (P104, E-260): sich selbst zu blockieren lehnt der Server ab, und sich
/// selbst zu melden schickt der Redaktion nur eine Meldung, mit der niemand
/// etwas anfangen kann. Ändern lässt sich die eigene im Reisebuch.
///
/// [account] ist das angemeldete Konto. Der Aufrufer beobachtet es in seinem
/// eigenen Bau: nach einem Wechsel bleiben die alten Fakten stehen, bis die
/// neuen geladen sind, und von allein baute die Akte dann nicht neu.
///
/// Nach einem Block fehlt die Geschichte in `public.facts`. Die Karte lädt
/// neu, und die Akte geht zurück, wenn es ein Zurück gibt.
Widget? storyModerationActions(
  BuildContext context,
  WidgetRef ref,
  Fact fact, {
  required String? account,
  required VoidCallback onSignIn,
}) => _storyActions(
  ref,
  fact,
  account: account,
  onSignIn: onSignIn,
  leave: () {
    if (context.mounted && context.canPop()) {
      context.pop();
    }
  },
);

/// Dieselben Knöpfe unter einer Seite im Leser des Reisebuchs (P97, E-259).
///
/// Nach einem Block lädt dasselbe neu wie bei der Akte. Das Reisebuch liest
/// `travelBookFactsProvider`, und der hängt an `allFactsProvider`: die
/// Geschichten der Person fallen also heraus, und der Leser steht wieder im
/// Inhaltsverzeichnis, wenn die offene Seite darunter verschwindet. Kein
/// `pop` wie bei der Akte: der Leser ist ein Zustand des Reiters und keine
/// eigene Route, es gibt nichts, was sich schließen müsste.
Widget? readerStoryModerationActions(
  WidgetRef ref,
  Fact fact, {
  required String? account,
  required VoidCallback onSignIn,
}) => _storyActions(ref, fact, account: account, onSignIn: onSignIn);

Widget? _storyActions(
  WidgetRef ref,
  Fact fact, {
  required String? account,
  required VoidCallback onSignIn,
  VoidCallback? leave,
}) {
  if (fact.isOwnStoryOf(account)) {
    return null;
  }
  return ModerationActions(
    key: ValueKey<int>(fact.id.value),
    target: StoryTarget(fact.id.value),
    onSignIn: onSignIn,
    canBlock: fact.isUserCreated,
    onBlocked: () {
      reloadAfterBlock(ref, BlockScope.stories);
      leave?.call();
    },
  );
}

/// Melden und Blockieren auf der Karte eines anderen. Nach einem Block lädt
/// die Rangliste neu, ohne ihn, dazu die Fakten ohne seinen Namen, und die Karte
/// schließt sich.
Widget playerModerationActions(
  BuildContext sheetContext,
  WidgetRef ref,
  RankedPlayer player, {
  required VoidCallback onSignIn,
}) => ModerationActions(
  target: PlayerTarget(player.handle),
  onSignIn: onSignIn,
  playerName: player.username,
  onBlocked: () {
    reloadAfterBlock(ref, BlockScope.player);
    if (sheetContext.mounted) {
      sheetContext.pop();
    }
  },
);
