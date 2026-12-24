import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart'
    show creatorCategoryIds;
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_remarks.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/translation_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_texts_form.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was andere Features beisteuern. Die App setzt es ein (Regeln 8 und 18).
class EditorialParts {
  /// Erzeugt sie.
  const EditorialParts({
    required this.map,
    required this.categoryBadge,
    required this.preview,
    required this.nearbyStory,
  });

  /// Eine stehende Karte mit Nadel.
  final Widget Function(double latitude, double longitude) map;

  /// Das runde Zeichen einer Kategorie, grau ohne.
  final Widget Function(String? categoryId, double size) categoryBadge;

  /// Die Geschichte, wie sie auf ihrer Seite steht.
  final Widget Function(
    StoryText text,
    String source,
    String? categoryId,
    String? author,
  )
  preview;

  /// Titel und Text einer Geschichte, die schon auf der Karte steht.
  final Widget Function(int factId) nearbyStory;
}

/// Woran Tests die Knöpfe erkennen.
abstract final class EditorialKeys {
  /// „Anfangen“ oder „Weitermachen“.
  static const Key begin = Key('editorial-begin');

  /// „Alle ansehen“.
  static const Key all = Key('editorial-all');

  /// „Zuletzt entschieden“.
  static const Key decided = Key('editorial-decided');

  /// „Später“.
  static const Key later = Key('editorial-later');

  /// „Zurückgeben“.
  static const Key giveBack = Key('editorial-give-back');

  /// „Nehmen“.
  static const Key take = Key('editorial-take');

  /// „Original kopieren“.
  static const Key copy = Key('editorial-copy');

  /// „Übersetzung einfügen“.
  static const Key paste = Key('editorial-paste');

  /// „Lieber selbst schreiben“.
  static const Key write = Key('editorial-write');

  /// „Passt so“.
  static const Key fits = Key('editorial-fits');

  /// „Auf die Karte“.
  static const Key publish = Key('editorial-publish');

  /// „Ausbessern“.
  static const Key fix = Key('editorial-fix');

  /// „Noch einmal schicken“.
  static const Key retry = Key('editorial-retry');

  /// „Rückgängig“ in der Liste.
  static const Key undo = Key('editorial-undo');

  /// Der Schalter zum Namen der Stelle.
  static const Key place = Key('editorial-place');

  /// Eine Geschichte in der Liste.
  static Key story(String id) => Key('editorial-story-$id');

  /// Eine Kategorie.
  static Key category(String id) => Key('editorial-category-$id');

  /// Wie gern Rundgang und Jagd vorbeikommen.
  static Key quality(int value) => Key('editorial-quality-$value');

  /// Die Sprache im letzten Blick.
  static Key language(String code) => Key('editorial-language-$code');

  /// Eine Geschichte in der Nähe.
  static Key nearby(int factId) => Key('editorial-nearby-$factId');
}

/// Ein Absatz in der Sprache der App.
class EditorialBody extends StatelessWidget {
  /// Erzeugt ihn.
  const EditorialBody(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) =>
      WholeWordText(text, style: editorialText(context.factColors, 16));
}

/// „Englisch“, in der Sprache der App.
String _languageName(AppStrings strings, String code) =>
    strings.text('editorial.language.$code');

/// Eine eingereichte Geschichte zum Lesen: erst, was auffällt, dann der Text,
/// dann woher er ist und was schon daneben steht.
class StoryReader extends ConsumerWidget {
  /// Erzeugt sie.
  const StoryReader({
    required this.story,
    required this.parts,
    required this.left,
    this.photo,
    super.key,
  });

  /// Welche.
  final OpenStory story;

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Wie viele mit dieser noch zu lesen sind.
  final int left;

