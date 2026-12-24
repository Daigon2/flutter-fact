import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/comments/application/comment_composer.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/comment_text.dart';
import 'package:fact_app/features/comments/presentation/comment_texts.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Feld mit dem Pfeil, `screen-fact.jsx:751-775`, und darunter der eine
/// Satz, der gerade zählt.
class CommentField extends ConsumerStatefulWidget {
  /// Erzeugt das Feld.
  const CommentField({
    required this.factId,
    required this.page,
    required this.onSignIn,
    required this.onPickName,
    super.key,
  });

  /// Das Eingabefeld.
  static const Key inputKey = Key('comment-input');

  /// Der Pfeil.
  static const Key sendKey = Key('comment-send');

  /// „Noch einmal senden“ nach einer verlorenen Antwort.
  static const Key sendAgainKey = Key('comment-send-again');

  /// „Noch einmal“ für den Abgleich der Sammlung.
  static const Key resyncKey = Key('comment-resync');

  /// Der Zähler ab 400 Zeichen.
  static const Key counterKey = Key('comment-counter');

  /// Zu welcher Geschichte.
  final int factId;

  /// Was der Server erlaubt.
  final CommentPage page;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  /// Lässt einen Benutzernamen wählen. `true`, wenn danach einer dasteht.
  final Future<bool> Function() onPickName;

  @override
  ConsumerState<CommentField> createState() => _CommentFieldState();
}

class _CommentFieldState extends ConsumerState<CommentField> {
  final TextEditingController _controller = TextEditingController();

  /// Unter einer anderen Seite ist er aus.
  bool _isVisible = false;

  /// Verhindert die zweite Namenswahl, solange die erste offen ist.
  bool _isPickingName = false;

