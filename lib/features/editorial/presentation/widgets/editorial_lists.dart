import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/editorial/application/editorial_decisions.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Titel einer Geschichte, oder dass sie keinen lesbaren hat.
String storyTitle(AppStrings strings, OpenStory story) =>
    switch (story.original?.title) {
      final String title when title.isNotEmpty => title,
      _ => strings.text('editorial.untitled'),
    };

/// Woran man ein Foto erkennt: am Titel seiner Geschichte. Kennt ihn dieses
/// Gerät nicht, sagt ihn auch der Server nicht (D99).
String photoTitle(AppStrings strings, OpenStory? story) => story == null
    ? strings.text('editorial.photo.ofUnknown')
    : strings.text(
        'editorial.photo.of',
        params: <String, String>{'title': storyTitle(strings, story)},
      );

/// „seit 3 Tagen · Göttingen“.
String storyMeta(AppStrings strings, OpenStory story, DateTime now) => <String>[
  waitingSinceText(strings, story.submittedAt, now),
  ?(story.cityForMap ?? story.city)?.name,
].join(' · ');

/// Die älteste offene Geschichte auf der Übersicht.
class StoryTeaser extends ConsumerWidget {
  /// Erzeugt sie.
  const StoryTeaser({
    required this.story,
    required this.parts,
    required this.onTap,
    super.key,
  });

  /// Welche.
  final OpenStory story;

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Lesen.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Locale? locale = switch (story.original?.languageCode) {
      final String code => Locale(code),
      null => null,
    };
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: colors.border2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!hasEditorialLargeText(context)) ...<Widget>[
                  ExcludeSemantics(
                    child: parts.categoryBadge(story.categoryId, 44),
                  ),
                  const SizedBox(height: 12),
                ],
                KeepWordsWhole(
                  child: Text(
                    storyTitle(strings, story),
                    locale: locale,
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 19,
                      height: 1.2,
                      color: colors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                WholeWordText(
                  storyMeta(
                    strings,
                    story,
                    ref.watch(editorialClockProvider)(),
                  ),
                  style: editorialText(colors, 13.5),
                ),
                if (story.original case final StoryText text
                    when !hasEditorialLargeText(context)) ...<Widget>[
                  const SizedBox(height: 10),
                  // Der Anfang genügt, beim Lesen steht sie ganz da.
                  Text(
                    text.body,
                    locale: locale,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: editorialText(colors),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Geschichte in der Liste.
class StoryRow extends ConsumerWidget {
  /// Erzeugt sie.
  const StoryRow({
    required this.story,
    required this.parts,
    required this.onTap,
    super.key,
  });

  /// Welche.
  final OpenStory story;

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Öffnen.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return EditorialRow(
      title: storyTitle(strings, story),
      subtitle: storyMeta(strings, story, ref.watch(editorialClockProvider)()),
      leading: parts.categoryBadge(story.categoryId, 36),
      onTap: onTap,
    );
  }
}

/// Eine Entscheidung und was aus ihr wurde.
class DecisionCard extends ConsumerWidget {
  /// Erzeugt sie.
  const DecisionCard({
    required this.decision,
    required this.onUndo,
    required this.onRetry,
    super.key,
  });

  /// Welche.
  final EditorialDecision decision;

  /// Zurücknehmen, solange sie noch hier liegt.
  final VoidCallback onUndo;

  /// Noch einmal abschicken.
  final VoidCallback onRetry;

  /// Ob ein zweiter Versuch mit denselben Angaben anders ausgehen kann.
  bool get _canRetry => switch (decision.failure) {
    EditorialFailureKind.offline ||
    EditorialFailureKind.unexpected ||
    EditorialFailureKind.notAllowed ||
    EditorialFailureKind.notAvailableYet => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final EditorialDecision decision = this.decision;
    final bool isHeld = decision.state == DecisionState.held;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          WholeWordText(
            decisionTitle(strings, decision),
            style: FactTypography.heading.copyWith(
              fontSize: 16,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Semantics(
            container: true,
            liveRegion: true,
            child: WholeWordText(
              decisionStateText(strings, decision),
              style: editorialText(colors).copyWith(
                color: decision.state == DecisionState.failed
                    ? colors.redText
                    : null,
              ),
            ),
          ),
          if (decision case StoryDecision(
            :final String note,
          ) when note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            StoryWords(note, style: editorialText(colors, 14)),
          ],
          if (decision.canUndo || decision.isOpenAgain)
            Wrap(
              spacing: 8,
              children: <Widget>[
                if (decision.isOpenAgain && _canRetry)
                  EditorialQuietButton(
                    key: EditorialKeys.retry,
                    label: strings.text('editorial.sendAgain'),
                    onPressed: onRetry,
                  ),
                if (decision.canUndo)
                  EditorialQuietButton(
                    key: EditorialKeys.undo,
                    label: strings.text(
                      isHeld ? 'editorial.undo' : 'editorial.reopen',
                    ),
                    onPressed: onUndo,
                  ),
              ],
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Worum es in [decision] geht.
String decisionTitle(AppStrings strings, EditorialDecision decision) =>
    switch (decision) {
      StoryDecision(:final OpenStory story) => storyTitle(strings, story),
      PhotoDecision(:final OpenStory? story) => photoTitle(strings, story),
    };

/// Wie es um [decision] steht.
String decisionStateText(AppStrings strings, EditorialDecision decision) {
  final bool isPhoto = decision is PhotoDecision;
  if (decision.state == DecisionState.failed) {
    final EditorialFailureKind? kind = decision.failure;
    return <String>[
      strings.text(
        isPhoto &&
                (kind == EditorialFailureKind.gone ||
                    kind == EditorialFailureKind.refused)
            ? 'editorial.photo.failure.${kind!.name}'
            : 'editorial.failure.${kind?.name}',
      ),
      if (decision case PhotoDecision(
        :final ReviewPhotoState now,
      ) when now != ReviewPhotoState.uploaded)
        strings.text('editorial.photo.now.${now.name}'),
    ].join(' ');
  }
  final String way = switch (decision) {
    _ when decision.state == DecisionState.sending => 'state.approve',
    StoryDecision(isApproval: true) => 'state.approve',
    StoryDecision() => 'state.back',
    PhotoDecision(:final PhotoReview review) =>
      'photo.state.${review.action.name}',
  };
  return strings.text('editorial.$way.${decision.state.name}');
}

/// Der Hinweis zu [decision] über den Knöpfen, solange sie noch hier liegt oder
/// gescheitert ist.
String decisionNotice(AppStrings strings, EditorialDecision decision) {
  final bool isHeld = decision.state == DecisionState.held;
  final String outcome = decision.failure == EditorialFailureKind.gone
      ? 'gone'
      : 'failed';
  return switch (decision) {
    StoryDecision(:final OpenStory story) => strings.text(
      switch ((isHeld, decision.isApproval, decision.photo?.action)) {
        (false, _, _) => 'editorial.held.$outcome',
        (true, false, _) => 'editorial.held.back',
        (true, true, null) => 'editorial.held.approve',
        (true, true, PhotoAction.approve) => 'editorial.photo.held.with',
        (true, true, _) => 'editorial.photo.held.without',
      },
      params: <String, String>{'title': storyTitle(strings, story)},
    ),
    PhotoDecision(:final PhotoReview review) => strings.text(
      'editorial.photo.held.${isHeld ? review.action.name : outcome}',
    ),
  };
}
