import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/presentation/comment_texts.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_appeal.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_card.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_page_frame.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Meine Kommentare“, `/profile/comments` (P129d).
///
/// Der einzige Weg zum eigenen Text, sobald die Geschichte archiviert, ihre
/// Verfasserin blockiert oder der Schalter auf dem Server aus ist.
class MyCommentsScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const MyCommentsScreen({
    required this.onClose,
    required this.onSignIn,
    required this.onOpenStory,
    super.key,
  });

  /// Der Titel einer Zeile, der zur Geschichte führt.
  static Key storyKey(String id) => Key('my-comment-story-$id');

  /// Zurück ins Profil.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Öffnet eine Geschichte.
  final ValueChanged<int> onOpenStory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? account = ref.watch(commentAccountProvider);
    final String title = strings.text('comments.mine.title');
    Widget message(String key, {String? button, VoidCallback? onPressed}) =>
        CommentPageFrame(
          title: title,
          onClose: onClose,
          itemCount: 1,
          itemBuilder: (_, _) => CommentPageMessage(
            strings.text(key),
            buttonLabel: button == null ? null : strings.text(button),
            onPressed: onPressed,
          ),
        );
    if (account == null) {
      return message(
        'comments.mine.signedOut',
        button: 'auth.signIn',
        onPressed: onSignIn,
      );
    }
    final PagedList<MyComment> list = ref.watch(myCommentsProvider(account));
    final MyCommentsNotifier notifier = ref.read(
      myCommentsProvider(account).notifier,
    );
    final List<MyComment>? items = list.items;
    if (items == null) {
      if (list.isLoading) {
        return message('rally.ui.loading');
      }
      return list.failure == CommentFailureKind.notAvailableYet
          ? message('comments.failure.disabled')
          : message(
              'comments.listFailed',
              button: 'comments.retry',
              onPressed: () => unawaited(notifier.reload()),
            );
    }
    if (items.isEmpty) {
      return message('comments.mine.empty');
    }
    return CommentPageFrame(
      title: title,
      onClose: onClose,
      itemCount: items.length + (list.nextCursor == null ? 0 : 1),
      itemBuilder: (BuildContext context, int index) => index < items.length
          ? _MyCommentRow(
              key: ValueKey<String>(items[index].id),
              comment: items[index],
              onOpenStory: onOpenStory,
            )
          : CommentListEnd(
              key: ValueKey<String?>(list.nextCursor),
              hasFailed: list.moreFailed,
              onLoad: notifier.loadMore,
            ),
    );
  }
}

class _MyCommentRow extends ConsumerWidget {
  const _MyCommentRow({
    required this.comment,
    required this.onOpenStory,
    super.key,
  });

  final MyComment comment;
  final ValueChanged<int> onOpenStory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? title = comment.titleIn(strings.language.code);
    final bool isRefused =
        comment.state == CommentState.rejected ||
        comment.state == CommentState.removed;
    final TextStyle head = FactTypography.heading.copyWith(
      fontSize: 16,
      height: 1.25,
      color: title == null ? colors.ink2 : colors.ink,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (title == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  strings.text('comments.mine.storyGone'),
                  style: head,
                ),
              )
            else
              Semantics(
                container: true,
                button: true,
                child: InkWell(
                  key: MyCommentsScreen.storyKey(comment.id),
                  onTap: () => onOpenStory(comment.factId),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(title, style: head)),
                        Icon(Icons.chevron_right, size: 22, color: colors.ink2),
                      ],
                    ),
                  ),
                ),
              ),
            Text(
              commentDateText(context, comment.createdAt),
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                color: colors.ink3Text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              comment.text,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.45,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 8),
            CommentNotice(
              commentStateText(strings, comment.state, comment.reason) ??
                  strings.text('comments.visible'),
              isProblem: isRefused,
              isAnnounced: false,
            ),
            if (comment.note case final String note) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                note,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  height: 1.45,
                  color: colors.ink,
                ),
              ),
            ],
            if (isRefused) CommentAppeal(commentId: comment.id),
            Align(
              alignment: Alignment.centerLeft,
              child: CommentTextButton(
                key: CommentCard.deleteKey(comment.id),
                label: strings.text('comments.delete'),
                onPressed:
                    ref.watch(commentDeletionProvider).contains(comment.id)
                    ? null
                    : () => unawaited(
                        askToDeleteComment(
                          context,
                          ref,
                          commentId: comment.id,
                          factId: comment.factId,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
