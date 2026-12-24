import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Baut die Karte zu einem Kommentar mit der Uhr des Servers.
typedef CommentCardBuilder =
    Widget Function(Comment comment, DateTime serverTime);

/// Öffnet das Blatt mit allen Kommentaren.
Future<void> showCommentSheet(
  BuildContext context, {
  required int factId,
  required CommentCardBuilder card,
}) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (BuildContext context) => FractionallySizedBox(
    heightFactor: 0.92,
    child: CommentSheet(factId: factId, card: card),
  ),
);

/// Alle Kommentare, je 20 nachgeladen.
class CommentSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const CommentSheet({required this.factId, required this.card, super.key});

  /// Der Knopf zum Schließen.
  static const Key closeKey = Key('comments-sheet-close');

  /// Zu welcher Geschichte.
  final int factId;

  /// Baut eine Karte.
  final CommentCardBuilder card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final CommentKey key = (
      account: ref.watch(commentAccountProvider),
      factId: factId,
    );
    final CommentThread thread = ref.watch(commentThreadProvider(key));
    final DateTime? serverTime = thread.page?.serverTime;
    final List<Comment> all = <Comment>[...thread.mine, ...thread.items];
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    strings.plural('fact.commentCount', thread.commentCount),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 20,
                      color: colors.ink,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: closeKey,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: colors.ink2,
                icon: Icon(
                  Icons.close,
                  semanticLabel: strings.text('common.close'),
                ),
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
        Expanded(
          child: serverTime == null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    strings.text(
                      thread.isLoading
                          ? 'rally.ui.loading'
                          : 'comments.loadFailed',
                    ),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      color: colors.ink2,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: all.length + (thread.nextCursor == null ? 0 : 1),
                  itemBuilder: (BuildContext context, int index) =>
                      index < all.length
                      ? card(all[index], serverTime)
                      : CommentListEnd(
                          // Je Seite ein neues Ende, sonst lädt nur die zweite.
                          key: ValueKey<String?>(thread.nextCursor),
                          hasFailed: thread.moreFailed,
                          onLoad: ref
                              .read(commentThreadProvider(key).notifier)
                              .loadMore,
                        ),
                ),
        ),
      ],
    );
  }
}
