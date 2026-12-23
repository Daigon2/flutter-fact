import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/presentation/comment_texts.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_appeal.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Melden und Blockieren zu einem fremden Kommentar. Gehört `moderation`, die
/// Komposition reicht es herein.
typedef CommentActionsBuilder = Widget Function(Comment comment);

/// Eine Karte mit Name, Zeit und Text, `screen-fact.jsx:733-748`.
///
/// Anders als im Prototyp klappt ein langer Text nach acht Zeilen ein, und
/// darunter stehen Löschen oder Melden und Blockieren (P129).
class CommentCard extends ConsumerStatefulWidget {
  /// Erzeugt die Karte.
  const CommentCard({
    required this.comment,
    required this.factId,
    required this.serverTime,
    required this.accent,
    required this.actions,
    this.isNew = false,
    super.key,
  });

  /// So viele Zeilen stehen da, bevor jemand „Mehr anzeigen“ tippt.
  static const int foldedLines = 8;

  /// „Löschen“ an der Karte [id].
  static Key deleteKey(String id) => Key('comment-delete-$id');

  /// Das Zeichen für Melden und Blockieren an der Karte [id].
  static Key optionsKey(String id) => Key('comment-options-$id');

  /// „Mehr anzeigen“ an der Karte [id].
  static Key moreKey(String id) => Key('comment-more-$id');

  /// Der Kommentar.
  final Comment comment;

  /// Zu welcher Geschichte.
  final int factId;

  /// Die Uhr des Servers aus derselben Antwort.
  final DateTime serverTime;

  /// Die Farbe der Kategorie.
  final Color accent;

  /// Melden und Blockieren.
  final CommentActionsBuilder actions;

  /// Ob er gerade erst abgeschickt wurde. Nur dann spricht der Vorleser den
  /// Zustand von selbst.
  final bool isNew;

  @override
  ConsumerState<CommentCard> createState() => _CommentCardState();
}

