/// Kommentare und Herzen in Akte, Reisebuch, Profil und Moderation (P129).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`:
/// `comments` kennt weder Konto noch Sammlung noch Coins. Alles hier hängt am
/// Schalter [NewFeature.comments]; ist er aus, entsteht kein Widget und geht
/// keine Anfrage hinaus.
library;

import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/comments/application/comment_news.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/fact_likes.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_section.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_sheet.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Ob Kommentare in diesem Bau an sind.
final commentsAreOnProvider = Provider<bool>(
  (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.comments),
);

/// Was `comments` von den anderen Features braucht. Die beiden Wege zum Server
/// setzt `bootstrap()` ein.
List<Override> commentsOverrides(KeyValueStore preferences) => <Override>[
  commentAccountProvider.overrideWith(
    (ref) => ref.watch(authSessionProvider).userId,
  ),
  commentOwnNameProvider.overrideWith((ref) {
    final String? account = ref.watch(authSessionProvider).userId;
    return account == null
        ? null
        : ref.watch(ownUsernameProvider(account)).value;
  }),
  commentDraftStoreProvider.overrideWithValue(
    KeyValueCommentDraftStore(preferences),
  ),
  guestLikeStoreProvider.overrideWithValue(KeyValueGuestLikeStore(preferences)),
  commentCollectedHereProvider.overrideWith(
    (ref, int factId) =>
        ref.watch(collectedFactsProvider).contains(FactId(factId)),
  ),
  commentCollectionSyncingProvider.overrideWith(
    (ref) => ref.watch(collectionSyncProvider).isLoading,
  ),
  commentResyncProvider.overrideWith(
    (ref) =>
        () => ref.invalidate(collectionSyncProvider),
  ),
  commentCoinsProvider.overrideWith(
    (ref) => (String account, int? coins) {
      if (coins == null) {
        ref.invalidate(progressProvider(account));
      } else {
        ref.read(progressProvider(account).notifier).applyCoinBalance(coins);
      }
    },
  ),
  moderationCoversCommentsProvider.overrideWith(
    (ref) => ref.watch(commentsAreOnProvider),
  ),
];

/// Hält den Abgleich der Gast-Herzen wach, wenn Kommentare an sind.
final commentsBackgroundProvider = Provider<void>((ref) {
  if (ref.watch(commentsAreOnProvider)) {
    ref.listen<AsyncValue<void>>(guestLikesSyncProvider, (_, _) {});
  }
});

/// Neue Kommentare je Einreichung. Leer für Gäste und ohne Schalter.
final storyNewsProvider = Provider<Map<String, int>>((ref) {
  final String? account = ref.watch(commentAccountProvider);
  if (account == null || !ref.watch(commentsAreOnProvider)) {
    return const <String, int>{};
  }
  return <String, int>{
    for (final StoryNews news in ref.watch(commentNewsProvider(account)).values)
      if (news.submissionId case final String id) id: news.count,
  };
});

/// Ob „Meine Kommentare“ im Profil steht: sobald es eigene gibt. Ohne Netz
/// auch, sonst wäre der einzige Weg zum eigenen Text bis zum nächsten Start
/// verschwunden.
bool hasMyComments(WidgetRef ref) {
  final String? account = ref.watch(commentAccountProvider);
  if (account == null || !ref.watch(commentsAreOnProvider)) {
    return false;
  }
  final PagedList<MyComment> mine = ref.watch(myCommentsProvider(account));
  return mine.items?.isNotEmpty ?? mine.failure == CommentFailureKind.offline;
}

/// Feld und Kommentare unter einer Geschichte. Der Aufrufer prüft vorher
/// [commentsAreOnProvider] in seinem eigenen Bau.
Widget commentConversation(
  BuildContext context,
  WidgetRef ref, {
  required int factId,
  required String? categoryId,
  required VoidCallback onSignIn,
}) => CommentSection(
  factId: factId,
  accent: FactCategory.ofId(categoryId).color,
  onSignIn: onSignIn,
  onPickName: () async {
    final String? account = ref.read(commentAccountProvider);
    return account != null && await showUsernameSheet(context, userId: account);
  },
  actions: (Comment comment) => ModerationActions(
    key: ValueKey<String>(comment.id),
    target: CommentTarget(comment.id),
    playerName: comment.username,
    onSignIn: onSignIn,
    onBlocked: () => reloadAfterBlock(ref, BlockScope.player),
  ),
);
