import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo eine eigene Geschichte gerade ist: ein farbiger Punkt und ein Wort.
///
/// Die Schrift bleibt dunkel; das Grün und Gelb der Quelle hält als Schrift auf
/// Creme keine 4,5 : 1 (E-169).
class StoryStateLine extends ConsumerWidget {
  /// Zu [state].
  const StoryStateLine(this.state, {this.isTakenDown = false, super.key});

  /// Der Zustand.
  final SubmissionState state;

  /// Ob eine freigegebene nicht mehr auf der Karte steht (P121, E-653).
  final bool isTakenDown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    final ({String key, Color tone}) look = _look(colors);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          // Auf Höhe der ersten Zeile, auch wenn das Wort umbricht.
          padding: EdgeInsets.only(
            top: MediaQuery.textScalerOf(context).scale(14) * 1.3 / 2 - 4,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: look.tone),
            child: const SizedBox.square(dimension: 8),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: KeepWordsWhole(
            child: Text(
              ref.watch(appStringsProvider).text(look.key),
              style: FactTypography.heading.copyWith(
                fontSize: 14,
                height: 1.3,
                color: colors.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }

  ({String key, Color tone}) _look(FactColors colors) => switch (state) {
    SubmissionState.draft => (key: 'wallet.myStoryDraft', tone: colors.ink3),
    SubmissionState.submitted => (key: 'creator.sent.tag', tone: colors.gold),
    SubmissionState.approved when isTakenDown => (
      key: 'wallet.myStoryTakenDown',
      tone: colors.ink3,
    ),
    SubmissionState.approved => (
      key: 'wallet.myStoryApproved',
      tone: const Color(0xFF10B981),
    ),
    SubmissionState.rejected => (
      key: 'wallet.myStoryRejected',
      tone: colors.red,
    ),
    SubmissionState.withdrawn => (
      key: 'wallet.myStoryWithdrawn',
      tone: colors.ink3,
    ),
  };
}
