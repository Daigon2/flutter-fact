import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine eigene Geschichte lesen, so wie sie eingereicht wurde (P107).
///
/// Kein Fakt: nichts zu sammeln, kein Audio, keine Reaktionen. Wer nicht (mehr)
/// angemeldet ist, sieht nichts davon.
class MyStoryPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const MyStoryPage({
    required this.submissionId,
    required this.preview,
    required this.onClose,
    required this.onRevise,
    super.key,
  });

  /// Welche.
  final String submissionId;

  /// Die Geschichte, wie die Fakt-Seite sie zeigt.
  final Widget Function(MyStory story) preview;

  /// Zurück.
  final VoidCallback onClose;

  /// Eine zurückgegebene überarbeiten.
  final VoidCallback onRevise;

  /// „Überarbeiten“.
  static const Key reviseKey = Key('my-story-revise');

  /// Noch einmal laden.
  static const Key retryKey = Key('my-story-retry');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(creatorAccountProvider);
    final AppStrings strings = ref.watch(appStringsProvider);
    final ({String account, String id}) key = (
      account: account ?? '',
      id: submissionId,
    );
    final AsyncValue<MyStory>? loaded = account == null
        ? null
        : ref.watch(myStoryProvider(key));
    final MyStory? story = loaded?.value;
    if (story == null) {
      final bool isLoading = loaded?.isLoading ?? false;
      return CreatorStop(
        balloon: CreatorBalloon(headSize: isCreatorTight(context) ? 48 : 84),
        title: isLoading ? null : strings.text('creator.story.failedTitle'),
        body: isLoading ? null : strings.text('creator.story.failed'),
        backLabel: strings.text('common.back'),
        onBack: onClose,
        actions: <Widget>[
          if (loaded != null && !isLoading)
            PrimaryButton(
              key: retryKey,
              label: strings.text('creator.locationRetry'),
              onPressed: () => ref.invalidate(myStoryProvider(key)),
            ),
        ],
      );
    }
    return CreatorStatusBar(
      child: Scaffold(
        body: CreatorReading(
          preview: preview(story),
          below: _state(context, strings, story),
          backLabel: strings.text('common.back'),
          closeLabel: strings.text('common.close'),
          onBack: onClose,
          footer: story.state == SubmissionState.rejected
              ? PrimaryButton(
                  key: reviseKey,
                  label: strings.text('creator.story.revise'),
                  onPressed: onRevise,
                )
              : null,
        ),
      ),
    );
  }

  Widget _state(BuildContext context, AppStrings strings, MyStory story) {
    final FactColors colors = context.factColors;
    final String? note = story.reviewNote;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(color: colors.border2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            StoryStateLine(story.state),
            const SizedBox(height: 4),
            Text(
              strings.text('creator.state.${story.state.name}'),
              style: creatorText(colors),
            ),
            if (note != null) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                strings.text('creator.story.note'),
                style: creatorQuestion(colors),
              ),
              const SizedBox(height: 4),
              Text(
                note,
                style: creatorText(colors, 16).copyWith(color: colors.ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