  /// Was es zum Foto zu sagen gibt.
  final Widget? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Color ink = colors.ink;
    final StoryText? text = story.original;
    final Locale? locale = text == null ? null : Locale(text.languageCode);
    final String? category = story.categoryId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (left > 1) ...<Widget>[
          Text(
            strings.text(
              'editorial.left',
              params: <String, String>{'n': '$left'},
            ),
            style: editorialText(colors, 13.5),
          ),
          const SizedBox(height: 6),
        ],
        for (final StoryRemark remark in storyRemarksOf(story))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: EditorialNotice(
              strings.text(
                'editorial.remark.${remark.name}',
                params: <String, String>{'city': story.cityForMap?.name ?? ''},
              ),
              icon: switch (remark) {
                StoryRemark.mine => Icons.person_outline,
                StoryRemark.nearby ||
                StoryRemark.noCity ||
                StoryRemark.otherCity => Icons.place_outlined,
                StoryRemark.phone => Icons.phone_outlined,
                StoryRemark.mail => Icons.mail_outline,
                StoryRemark.link => Icons.link,
                _ => Icons.info_outline,
              },
            ),
          ),
        if (story.earlier case final EarlierVersion before)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: EditorialNotice(
              before.reason == null
                  ? strings.text('editorial.second')
                  : strings.text(
                      'editorial.secondWith',
                      params: <String, String>{'reason': before.reason!},
                    ),
              icon: Icons.history,
            ),
          ),
        const SizedBox(height: 4),
        if ((story.latitude, story.longitude) case (
          final double latitude,
          final double longitude,
        )) ...<Widget>[
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            child: parts.map(latitude, longitude),
          ),
          const SizedBox(height: 16),
        ],
        if (category != null) ...<Widget>[
          Row(
            children: <Widget>[
              ExcludeSemantics(child: parts.categoryBadge(category, 28)),
              const SizedBox(width: 8),
              Expanded(
                child: WholeWordText(
                  strings.text(FactCategory.ofId(category).nameKey),
                  style: FactTypography.heading.copyWith(
                    fontSize: 14,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (text != null) ...<Widget>[
          EditorialHeadline(text.title, locale: locale),
          const SizedBox(height: 12),
          StoryWords(
            text.body,
            language: text.languageCode,
            style: editorialText(colors, 17).copyWith(color: ink),
          ),
        ],
        ?photo,
        EditorialLabel(strings.text('editorial.source')),
        StoryWords(
          story.source.isEmpty
              ? strings.text('editorial.source.none')
              : story.source,
          style: editorialText(colors),
        ),
        const SizedBox(height: 4),
        StoryWords(
          story.showsAuthorName && story.authorName != null
              ? strings.text(
                  'editorial.author',
                  params: <String, String>{'name': story.authorName!},
                )
              : strings.text('editorial.author.none'),
          style: editorialText(colors),
        ),
        if (story.placeName case final String place) ...<Widget>[
          EditorialLabel(strings.text('editorial.place')),
          StoryWords(place, style: editorialText(colors)),
        ],
        if (story.nearby.isNotEmpty) ...<Widget>[
          EditorialLabel(strings.text('editorial.nearby')),
          for (final NearbyStory near in story.nearby)
            EditorialRow(
              key: EditorialKeys.nearby(near.factId),
              title: near.title ?? strings.text('editorial.untitled'),
              subtitle: distanceText(
                near.distanceMeters.toDouble(),
                ref.watch(appLanguageProvider),
              ),
              onTap: () => unawaited(
                showModalBottomSheet<void>(
                  context: context,
                  barrierLabel: MaterialLocalizations.of(
                    context,
                  ).modalBarrierDismissLabel,
                  useRootNavigator: true,
                  isScrollControlled: true,
                  useSafeArea: true,
                  showDragHandle: true,
                  backgroundColor: colors.surface2,
                  builder: (_) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: parts.nearbyStory(near.factId),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// „Was für eine Geschichte ist das?“
class CategoryStep extends ConsumerWidget {
  /// Erzeugt die Frage.
  const CategoryStep({
    required this.chosen,
    required this.parts,
    required this.onChosen,
    super.key,
  });

  /// Die Kategorie, die schon steht.
  final String? chosen;

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Die Antwort.
  final void Function(String id) onChosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.category.title')),
        const SizedBox(height: 16),
        for (final String id in creatorCategoryIds)
          EditorialRow(
            key: EditorialKeys.category(id),
            title: strings.text(FactCategory.ofId(id).nameKey),
            leading: parts.categoryBadge(id, 36),
            isSelected: id == chosen,
            onTap: () => onChosen(id),
          ),
      ],
    );
  }
}

/// Die zweite Sprache holen: kopieren, in der eigenen App übersetzen, einfügen
/// (J215).
class TranslationStep extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const TranslationStep({
    required this.story,
    required this.work,
    required this.note,
    super.key,
  });

  /// Welche Geschichte.
  final OpenStory story;

  /// Was daran schon getan ist.
  final StoryWork work;

  /// Was beim letzten Einfügen nicht ging, als Schlüssel.
  final String? note;

  @override
  ConsumerState<TranslationStep> createState() => _TranslationStepState();
}

class _TranslationStepState extends ConsumerState<TranslationStep> {
  bool _isCopied = false;

  Future<void> _copy() async {
    final published = storyAsPublished(widget.story, widget.work);
    await Clipboard.setData(
      ClipboardData(
        text: translationSheetOf(
          title: published.original.title,
          body: published.original.body,
          source: published.source,
        ),
      ),
    );
    if (mounted) {
      setState(() => _isCopied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Map<String, String> language = <String, String>{
      'language': _languageName(strings, widget.story.otherLanguage),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(
          strings.text('editorial.translate.title', params: language),
        ),
        const SizedBox(height: 8),
        EditorialBody(strings.text('editorial.translate.intro')),
        const SizedBox(height: 20),
        if (widget.note case final String note) ...<Widget>[
          EditorialNotice(
            strings.text(note),
            isProblem: true,
            isAnnounced: true,
            icon: Icons.error_outline,
          ),
          const SizedBox(height: 16),
        ],
        for (int step = 1; step <= 3; step++) ...<Widget>[
          _TranslationPoint(
            number: step,
            text: strings.text(
              'editorial.translate.step$step',
              params: language,
            ),
          ),
          if (step == 1) ...<Widget>[
            const SizedBox(height: 10),
            // Die Beschriftung sagt, dass es geklappt hat, auch dem Vorleser.
            Semantics(
              liveRegion: _isCopied,
              child: EditorialOutlinedButton(
                key: EditorialKeys.copy,
                label: strings.text(
                  _isCopied
                      ? 'editorial.translate.copied'
                      : 'editorial.translate.copy',
                ),
                onPressed: () => unawaited(_copy()),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _TranslationPoint extends StatelessWidget {
  const _TranslationPoint({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget words = WholeWordText(
      text,
      style: editorialText(colors, 16).copyWith(color: colors.ink),
    );
    return hasEditorialLargeText(context)
        ? words
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border2, width: 1.5),
                ),
                child: Text(
                  '$number',
                  style: FactTypography.heading.copyWith(
                    fontSize: 14,
                    color: colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: words),
            ],
          );
  }
}

/// Die Texte einer Sprache nachlesen und ausbessern.
class TextsStep extends ConsumerWidget {
  /// Erzeugt den Schritt.
  const TextsStep({
    required this.story,
    required this.isTranslation,
    required this.note,
    required this.needsSource,
    super.key,
  });

  /// Welche Geschichte.
  final OpenStory story;

  /// Die zweite Sprache statt der ersten.
  final bool isTranslation;

  /// Hinweis zum Einfügen, als Schlüssel.
  final String? note;

  /// Ob die Quelle noch fehlt.
  final bool needsSource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(
          strings.text(
            isTranslation
                ? 'editorial.compare.title'
                : 'editorial.wording.title',
          ),
        ),
        const SizedBox(height: 8),
        EditorialBody(
          strings.text(
            isTranslation
                ? 'editorial.compare.intro'
                : needsSource
                ? 'editorial.wording.source'
                : 'editorial.wording.intro',
            params: <String, String>{
              'language': _languageName(strings, story.otherLanguage),
            },
          ),
        ),
        if (note case final String note) ...<Widget>[
          const SizedBox(height: 14),
          EditorialNotice(strings.text(note), isAnnounced: true),
        ],
        StoryTextsForm(
          key: ValueKey<(String, int, bool)>((
            story.id,
            story.version,
            isTranslation,
          )),
          story: story,
          isTranslation: isTranslation,
        ),
      ],
    );
  }
}

/// Alles noch einmal, so wie es auf der Karte steht.
class LastLookStep extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const LastLookStep({
    required this.story,
    required this.work,
    required this.parts,
    required this.onChange,
    required this.onCategory,
    required this.onFix,
    this.photo,
    super.key,
  });

  /// Welche Geschichte.
  final OpenStory story;

  /// Was daran getan ist.
  final StoryWork work;

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Ändert die Arbeit.
  final void Function(StoryWork Function(StoryWork work) change) onChange;

  /// Eine andere Kategorie wählen.
  final VoidCallback onCategory;

  /// Den Text der gezeigten Sprache ausbessern.
  final void Function({required bool isTranslation}) onFix;

  /// Was es zum Foto zu sagen gibt.
  final Widget? photo;

  @override
  ConsumerState<LastLookStep> createState() => _LastLookStepState();
}

class _LastLookStepState extends ConsumerState<LastLookStep> {
  bool _showsTranslation = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final OpenStory story = widget.story;
    final StoryWork work = widget.work;
    final published = storyAsPublished(story, work);
    final StoryText shown = _showsTranslation
        ? published.other
        : published.original;
    final List<StoryQuestion> open = openQuestionsOf(story, work);
    final String? category = work.categoryId ?? story.categoryId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.lastLook.title')),
        const SizedBox(height: 8),
        if (story.isMine) ...<Widget>[
          EditorialNotice(
            strings.text('editorial.remark.mine'),
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 8),
        ],
        if (open.isNotEmpty) ...<Widget>[
          EditorialNotice(
            strings.text(
              open.contains(StoryQuestion.tooLong)
                  ? 'editorial.tooLong'
                  : 'editorial.unfinished',
            ),
            isProblem: true,
            icon: Icons.error_outline,
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final (bool isTranslation, String code) in <(bool, String)>[
              (false, published.original.languageCode),
              (true, published.other.languageCode),
            ])
              EditorialChoice(
                key: EditorialKeys.language(code),
                label: _languageName(strings, code),
                isChosen: isTranslation == _showsTranslation,
                onChosen: () =>
                    setState(() => _showsTranslation = isTranslation),
              ),
            EditorialQuietButton(
              key: EditorialKeys.fix,
              label: strings.text('editorial.fix'),
              onPressed: () => widget.onFix(isTranslation: _showsTranslation),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              border: Border.all(color: colors.border2),
            ),
            child: widget.parts.preview(
              shown,
              _showsTranslation ? published.otherSource : published.source,
              category,
              story.showsAuthorName ? story.authorName : null,
            ),
          ),
        ),
        ?widget.photo,
        const SizedBox(height: 16),
        EditorialRow(
          title: category == null
              ? strings.text('editorial.category.title')
              : strings.text(FactCategory.ofId(category).nameKey),
          subtitle: strings.text('editorial.category.change'),
          leading: widget.parts.categoryBadge(category, 36),
          onTap: widget.onCategory,
        ),
        if (story.placeName case final String place) ...<Widget>[
          EditorialLabel(strings.text('editorial.place')),
          SwitchListTile(
            key: EditorialKeys.place,
            value: work.showsPlace,
            contentPadding: EdgeInsets.zero,
            onChanged: (bool value) =>
                widget.onChange((w) => w.copyWith(showsPlace: value)),
            title: WholeWordText(
              place,
              style: FactTypography.heading.copyWith(
                fontSize: 16,
                color: colors.ink,
              ),
            ),
            subtitle: WholeWordText(
              strings.text('editorial.place.show'),
              style: editorialText(colors, 14),
            ),
          ),
        ],
        EditorialLabel(strings.text('editorial.quality.title')),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (int value = 1; value <= 3; value++)
              EditorialChoice(
                key: EditorialKeys.quality(value),
                label: strings.text('editorial.quality.$value'),
                isChosen: value == work.quality,
                onChosen: () =>
                    widget.onChange((w) => w.copyWith(quality: value)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Eine von wenigen Antworten nebeneinander.
class EditorialChoice extends StatelessWidget {
  /// Erzeugt sie.
  const EditorialChoice({
    required this.label,
    required this.isChosen,
    required this.onChosen,
    super.key,
  });

  /// Was darauf steht.
  final String label;

  /// Ob sie gewählt ist.
  final bool isChosen;

  /// Wählt sie.
  final VoidCallback onChosen;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return ChoiceChip(
      label: ChipLabel(label),
      selected: isChosen,
      onSelected: (_) => onChosen(),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      selectedColor: colors.redFill,
      backgroundColor: colors.surface2,
      side: BorderSide(color: isChosen ? colors.redFill : colors.border2),
      labelStyle: FactTypography.heading.copyWith(
        fontSize: 14,
        color: isChosen ? Colors.white : colors.ink,
      ),
    );
  }
}
