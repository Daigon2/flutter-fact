import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_name_card.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_photo_remove.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_remove.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine eigene Geschichte lesen: so, wie sie eingereicht wurde (P107), und nach
/// der Freigabe so, wie alle sie lesen (P121, E-659).
///
/// Kein Fakt: nichts zu sammeln, kein Audio, keine Herzen. Wer nicht (mehr)
/// angemeldet ist, sieht nichts davon.
class MyStoryPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const MyStoryPage({
    required this.submissionId,
    required this.preview,
    required this.onClose,
    required this.onRevise,
    required this.onContinue,
    required this.onOpen,
    this.conversation,
    super.key,
  });

  /// Welche.
  final String submissionId;

  /// Die Geschichte, wie die Fakt-Seite sie zeigt, mit dem Namen darunter, wenn
  /// er dabeisteht.
  final Widget Function(MyStory story, String? author) preview;

  /// Zurück.
  final VoidCallback onClose;

  /// Eine zurückgegebene überarbeiten.
  final VoidCallback onRevise;

  /// Eine nie abgeschickte weiterschreiben.
  final VoidCallback onContinue;

  /// Die neuere Fassung öffnen.
  final ValueChanged<String> onOpen;

  /// Die Kommentare zum Fakt, zu dem sie nach der Freigabe wurde (P129d).
  final Widget? Function(int factId, String? categoryId)? conversation;

  /// „Überarbeiten“.
  static const Key reviseKey = Key('my-story-revise');

  /// „Neuere Fassung ansehen“.
  static const Key newerKey = Key('my-story-newer');

  /// „Weiterschreiben“.
  static const Key continueKey = Key('my-story-continue');

  /// „Löschen“.
  static const Key removeKey = Key('my-story-remove');

  /// „Foto entfernen“.
  static const Key removePhotoKey = Key('my-story-remove-photo');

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
              onPressed: () => ref
                  .read(loadRecoveryProvider)
                  .retryNow(also: myStoryProvider(key)),
            ),
        ],
      );
    }
    // Eine verworfene Fassung zählt nicht, auch bevor der Server es weiß.
    final StorySuccessor? newer =
        ref.watch(creatorDiscardsProvider).contains(story.revisedBy?.id)
        ? null
        : story.revisedBy;
    final StoryNameChoice name = ref.watch(storyNameProvider(key));
    final bool canName = canChooseStoryName(
      ref,
      isChosen: story.showsAuthorName || name.isShown,
    );
    final bool isHidden = ref.watch(storyNameHiddenProvider(key));
    return CreatorStatusBar(
      child: Scaffold(
        body: CreatorReading(
          preview: preview(
            story.asPublished,
            canName && name.isShown && !isHidden
                ? ref.watch(creatorUsernameProvider).value
                : null,
          ),
          below: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _state(
                context,
                strings,
                story,
                isRevised: newer != null,
                photo: ref.watch(myStoryPhotosProvider)[submissionId],
              ),
              if (story.factId case final int factId
                  when canName &&
                      story.state == SubmissionState.approved) ...<Widget>[
                const SizedBox(height: 12),
                _name(ref, strings, key, name, factId, isHidden: isHidden),
              ],
              if (story.factId case final int factId
                  when story.state == SubmissionState.approved)
                ?conversation?.call(factId, story.asPublished.categoryId),
            ],
          ),
          backLabel: strings.text('common.back'),
          closeLabel: strings.text('common.close'),
          onBack: onClose,
          footer: switch (story.state) {
            SubmissionState.rejected when newer != null => PrimaryButton(
              key: newerKey,
              label: strings.text('creator.story.newer'),
              onPressed: () => onOpen(newer.id),
            ),
            SubmissionState.rejected => PrimaryButton(
              key: reviseKey,
              label: strings.text('creator.story.revise'),
              onPressed: onRevise,
            ),
            SubmissionState.draft => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PrimaryButton(
                  key: continueKey,
                  label: strings.text('creator.entry.keep'),
                  onPressed: onContinue,
                ),
                const SizedBox(height: 4),
                CreatorQuietButton(
                  key: removeKey,
                  label: strings.text('creator.story.remove'),
                  onPressed: () => unawaited(_remove(context, ref)),
                ),
              ],
            ),
            _ => null,
          },
        ),
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    if (await removeStory(context, ref, submissionId) && context.mounted) {
      onClose();
    }
  }

  Widget _name(
    WidgetRef ref,
    AppStrings strings,
    ({String account, String id}) key,
    StoryNameChoice name,
    int factId, {
    required bool isHidden,
  }) {
    void choose(bool isShown) => reportDetached(
      ref
          .read(storyNameProvider(key).notifier)
          .choose(factId: factId, isShown: isShown),
      origin: 'creator.my_story.name',
    );
    return StoryNameCard(
      isShown: name.isShown,
      isHidden: isHidden,
      onChanged: name.isSaving ? null : choose,
      detail: strings.text('creator.byline.after'),
      warnsOfBlock: true,
      trouble: switch (name.trouble) {
        StoryNameTrouble.unsure => strings.text('creator.byline.unsure'),
        StoryNameTrouble.refused => strings.text('creator.byline.refused'),
        null => null,
      },
      onRetry: name.trouble == StoryNameTrouble.unsure
          ? () => choose(name.isShown)
          : null,
    );
  }

  Widget _state(
    BuildContext context,
    AppStrings strings,
    MyStory story, {
    required bool isRevised,
    required SubmissionPhoto? photo,
  }) {
    final FactColors colors = context.factColors;
    final String? note = story.reviewNote ?? story.takenDown?.reason;
    final SubmissionPhoto? sent = story.state == SubmissionState.draft
        ? null
        : photo;
    final String state = isRevised
        ? 'revised'
        : story.takenDown != null
        ? 'takenDown'
        : story.published == null
        ? story.state.name
        : story.isEdited
        ? 'edited'
        : 'live';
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
            StoryStateLine(story.state, isTakenDown: story.takenDown != null),
            if (sent != null) StoryPhotoLine(sent),
            const SizedBox(height: 4),
            KeepWordsWhole(
              child: Text(
                strings.text('creator.state.$state'),
                style: creatorText(colors),
              ),
            ),
            if (note != null) ...<Widget>[
              const SizedBox(height: 14),
              KeepWordsWhole(
                child: Text(
                  strings.text('creator.story.note'),
                  style: creatorQuestion(colors),
                ),
              ),
              const SizedBox(height: 4),
              CreatorNote(
                child: Text(
                  note,
                  style: creatorText(colors, 16).copyWith(color: colors.ink),
                ),
              ),
            ],
            if (sent != null && sent.state.canWithdraw)
              RemoveStoryPhotoButton(sent, key: removePhotoKey),
          ],
        ),
      ),
    );
  }
}
