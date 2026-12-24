import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/keyboard_scroll_padding.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_review.dart';
import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:fact_app/features/comments/presentation/comment_texts.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_page_frame.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Prüfseite der Moderation, `/profile/review` (P129e).
///
/// Kein Eintrag im Profil: wer moderiert, kennt die Adresse. Ob jemand darf,
/// entscheidet allein der Server; ohne Rolle steht hier ein Satz und der Weg
/// zurück.
class CommentReviewScreen extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const CommentReviewScreen({
    required this.onClose,
    required this.onSignIn,
    super.key,
  });

  /// Der Reiter einer Liste.
  static Key queueKey(CommentQueue queue) => Key('review-${queue.name}');

  /// Der Knopf zu [decision] am Kommentar [id].
  static Key decisionKey(String id, CommentDecision decision) =>
      Key('review-$id-${decision.name}');

  /// Der Knopf, der mit Grund ablehnt oder entfernt.
  static const Key confirmKey = Key('review-confirm');

  /// Das Feld für die Notiz.
  static const Key noteKey = Key('review-note');

  /// Zurück ins Profil.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  @override
  ConsumerState<CommentReviewScreen> createState() =>
      _CommentReviewScreenState();
}

class _CommentReviewScreenState extends ConsumerState<CommentReviewScreen> {
  CommentQueue _queue = CommentQueue.pending;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String title = strings.text('comments.review.title');
    final String? account = ref.watch(commentAccountProvider);
    if (account == null) {
      return CommentPageFrame(
        title: title,
        onClose: widget.onClose,
        itemCount: 1,
        itemBuilder: (_, _) => CommentPageMessage(
          strings.text('comments.review.notAllowed'),
          buttonLabel: strings.text('auth.signIn'),
          onPressed: widget.onSignIn,
        ),
      );
    }
    final CommentReviewKey key = (account: account, queue: _queue);
    final PagedList<CommentToReview> list = ref.watch(
      commentReviewProvider(key),
    );
    final CommentReviewNotifier notifier = ref.read(
      commentReviewProvider(key).notifier,
    );
    final List<CommentToReview>? items = list.items;
    if (list.failure == CommentFailureKind.notAllowed ||
        list.failure == CommentFailureKind.notAvailableYet) {
      return CommentPageFrame(
        title: title,
        onClose: widget.onClose,
        itemCount: 1,
        itemBuilder: (_, _) => CommentPageMessage(
          strings.text(
            list.failure == CommentFailureKind.notAllowed
                ? 'comments.review.notAllowed'
                : 'comments.review.notReady',
          ),
          buttonLabel: strings.text('common.back'),
          onPressed: widget.onClose,
        ),
      );
    }
    final Widget? message = switch (items) {
      null when list.isLoading => CommentPageMessage(
        strings.text('rally.ui.loading'),
      ),
      null => CommentPageMessage(
        strings.text('comments.listFailed'),
        buttonLabel: strings.text('comments.retry'),
        onPressed: () => unawaited(notifier.reload()),
      ),
      [] => CommentPageMessage(strings.text('comments.review.empty')),
      _ => null,
    };
    final List<CommentToReview> shown = items ?? const <CommentToReview>[];
    final bool hasEnd = list.nextCursor != null;
    return CommentPageFrame(
      title: title,
      onClose: widget.onClose,
      itemCount: 1 + (message != null ? 1 : shown.length + (hasEnd ? 1 : 0)),
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return _tabs(strings);
        }
        if (message != null) {
          return message;
        }
        if (index <= shown.length) {
          final CommentToReview comment = shown[index - 1];
          return _ReviewRow(
            key: ValueKey<String>(comment.id),
            comment: comment,
            queueKey: key,
            page: this.context,
          );
        }
        return CommentListEnd(
          key: ValueKey<String?>(list.nextCursor),
          hasFailed: list.moreFailed,
          onLoad: notifier.loadMore,
        );
      },
    );
  }

  Widget _tabs(AppStrings strings) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          for (final CommentQueue queue in CommentQueue.values)
            ChoiceChip(
              key: CommentReviewScreen.queueKey(queue),
              label: ChipLabel(strings.text('comments.review.${queue.name}')),
              selected: queue == _queue,
              onSelected: (_) => setState(() => _queue = queue),
              showCheckmark: false,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selectedColor: colors.redFill,
              backgroundColor: colors.surface2,
              side: BorderSide(
                color: queue == _queue ? colors.redFill : colors.border2,
              ),
              labelStyle: FactTypography.heading.copyWith(
                fontSize: 14,
                color: queue == _queue ? Colors.white : colors.ink,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewRow extends ConsumerWidget {
  const _ReviewRow({
    required this.comment,
    required this.queueKey,
    required this.page,
    super.key,
  });

  final CommentToReview comment;
  final CommentReviewKey queueKey;

  /// Die Seite. Nach einer Entscheidung ist die Zeile weg, ein Satz darüber
  /// braucht trotzdem einen Platz.
  final BuildContext page;

  /// Was aus diesem Zustand heraus geht. Ein gelöschter steht nur wegen seiner
  /// Meldung da: „Entfernen“ zählt gegen das Konto, „Angesehen“ schließt sie.
  List<CommentDecision> get _decisions => switch (comment.state) {
    CommentState.pending => const <CommentDecision>[
      CommentDecision.approve,
      CommentDecision.reject,
    ],
    CommentState.visible || CommentState.deleted => const <CommentDecision>[
      CommentDecision.check,
      CommentDecision.remove,
    ],
    CommentState.rejected ||
    CommentState.removed => const <CommentDecision>[CommentDecision.restore],
  };

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    CommentDecision decision,
  ) async {
    if (decision.needsReason) {
      final CommentFailureKind? failure =
          await showModalBottomSheet<CommentFailureKind>(
            context: context,
            // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
            barrierLabel: MaterialLocalizations.of(
              context,
            ).modalBarrierDismissLabel,
            useRootNavigator: true,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: context.factColors.surface2,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            builder: (BuildContext context) => _ReasonSheet(
              commentId: comment.id,
              queueKey: queueKey,
              decision: decision,
            ),
          );
      if (failure != null && page.mounted) {
        await tellAboutComment(
          page,
          strings,
          _decisionFailureText(strings, failure),
        );
      }
      return;
    }
    final CommentFailureKind? failure = await ref
        .read(commentDecisionProvider.notifier)
        .decide(queueKey, comment.id, decision);
    if (failure != null && page.mounted) {
      await tellAboutComment(
        page,
        strings,
        _decisionFailureText(strings, failure),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isBusy = ref.watch(commentDecisionProvider).contains(comment.id);
    final TextStyle small = FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.4,
      color: colors.ink2,
    );
    final String? text = comment.text;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            comment.username ?? strings.text('comments.review.unnamed'),
            style: FactTypography.heading.copyWith(
              fontSize: 15,
              color: colors.ink,
            ),
          ),
          Text(
            <String>[
              comment.factTitle ?? strings.text('comments.mine.storyGone'),
              commentDateText(context, comment.createdAt),
              comment.languageCode.toUpperCase(),
            ].join(' · '),
            style: small,
          ),
          const SizedBox(height: 8),
          if (text == null) ...<Widget>[
            Text(strings.text('comments.review.deleted'), style: small),
            const SizedBox(height: 4),
          ],
          Text.rich(
            _marked(text ?? comment.reportedText ?? '', comment.hits, colors),
            locale: Locale(comment.languageCode),
            style: FactTypography.bodyText.copyWith(
              fontSize: 15,
              height: 1.45,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 6),
          if (comment.hits.isNotEmpty)
            Text(
              strings.text(
                'comments.review.hits',
                params: <String, String>{'words': comment.hits.join(', ')},
              ),
              style: small,
            ),
          if (comment.openReports > 0)
            Text(
              strings.plural('comments.review.reports', comment.openReports),
              style: small,
            ),
          if (comment.recentRefusals > 0)
            Text(
              strings.plural(
                'comments.review.refusals',
                comment.recentRefusals,
              ),
              style: small,
            ),
          Wrap(
            spacing: 20,
            children: <Widget>[
              for (final CommentDecision decision in _decisions)
                CommentTextButton(
                  key: CommentReviewScreen.decisionKey(comment.id, decision),
                  label: strings.text('comments.review.${decision.name}'),
                  isStrong: decision.needsReason,
                  onPressed: isBusy
                      ? null
                      : () =>
                            unawaited(_decide(context, ref, strings, decision)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// [text] mit hervorgehobenen Treffern der Prüfliste.
  static TextSpan _marked(String text, List<String> hits, FactColors colors) {
    if (hits.isEmpty) {
      return TextSpan(text: text);
    }
    final RegExp words = RegExp(
      hits.map(RegExp.escape).join('|'),
      caseSensitive: false,
    );
    final List<TextSpan> parts = <TextSpan>[];
    int from = 0;
    for (final RegExpMatch hit in words.allMatches(text)) {
      parts
        ..add(TextSpan(text: text.substring(from, hit.start)))
        ..add(
          TextSpan(
            text: hit[0],
            style: TextStyle(
              fontWeight: FontWeight.w700,
              backgroundColor: colors.goldSoft,
              decoration: TextDecoration.underline,
            ),
          ),
        );
      from = hit.end;
    }
    return TextSpan(children: parts..add(TextSpan(text: text.substring(from))));
  }
}

String _decisionFailureText(AppStrings strings, CommentFailureKind failure) =>
    strings.text(switch (failure) {
      CommentFailureKind.conflict => 'comments.review.conflict',
      CommentFailureKind.unclear => 'comments.review.unclear',
      CommentFailureKind.notAllowed ||
      CommentFailureKind.accountRequired => 'comments.review.notAllowed',
      CommentFailureKind.offline => 'comments.listFailed',
      _ => 'comments.failure.unexpected',
    });

/// Grund und Notiz vor dem Ablehnen oder Entfernen. Schließt sich ohne Wert,
/// wenn es klappt, mit [CommentFailureKind.conflict], wenn jemand schneller
/// war. Jeder andere Fehler steht im Blatt, die Eingabe bleibt.
class _ReasonSheet extends ConsumerStatefulWidget {
  const _ReasonSheet({
    required this.commentId,
    required this.queueKey,
    required this.decision,
  });

  final String commentId;
  final CommentReviewKey queueKey;
  final CommentDecision decision;

  @override
  ConsumerState<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends ConsumerState<_ReasonSheet> {
  final TextEditingController _note = TextEditingController();
  CommentReason? _reason;
  CommentFailureKind? _failure;

  int get _length => _note.text.trim().runes.length;

  bool get _needsNote => _reason == CommentReason.other && _length == 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final CommentFailureKind? failure = await ref
        .read(commentDecisionProvider.notifier)
        .decide(
          widget.queueKey,
          widget.commentId,
          widget.decision,
          reason: _reason,
          note: _note.text,
        );
    if (!mounted) {
      return;
    }
    if (failure == null || failure == CommentFailureKind.conflict) {
      context.pop(failure);
      return;
    }
    setState(() => _failure = failure);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isBusy = ref
        .watch(commentDecisionProvider)
        .contains(widget.commentId);
    final bool isTooLong = _length > commentNoteMaxLength;
    final bool canConfirm =
        _reason != null && !_needsNote && !isTooLong && !isBusy;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 14,
      color: colors.ink2,
    );
    // Außen und nicht als Rand der Rolle: sonst reicht sie unter die Tastatur
    // und hält für sichtbar, was dort liegt (P121, E-694).
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                strings.text('comments.review.${widget.decision.name}Title'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(strings.text('comments.review.reasonIntro'), style: body),
            const SizedBox(height: 8),
            RadioGroup<CommentReason>(
              groupValue: _reason,
              onChanged: (CommentReason? value) =>
                  setState(() => _reason = value),
              child: Column(
                children: <Widget>[
                  for (final CommentReason reason in CommentReason.values)
                    RadioListTile<CommentReason>(
                      key: Key('review-reason-${reason.wireName}'),
                      value: reason,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        commentReasonText(strings, reason),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 15,
                          color: colors.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            LabelledField(
              label: strings.text('comments.review.note'),
              field: TextField(
                key: CommentReviewScreen.noteKey,
                controller: _note,
                onChanged: (_) => setState(() {}),
                minLines: 2,
                maxLines: 5,
                scrollPadding: keyboardScrollPadding(context),
                style: FactTypography.bodyText.copyWith(color: colors.ink),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  counterText: '$_length/$commentNoteMaxLength',
                  counterStyle: FactTypography.bodyText.copyWith(
                    fontSize: 12.5,
                    color: isTooLong ? colors.redText : colors.ink2,
                  ),
                ),
              ),
            ),
            if (_needsNote) ...<Widget>[
              const SizedBox(height: 8),
              CommentNotice(strings.text('comments.review.noteNeeded')),
            ],
            if (_failure case final CommentFailureKind failure) ...<Widget>[
              const SizedBox(height: 8),
              CommentNotice(
                _decisionFailureText(strings, failure),
                isProblem: true,
              ),
            ],
            const SizedBox(height: 12),
            PrimaryButton(
              key: CommentReviewScreen.confirmKey,
              label: strings.text('comments.review.${widget.decision.name}'),
              onPressed: canConfirm ? () => unawaited(_confirm()) : null,
            ),
            TextButton(
              onPressed: isBusy ? null : () => context.pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.ink2,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.text('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}