class _CommentCardState extends ConsumerState<CommentCard> {
  bool _isOpen = false;
  bool _showsActions = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Comment comment = widget.comment;
    final String name =
        comment.username ??
        strings.text(comment.isMine ? 'comments.you' : 'comments.nameHidden');
    final String? state = commentStateText(
      strings,
      comment.state,
      comment.reason,
    );
    final bool isForeign = comment.languageCode != strings.language.code;
    final String time = commentAgoText(
      context,
      strings,
      comment.shownAt,
      widget.serverTime,
    );
    final bool canReport =
        !comment.isMine && comment.state == CommentState.visible;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.border),
      ),
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _reading(
                  context,
                  strings,
                  colors,
                  name: name,
                  time: time,
                  isForeign: isForeign,
                  // Platz für das Zeichen oben rechts.
                  headInset: canReport ? 34 : 0,
                ),
                _fold(strings, colors),
                if (state != null) ...<Widget>[
                  const SizedBox(height: 8),
                  CommentNotice(
                    state,
                    isProblem: comment.state != CommentState.pending,
                    isAnnounced: widget.isNew,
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
                  if (comment.state != CommentState.pending)
                    CommentAppeal(commentId: comment.id),
                ],
                if (comment.isMine)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CommentTextButton(
                      key: CommentCard.deleteKey(comment.id),
                      label: strings.text('comments.delete'),
                      onPressed:
                          ref
                              .watch(commentDeletionProvider)
                              .contains(comment.id)
                          ? null
                          : () => unawaited(
                              askToDeleteComment(
                                context,
                                ref,
                                commentId: comment.id,
                                factId: widget.factId,
                              ),
                            ),
                    ),
                  ),
                if (canReport && _showsActions) widget.actions(comment),
              ],
            ),
          ),
          if (canReport)
            PositionedDirectional(
              top: 0,
              end: 0,
              child: IconButton(
                key: CommentCard.optionsKey(comment.id),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: colors.ink2,
                icon: Icon(
                  _showsActions ? Icons.expand_less : Icons.more_horiz,
                  size: 22,
                  semanticLabel: strings.text(
                    'comments.options',
                    params: <String, String>{'name': name},
                  ),
                ),
                onPressed: () => setState(() => _showsActions = !_showsActions),
              ),
            ),
        ],
      ),
    );
  }

  static TextStyle _bodyStyle(FactColors colors) => FactTypography.bodyText
      .copyWith(fontSize: 14, height: 1.45, color: colors.ink2);

  /// Name, Zeit und Text als ein Element für den Vorleser. Den Text spricht er
  /// in seiner Sprache.
  Widget _reading(
    BuildContext context,
    AppStrings strings,
    FactColors colors, {
    required String name,
    required String time,
    required bool isForeign,
    required double headInset,
  }) {
    final Comment comment = widget.comment;
    final String head = <String>[
      name,
      if (comment.isAuthor) strings.text('comments.storyAuthor'),
      time,
      if (isForeign) ?commentLanguageText(strings, comment.languageCode),
      '',
    ].join(', ');
    final String label = '$head${comment.text}';
    return Semantics(
      container: true,
      excludeSemantics: true,
      attributedLabel: AttributedString(
        label,
        attributes: <StringAttribute>[
          LocaleStringAttribute(
            range: TextRange(start: head.length, end: label.length),
            locale: Locale(comment.languageCode),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsetsDirectional.only(end: headInset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Initial(name: name, accent: widget.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        name,
                        style: FactTypography.heading.copyWith(
                          fontSize: 14,
                          color: colors.ink,
                        ),
                      ),
                      if (comment.isAuthor)
                        Text(
                          strings.text('comments.storyAuthor'),
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 12.5,
                            color: colors.ink2,
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        children: <Widget>[
                          Text(time, style: _monoStyle(colors)),
                          if (isForeign)
                            Text(
                              comment.languageCode.toUpperCase(),
                              style: _monoStyle(
                                colors,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            comment.text,
            maxLines: _isOpen ? null : CommentCard.foldedLines,
            overflow: _isOpen ? null : TextOverflow.ellipsis,
            locale: Locale(comment.languageCode),
            style: _bodyStyle(colors),
          ),
        ],
      ),
    );
  }

  static TextStyle _monoStyle(FactColors colors) =>
      FactTypography.mono.copyWith(fontSize: 11, color: colors.ink3Text);

  Widget _fold(AppStrings strings, FactColors colors) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: widget.comment.text, style: _bodyStyle(colors)),
        maxLines: CommentCard.foldedLines,
        locale: Locale(widget.comment.languageCode),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final bool isLong = painter.didExceedMaxLines;
      painter.dispose();
      if (!isLong) {
        return const SizedBox.shrink();
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: CommentTextButton(
          key: CommentCard.moreKey(widget.comment.id),
          label: strings.text(_isOpen ? 'comments.less' : 'comments.more'),
          onPressed: () => setState(() => _isOpen = !_isOpen),
        ),
      );
    },
  );
}

/// Der Anfangsbuchstabe in der Farbe der Kategorie.
class _Initial extends StatelessWidget {
  const _Initial({required this.name, required this.accent});

  final String name;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: accent.withValues(alpha: 0.125),
      borderRadius: const BorderRadius.all(Radius.circular(9)),
      border: Border.all(color: accent.withValues(alpha: 0.33), width: 1.5),
    ),
    child: Text(
      name.characters.first.toUpperCase(),
      // Die Kachel bleibt so groß wie im Prototyp, der Name daneben wächst mit
      // der Schrift.
      textScaler: TextScaler.noScaling,
      style: FactTypography.heading.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w900,
        // Die Farbe der Kategorie misst auf der Kachel zu wenig für Schrift.
        color: context.factColors.ink,
      ),
    ),
  );
}
