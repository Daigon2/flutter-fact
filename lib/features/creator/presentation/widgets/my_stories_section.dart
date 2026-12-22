import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Meine Geschichten“ im Reisebuch (P66), `screen-wallet.jsx:1134-1166`.
///
/// Wie in der Quelle nur zu sehen, wenn es etwas gibt, und ohne Tipp. Anders
/// als dort kommt die Liste vom Server (`list_my_submissions`) statt aus dem
/// Gerätespeicher, und der Zustand ist der echte: die Quelle zeigte „In
/// Prüfung“, bis ein lokales Feld umsprang, das nie jemand umstellte (E-175).
/// Kommt jemand vom Abschicken ([creatorStoriesRequestProvider]), rückt der
/// Abschnitt ins Bild, sobald die Liste da ist.
/// Ohne Münzversprechen: eine Belohnung für freigegebene Geschichten gibt es
/// auf dem Server nicht (`20261023124500_discovery_rewards.sql:3`).
class MyStoriesSection extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const MyStoriesSection({super.key});

  /// Eine Zeile.
  static Key rowKey(String id) => Key('my-story-$id');

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<MySubmission>?> mine = ref.watch(
      mySubmissionsProvider,
    );
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<MySubmission>? stories = mine.value;
    if (ref.watch(creatorStoriesRequestProvider) && !mine.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !ref.read(creatorStoriesRequestProvider)) {
          return;
        }
        ref.read(creatorStoriesRequestProvider.notifier).done();
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: 0.1,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: creatorCurve,
          ),
        );
      });
    }
    if (mine.hasError && stories == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
        child: Text(
          strings.text('wallet.myStoriesFailed'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            color: colors.ink2,
          ),
        ),
      );
    }
    if (stories == null || stories.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Row(
              children: <Widget>[
                Text(
                  strings.text('wallet.myStoriesLabel').toUpperCase(),
                  style: FactTypography.mono.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: colors.ink2,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Container(height: 1, color: colors.border)),
                const SizedBox(width: 8),
                Text(
                  '${stories.length}',
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < stories.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            _row(strings, colors, stories[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(AppStrings strings, FactColors colors, MySubmission story) {
    final ({String key, Color tone}) badge = _badge(colors, story.state);
    final String? note = story.reviewNote;
    return Container(
      key: rowKey(story.id),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: _radius,
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: <Widget>[
          const ExcludeSemantics(
            child: Text('✏️', style: TextStyle(fontSize: 20, height: 1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  story.title ?? strings.text('wallet.myStoryUntitled'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    height: 1.2,
                    color: colors.ink,
                  ),
                ),
                if (note != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    note,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 12,
                      color: colors.ink2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                badge.tone.withValues(alpha: 0.12),
                colors.surface,
              ),
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              border: Border.all(color: badge.tone),
            ),
            child: Text(
              strings.text(badge.key),
              style: FactTypography.heading.copyWith(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Text und Randfarbe je Zustand. Die Schrift bleibt dunkel; das Grün und
  /// Gelb der Quelle hält als Schrift auf Creme keine 4,5 : 1 (E-169).
  static ({String key, Color tone}) _badge(
    FactColors colors,
    SubmissionState state,
  ) => switch (state) {
    SubmissionState.draft => (key: 'wallet.myStoryDraft', tone: colors.border2),
    SubmissionState.submitted => (
      key: 'wallet.myStoryPending',
      tone: colors.gold,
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
      tone: colors.border2,
    ),
  };
}
