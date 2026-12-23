import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/comment_composer.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_card.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_field.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feld und Kommentare unter einer Geschichte (P129a, P129b).
///
/// Fehlt die Funktion auf dem Server oder ist sie dort abgeschaltet, steht hier
/// nichts, auch kein Fehler.
class CommentSection extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const CommentSection({
    required this.factId,
    required this.accent,
    required this.onSignIn,
    required this.onPickName,
    required this.actions,
    super.key,
  });

  /// So viele stehen auf der Seite selbst.
  static const int shownOnPage = 3;

  /// „Alle 12 Kommentare“.
  static const Key allKey = Key('comments-all');

  /// „Noch einmal“ nach einem gescheiterten Laden.
  static const Key retryKey = Key('comments-retry');

  /// Der Platzhalter, solange geladen wird.
  static const Key loadingKey = Key('comments-loading');

  /// Zu welcher Geschichte.
  final int factId;

  /// Die Farbe der Kategorie.
  final Color accent;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  /// Lässt einen Benutzernamen wählen.
  final Future<bool> Function() onPickName;

  /// Melden und Blockieren.
  final CommentActionsBuilder actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CommentKey key = (
      account: ref.watch(commentAccountProvider),
      factId: factId,
    );
    final CommentThread thread = ref.watch(commentThreadProvider(key));
    final CommentPage? page = thread.page;
    if (thread.isMissing || page != null && !page.commentsEnabled) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              thread.commentCount == 0
                  ? strings.text('fact.comments')
                  : strings.plural('fact.commentCount', thread.commentCount),
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                color: context.factColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (page == null)
            _waiting(context, ref, strings, thread, key)
          else
            ..._content(context, ref, strings, thread, page, key),
        ],
      ),
    );
  }

  /// Platzhalter in fester Höhe, damit die Seite beim Eintreffen nicht springt,
  /// oder der Satz, dass Netz fehlt.
  Widget _waiting(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    CommentThread thread,
    CommentKey key,
  ) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 140),
    child: Align(
      alignment: Alignment.topLeft,
      child: thread.isLoading
          ? Text(
              strings.text('rally.ui.loading'),
              key: loadingKey,
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                color: context.factColors.ink2,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CommentNotice(strings.text('comments.loadFailed')),
                CommentTextButton(
                  key: retryKey,
                  label: strings.text('comments.retry'),
                  isStrong: true,
                  onPressed: () => unawaited(
                    ref.read(commentThreadProvider(key).notifier).reload(),
                  ),
                ),
              ],
            ),
    ),
  );

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    CommentThread thread,
    CommentPage page,
    CommentKey key,
  ) {
    final String? justPosted = ref.watch(
      commentComposerProvider(key).select((c) => c.posted?.id),
    );
    Widget card(Comment comment, DateTime serverTime) => Padding(
      key: ValueKey<String>(comment.id),
      padding: const EdgeInsets.only(bottom: 8),
      child: CommentCard(
        comment: comment,
        factId: factId,
        serverTime: serverTime,
        accent: accent,
        actions: actions,
        isNew: comment.id == justPosted,
      ),
    );
    return <Widget>[
      CommentField(
        factId: factId,
        page: page,
        onSignIn: onSignIn,
        onPickName: onPickName,
      ),
      const SizedBox(height: 14),
      if (thread.mine.isEmpty && thread.items.isEmpty)
        Text(
          strings.text('comments.empty'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            height: 1.45,
            color: context.factColors.ink2,
          ),
        ),
      for (final Comment comment in thread.mine) card(comment, page.serverTime),
      for (final Comment comment in thread.items.take(shownOnPage))
        card(comment, page.serverTime),
      if (thread.commentCount > shownOnPage)
        Align(
          alignment: Alignment.centerLeft,
          child: CommentTextButton(
            key: allKey,
            label: strings.text(
              'comments.all',
              params: <String, String>{'n': '${thread.commentCount}'},
            ),
            isStrong: true,
            onPressed: () => unawaited(
              showCommentSheet(context, factId: factId, card: card),
            ),
          ),
        ),
    ];
  }
}
