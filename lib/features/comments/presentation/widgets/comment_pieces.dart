/// Kleine Bausteine, die Akte, Blatt und Seiten teilen (P129).
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Ein leiser Textknopf mit voller Tippfläche.
class CommentTextButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const CommentTextButton({
    required this.label,
    required this.onPressed,
    this.isStrong = false,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// `null` sperrt ihn.
  final VoidCallback? onPressed;

  /// Rot statt grau.
  final bool isStrong;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: isStrong ? colors.redText : colors.ink2,
        minimumSize: const Size(48, 48),
        // Bündig mit dem Text darüber.
        padding: EdgeInsets.zero,
        alignment: AlignmentDirectional.centerStart,
        textStyle: FactTypography.heading.copyWith(fontSize: 14),
      ),
      child: Text(label),
    );
  }
}

/// Ein Satz, der von selbst erscheint und deshalb angesagt wird.
class CommentNotice extends StatelessWidget {
  /// Erzeugt den Satz.
  const CommentNotice(
    this.text, {
    this.isProblem = false,
    this.isAnnounced = true,
    super.key,
  });

  /// Der Satz.
  final String text;

  /// Rot statt grau.
  final bool isProblem;

  /// Ob der Vorleser ihn von selbst spricht.
  final bool isAnnounced;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      liveRegion: isAnnounced,
      child: Text(
        text,
        style: FactTypography.bodyText.copyWith(
          fontSize: 14,
          height: 1.45,
          color: isProblem ? colors.redText : colors.ink2,
        ),
      ),
    );
  }
}

/// Fragt nach und löscht dann. Scheitert es, sagt ein Dialog, dass der
/// Kommentar noch da ist.
Future<void> askToDeleteComment(
  BuildContext context,
  WidgetRef ref, {
  required String commentId,
  required int factId,
}) async {
  final AppStrings strings = ref.read(appStringsProvider);
  final bool confirmed =
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => CommentDialog(
          title: strings.text('comments.deleteTitle'),
          body: strings.text('comments.deleteBody'),
          primaryLabel: strings.text('comments.delete'),
          secondaryLabel: strings.text('common.cancel'),
        ),
      ) ??
      false;
  if (!confirmed || !context.mounted) {
    return;
  }
  final CommentFailureKind? failure = await ref
      .read(commentDeletionProvider.notifier)
      .delete(commentId, factId);
  if (failure == null || !context.mounted) {
    return;
  }
  await tellAboutComment(
    context,
    strings,
    strings.text('comments.deleteFailed'),
  );
}

/// Sagt [message] mit „Schließen“.
Future<void> tellAboutComment(
  BuildContext context,
  AppStrings strings,
  String message,
) => showDialog<bool>(
  context: context,
  useRootNavigator: true,
  builder: (BuildContext context) =>
      CommentDialog(body: message, primaryLabel: strings.text('common.close')),
);

/// Ein schlichter Dialog, `true` für den Hauptknopf.
class CommentDialog extends StatelessWidget {
  /// Erzeugt den Dialog.
  const CommentDialog({
    required this.body,
    required this.primaryLabel,
    this.title,
    this.secondaryLabel,
    super.key,
  });

  /// Der Hauptknopf.
  static const Key primaryKey = Key('comment-dialog-primary');

  /// Der Titel, wenn es etwas zu entscheiden gibt.
  final String? title;

  /// Der Satz.
  final String body;

  /// Beschriftung des Hauptknopfs.
  final String primaryLabel;

  /// Beschriftung des zweiten Knopfs.
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Dialog(
      backgroundColor: colors.surface2,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: colors.border2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (title case final String title) ...<Widget>[
                Text(
                  title,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 20,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                body,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink2,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                key: primaryKey,
                label: primaryLabel,
                onPressed: () => context.pop(true),
              ),
              if (secondaryLabel case final String label)
                TextButton(
                  onPressed: () => context.pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.ink2,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(label),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lädt nach, sobald es ins Bild kommt, und bietet nach einem Fehler einen
/// Knopf an.
class CommentListEnd extends ConsumerStatefulWidget {
  /// Erzeugt das Ende der Liste.
  const CommentListEnd({
    required this.hasFailed,
    required this.onLoad,
    super.key,
  });

  /// Der Knopf nach einem Fehler.
  static const Key retryKey = Key('comments-more-retry');

  /// Ob das Nachladen zuletzt scheiterte.
  final bool hasFailed;

  /// Lädt die nächste Seite.
  final Future<void> Function() onLoad;

  @override
  ConsumerState<CommentListEnd> createState() => _CommentListEndState();
}

class _CommentListEndState extends ConsumerState<CommentListEnd> {
  @override
  void initState() {
    super.initState();
    if (!widget.hasFailed) {
      // Nach dem Bild: im Aufbau darf sich kein Provider ändern.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(widget.onLoad());
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: widget.hasFailed
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CommentNotice(strings.text('comments.loadFailed')),
                CommentTextButton(
                  key: CommentListEnd.retryKey,
                  label: strings.text('comments.retry'),
                  isStrong: true,
                  onPressed: () => unawaited(widget.onLoad()),
                ),
              ],
            )
          : Text(
              strings.text('rally.ui.loading'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                color: context.factColors.ink2,
              ),
            ),
    );
  }
}
