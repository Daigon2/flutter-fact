import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/application/fact_likes.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Herz und Zahl der Kommentare gleich unter dem Text,
/// `screen-fact.jsx:641-655`.
///
/// Anders als im Prototyp steht am Herzen eine Zahl, sobald es eines gibt, und
/// ein Tipp auf die Kommentare springt hinunter (P129).
class CommentReactions extends ConsumerStatefulWidget {
  /// Erzeugt die Zeile.
  const CommentReactions({
    required this.factId,
    required this.onJump,
    super.key,
  });

  /// Das Herz.
  static const Key likeKey = Key('comment-like');

  /// Die Zahl der Kommentare.
  static const Key countKey = Key('comment-count');

  /// Zu welcher Geschichte.
  final int factId;

  /// Springt zu den Kommentaren.
  final VoidCallback onJump;

  @override
  ConsumerState<CommentReactions> createState() => _CommentReactionsState();
}

class _CommentReactionsState extends ConsumerState<CommentReactions> {
  /// Warum das Herz zuletzt nicht ankam.
  CommentFailureKind? _failure;

  Future<void> _toggle(CommentKey key) async {
    setState(() => _failure = null);
    try {
      await ref.read(factLikeProvider(key).notifier).toggle();
    } on CommentFailure catch (failure) {
      if (mounted && ref.read(commentAccountProvider) == key.account) {
        setState(() => _failure = failure.kind);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CommentKey key = (
      account: ref.watch(commentAccountProvider),
      factId: widget.factId,
    );
    final CommentThread thread = ref.watch(commentThreadProvider(key));
    final CommentPage? page = thread.page;
    if (page == null) {
      // Solange geladen wird, hält eine leere Zeile den Platz frei.
      return SizedBox(height: thread.isLoading ? 64 : 0);
    }
    if (!page.likesEnabled && !page.commentsEnabled) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: <Widget>[
              if (page.likesEnabled) _heart(key, strings, colors),
              if (page.likesEnabled && page.commentsEnabled)
                ExcludeSemantics(
                  child: Text(
                    '·',
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      color: colors.ink3Text,
                    ),
                  ),
                ),
              if (page.commentsEnabled) _count(thread, strings, colors),
            ],
          ),
          if (_failure case final CommentFailureKind failure)
            CommentNotice(
              strings.text(switch (failure) {
                CommentFailureKind.likeLimit => 'comments.likeLimit',
                CommentFailureKind.factUnavailable ||
                CommentFailureKind.factArchived => 'comments.likeGone',
                _ => 'comments.likeFailed',
              }),
              isProblem: true,
            ),
        ],
      ),
    );
  }

  Widget _heart(CommentKey key, AppStrings strings, FactColors colors) {
    final FactLike like = ref.watch(factLikeProvider(key));
    return _Reaction(
      key: CommentReactions.likeKey,
      // Das Herz bleibt ein Emoji (J189).
      sign: Text(
        like.isLiked ? '❤️' : '🤍',
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 24, height: 1),
      ),
      // Die Zahl erst ab eins: eine Null unter einer Geschichte sagt nur, dass
      // sie niemand mochte.
      label: like.count > 0 ? '${like.count}' : null,
      semanticLabel: <String>[
        strings.text('fact.likeAria'),
        if (like.count > 0) '${like.count}',
      ].join(', '),
      isToggled: like.isLiked,
      onTap: () => unawaited(_toggle(key)),
    );
  }

  Widget _count(CommentThread thread, AppStrings strings, FactColors colors) {
    final String label = thread.commentCount == 0
        ? strings.text('fact.comments')
        : strings.plural('fact.commentCount', thread.commentCount);
    return _Reaction(
      key: CommentReactions.countKey,
      sign: const TonedSymbol(AppSymbols.speechBubble, size: 26),
      label: label,
      semanticLabel: label,
      onTap: widget.onJump,
    );
  }
}

/// Zeichen und Text als eine Tippfläche.
class _Reaction extends StatelessWidget {
  const _Reaction({
    required this.sign,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.isToggled,
    super.key,
  });

  final Widget sign;
  final String? label;
  final String semanticLabel;
  final VoidCallback onTap;

  /// Ob es gedrückt ist, `null` bei einem gewöhnlichen Knopf.
  final bool? isToggled;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    toggled: isToggled,
    label: semanticLabel,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            sign,
            if (label case final String label) ...<Widget>[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 14,
                    color: context.factColors.ink3Text,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