  CommentKey get _key =>
      (account: ref.read(commentAccountProvider), factId: widget.factId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool isVisible = TickerMode.valuesOf(context).enabled;
    if (isVisible && !_isVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _comeBack());
    }
    _isVisible = isVisible;
  }

  /// Wer ohne Konto von der Anmeldung zurückkommt, hat sie abgebrochen. Ein
  /// Entwurf geht dann nicht mehr an das nächste Konto, das sich hier anmeldet.
  void _comeBack() {
    if (mounted &&
        ref.read(commentAccountProvider) == null &&
        ref.read(commentSignInProvider) == widget.factId) {
      ref.read(commentSignInProvider.notifier).done();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final CommentKey key = _key;
    final CommentComposer composer = ref.read(commentComposerProvider(key));
    if (composer.isSending ||
        _isPickingName ||
        composer.sent == null && checkCommentText(composer.text) != null) {
      return;
    }
    if (key.account == null) {
      ref.read(commentSignInProvider.notifier).leaveFrom(widget.factId);
      widget.onSignIn();
      return;
    }
    final CommentComposerNotifier notifier = ref.read(
      commentComposerProvider(key).notifier,
    );
    if (composer.sent == null && _needsName) {
      _isPickingName = true;
      try {
        if (!await widget.onPickName() || !mounted || _key != key) {
          return;
        }
      } finally {
        _isPickingName = false;
      }
      ref.read(commentReloadsProvider.notifier).request();
    }
    await notifier.send();
  }

  bool get _needsName =>
      widget.page.permission.refusal == CommentFailureKind.usernameRequired &&
      ref.read(commentOwnNameProvider) == null;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final CommentKey key = (
      account: ref.watch(commentAccountProvider),
      factId: widget.factId,
    );
    final CommentComposer composer = ref.watch(commentComposerProvider(key));
    if (_controller.text != composer.text) {
      _controller.text = composer.text;
    }
    final CommentFailureKind? refusal = switch (widget.page.permission) {
      // Beides klärt sich erst beim Senden, das Feld bleibt offen.
      CommentPermission(
        refusal: CommentFailureKind.accountRequired ||
            CommentFailureKind.usernameRequired,
      ) =>
        null,
      final CommentPermission other => other.refusal,
    };
    final bool showsField =
        refusal != CommentFailureKind.factArchived || composer.text.isNotEmpty;
    final CommentTextIssue? issue = checkCommentText(composer.text);
    final bool canSend = refusal == null && issue == null && !composer.isLocked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showsField)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: _input(
                  strings,
                  composer,
                  key,
                  isOpen: refusal == null && !composer.isLocked,
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(
                key: CommentField.sendKey,
                label: strings.text('fact.sendComment'),
                isSending: composer.isSending,
                onTap: canSend ? () => unawaited(_send()) : null,
              ),
            ],
          ),
        ..._below(context, strings, composer, refusal, issue),
      ],
    );
  }

  Widget _input(
    AppStrings strings,
    CommentComposer composer,
    CommentKey key, {
    required bool isOpen,
  }) {
    final FactColors colors = context.factColors;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    return TextField(
      key: CommentField.inputKey,
      controller: _controller,
      enabled: isOpen,
      minLines: 1,
      maxLines: 5,
      // Mit `multiline` gäbe es auf Android keine Taste zum Senden.
      keyboardType: TextInputType.text,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.send,
      // Pfeil und Satz darunter sollen nicht hinter der Tastatur liegen.
      scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      onChanged: (String text) => unawaited(
        ref.read(commentComposerProvider(key).notifier).write(text),
      ),
      // Sonst schließt die Tastatur bei einem Text, der so nicht geht.
      onEditingComplete: () {},
      onSubmitted: (_) => unawaited(_send()),
      style: FactTypography.bodyText.copyWith(
        fontSize: 16,
        color: isOpen ? colors.ink : colors.ink2,
      ),
      decoration: InputDecoration(
        hintText: strings.text('fact.addComment'),
        hintMaxLines: 3,
        hintStyle: FactTypography.bodyText.copyWith(
          fontSize: 16,
          color: colors.ink3Text,
        ),
        filled: true,
        fillColor: colors.surface2,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: border(colors.border2),
        disabledBorder: border(colors.border),
        focusedBorder: border(colors.red),
      ),
    );
  }

  /// Zähler und Satz unter dem Feld. Immer höchstens ein Problem: das, was
  /// gerade zuerst zu lösen ist.
  List<Widget> _below(
    BuildContext context,
    AppStrings strings,
    CommentComposer composer,
    CommentFailureKind? refusal,
    CommentTextIssue? issue,
  ) {
    final int length = commentLength(composer.text);
    final CommentPage page = widget.page;
    String sentence(CommentFailureKind kind, {DateTime? until}) =>
        commentFailureText(
          context,
          strings,
          kind,
          until: until,
          now: page.serverTime,
        );
    final Widget? notice;
    if (composer.isUnclear) {
      notice = _withButton(
        strings.text('comments.failure.unclear'),
        key: CommentField.sendAgainKey,
        label: strings.text('comments.sendAgain'),
        onPressed: () => unawaited(_send()),
      );
    } else if (refusal == CommentFailureKind.notCollected &&
        ref.watch(commentCollectedHereProvider(widget.factId))) {
      notice = _withButton(
        strings.text('comments.failure.syncing'),
        key: CommentField.resyncKey,
        label: strings.text('comments.retry'),
        // Läuft er schon, wäre der zweite Anstoß ein zweiter Abgleich.
        onPressed: ref.watch(commentCollectionSyncingProvider)
            ? null
            : ref.read(commentResyncProvider),
      );
    } else if (refusal != null) {
      notice = CommentNotice(sentence(refusal, until: page.permission.until));
    } else if (composer.failure case final CommentFailure failure) {
      notice = CommentNotice(
        sentence(failure.kind, until: failure.until),
        isProblem: true,
      );
    } else if (issue == CommentTextIssue.link) {
      notice = CommentNotice(sentence(CommentFailureKind.link));
    } else if (issue == CommentTextIssue.tooLong) {
      notice = CommentNotice(
        sentence(CommentFailureKind.badLength),
        isProblem: true,
      );
    } else if (page.permission.refusal == CommentFailureKind.usernameRequired &&
        ref.watch(commentOwnNameProvider) == null) {
      notice = CommentNotice(sentence(CommentFailureKind.usernameRequired));
    } else if (composer.posted case final PostedComment posted
        when posted.state == CommentState.visible) {
      notice = CommentNotice(
        <String>[
          strings.text('comments.live'),
          if (posted.creditedCoins > 0)
            strings.plural('comments.credited', posted.creditedCoins),
        ].join(' '),
      );
    } else if (page.coinsPossible) {
      notice = Text(
        strings.text('comments.coinsHint'),
        style: FactTypography.bodyText.copyWith(
          fontSize: 13,
          color: context.factColors.ink2,
        ),
      );
    } else {
      notice = null;
    }
    return <Widget>[
      if (length >= commentCounterFrom)
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 56),
          child: Text(
            '$length/$commentMaxLength',
            key: CommentField.counterKey,
            textAlign: TextAlign.right,
            semanticsLabel: strings.text(
              'comments.counterAria',
              params: <String, String>{'n': '$length', 'max': '500'},
            ),
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              color: length > commentMaxLength
                  ? context.factColors.redText
                  : context.factColors.ink3Text,
            ),
          ),
        ),
      if (notice != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: notice),
    ];
  }

  Widget _withButton(
    String text, {
    required Key key,
    required String label,
    required VoidCallback? onPressed,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      CommentNotice(text),
      CommentTextButton(
        key: key,
        label: label,
        isStrong: true,
        onPressed: onPressed,
      ),
    ],
  );
}

/// Der rote Pfeil, `screen-fact.jsx:768-774`.
class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.label,
    required this.isSending,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isSending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isOff = onTap == null && !isSending;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: isOff ? colors.surface3 : colors.redFill,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: isSending
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                        // Ohne Bewegung ein stehender Bogen.
                        value: MediaQuery.disableAnimationsOf(context)
                            ? 0.7
                            : null,
                      ),
                    )
                  : Icon(
                      Icons.arrow_forward_rounded,
                      size: 24,
                      color: isOff ? colors.ink3Text : Colors.white,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
