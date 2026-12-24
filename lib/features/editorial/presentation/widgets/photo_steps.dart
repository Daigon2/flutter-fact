/// Die Schritte zu einem Foto (P127, F11).
library;

import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_lists.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/photo_stage.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Woran Tests die Knöpfe erkennen.
abstract final class EditorialPhotoKeys {
  /// Die Zeile zum Foto an einer Geschichte.
  static const Key row = Key('editorial-photo-row');

  /// „Nehmen“.
  static const Key take = Key('editorial-photo-take');

  /// „Nicht nehmen“.
  static const Key refuse = Key('editorial-photo-refuse');

  /// „Foto später“.
  static const Key later = Key('editorial-photo-later');

  /// „Passt so“ oder „Foto zeigen“ unter den Beschreibungen.
  static const Key textsDone = Key('editorial-photo-texts-done');

  /// „Wieder zeigen“ oder „Stehen lassen“.
  static const Key restore = Key('editorial-photo-restore');

  /// „Entfernen“.
  static const Key remove = Key('editorial-photo-remove');

  /// Die wartenden Fotos auf der Übersicht.
  static const Key all = Key('editorial-photos');

  /// Das Feld für die Beschreibung in einer Sprache.
  static Key text(String code) => Key('editorial-photo-text-$code');

  /// Einer der Gründe.
  static Key reason(PhotoReason reason) =>
      Key('editorial-photo-reason-${reason.name}');

  /// Ein Foto in der Liste.
  static Key photo(String id) => Key('editorial-photo-$id');
}

/// Das Foto an einer Geschichte: klein, und was damit wird.
class PhotoRow extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const PhotoRow({required this.photo, required this.onTap, super.key});

  /// Welches.
  final ReviewPhoto photo;

  /// Groß ansehen und entscheiden.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final PhotoWork work =
        ref.watch(photoWorksProvider)[photo.id] ?? PhotoWork(photoId: photo.id);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: EditorialRow(
        key: EditorialPhotoKeys.row,
        title: strings.text('editorial.photo.row'),
        subtitle: strings.text(
          switch (photoQuestionOf(work)) {
            PhotoQuestion.verdict => 'editorial.photo.row.open',
            PhotoQuestion.texts => 'editorial.photo.row.texts',
            null => 'editorial.photo.row.${work.verdict!.name}',
          },
          params: <String, String>{
            if (work.reason case final PhotoReason reason)
              'reason': strings.text('editorial.photo.reason.${reason.name}'),
          },
        ),
        leading: SizedBox.square(
          dimension: 56,
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            child: switch (shownPictureOf(ref, photo)) {
              final ui.Image picture => RawImage(
                image: picture,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
              null => ColoredBox(
                color: context.factColors.surface,
                child: Icon(
                  Icons.photo_outlined,
                  color: context.factColors.ink2,
                ),
              ),
            },
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

/// „Passt das Foto?“
class PhotoVerdictStep extends ConsumerWidget {
  /// Erzeugt die Frage.
  const PhotoVerdictStep({required this.photo, required this.story, super.key});

  /// Welches.
  final ReviewPhoto photo;

  /// Die Geschichte dazu, wenn sie bekannt ist.
  final OpenStory? story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final OpenStory? story = this.story;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.photo.title')),
        const SizedBox(height: 12),
        // Gleich unter der Frage: bei großer Schrift läge es sonst weit unten.
        PhotoStage(key: ValueKey<String>(photo.id), photo: photo),
        const SizedBox(height: 10),
        EditorialBody(strings.text('editorial.photo.intro')),
        if (story == null) ...<Widget>[
          const SizedBox(height: 16),
          EditorialNotice(strings.text('editorial.photo.unknownStory')),
        ] else ...<Widget>[
          // Ob es der richtige Ort ist, lässt sich nur damit sagen.
          EditorialLabel(storyTitle(strings, story)),
          if (story.placeName ?? story.cityForMap?.name case final String place)
            StoryWords(place, style: editorialText(colors)),
          if (story.original?.body case final String body)
            StoryWords(
              body,
              language: story.original?.languageCode,
              style: editorialText(colors),
            ),
        ],
      ],
    );
  }
}

/// „Was ist darauf zu sehen?“, in jeder Sprache der App.
class PhotoTextsStep extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const PhotoTextsStep({required this.photo, super.key});

  /// Zu welchem Foto.
  final ReviewPhoto photo;

  @override
  ConsumerState<PhotoTextsStep> createState() => _PhotoTextsStepState();
}

class _PhotoTextsStepState extends ConsumerState<PhotoTextsStep> {
  late final Map<String, TextEditingController> _texts =
      <String, TextEditingController>{
        for (final String code in storyLanguages)
          code: TextEditingController(
            text: ref
                .read(photoWorksProvider.notifier)
                .of(widget.photo.id)
                .altTexts[code],
          ),
      };

  @override
  void dispose() {
    for (final TextEditingController text in _texts.values) {
      text.dispose();
    }
    super.dispose();
  }

  /// Was an der Beschreibung auffällt, und ob es so nicht geht.
  (String, bool)? _problemOf(AppStrings strings, String code) {
    final String text = _texts[code]!.text.trim();
    final int length = text.runes.length;
    return length > photoTextMaxLength
        ? ('$length/$photoTextMaxLength', true)
        : code != storyLanguages.first &&
              text.isNotEmpty &&
              text == _texts[storyLanguages.first]!.text.trim()
        ? (strings.text('editorial.photo.texts.same'), false)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.photo.texts.title')),
        const SizedBox(height: 12),
        PhotoStage(photo: widget.photo, heightShare: 0.3, hasZoom: false),
        const SizedBox(height: 10),
        EditorialBody(strings.text('editorial.photo.texts.intro')),
        for (final MapEntry(key: code, value: controller)
            in _texts.entries) ...<Widget>[
          const SizedBox(height: 20),
          EditorialField(
            fieldKey: EditorialPhotoKeys.text(code),
            label: strings.text('editorial.photo.text.$code'),
            controller: controller,
            onChanged: () {
              ref
                  .read(photoWorksProvider.notifier)
                  .update(
                    widget.photo.id,
                    (PhotoWork work) => work.withText(code, controller.text),
                  );
              setState(() {});
            },
            minLines: 2,
            help: _problemOf(strings, code)?.$1,
            isProblem: _problemOf(strings, code)?.$2 ?? false,
          ),
        ],
      ],
    );
  }
}

/// Ein Foto, das jemand gemeldet hat.
class PhotoReportStep extends ConsumerWidget {
  /// Erzeugt den Schritt.
  const PhotoReportStep({required this.photo, super.key});

  /// Welches.
  final ReviewPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(
          strings.text('editorial.photo.report.${photo.state.name}'),
        ),
        const SizedBox(height: 16),
        PhotoStage(key: ValueKey<String>(photo.id), photo: photo),
        if (photo.wasRestored) ...<Widget>[
          const SizedBox(height: 12),
          EditorialNotice(
            strings.text('editorial.photo.report.before'),
            icon: Icons.history,
          ),
        ],
        if (photo.reports.isNotEmpty)
          EditorialLabel(strings.text('editorial.photo.report.label')),
        for (final PhotoReport report in photo.reports) ...<Widget>[
          StoryWords(
            _reasonOf(strings, report.reason),
            style: editorialText(colors, 16).copyWith(color: colors.ink),
          ),
          if (report.details case final String details)
            StoryWords(details, style: editorialText(colors)),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  static String _reasonOf(AppStrings strings, String reason) =>
      strings.text(switch (reason) {
        'depicts_me' => 'editorial.photo.report.depictsMe',
        'my_photo' => 'editorial.photo.report.myPhoto',
        'offensive' ||
        'sexual' ||
        'violence' ||
        'spam' ||
        'personal_data' ||
        'impersonation' => 'moderation.reason.$reason',
        _ => 'moderation.reason.other',
      });
}

/// Ein wartendes Foto in der Liste. Ohne Vorschau: jede kostete hier eine
/// ganze Datei.
class PhotoListRow extends ConsumerWidget {
  /// Erzeugt sie.
  const PhotoListRow({
    required this.photo,
    required this.story,
    required this.onTap,
    super.key,
  });

  /// Welches.
  final ReviewPhoto photo;

  /// Die Geschichte dazu, wenn sie bekannt ist.
  final OpenStory? story;

  /// Öffnen.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return EditorialRow(
      title: photoTitle(strings, story),
      subtitle: <String>[
        if (photo.isReported)
          strings.text(
            photo.state == ReviewPhotoState.hidden
                ? 'editorial.photos.hidden'
                : 'editorial.photos.stillShown',
          ),
        waitingSinceText(
          strings,
          photo.changedAt,
          ref.watch(editorialClockProvider)(),
        ),
      ].join(' · '),
      leading: Icon(
        photo.isReported ? Icons.flag_outlined : Icons.photo_outlined,
        size: 26,
        color: context.factColors.redText,
      ),
      onTap: onTap,
    );
  }
}

/// Fragt nach dem Grund, bevor ein Foto abgelehnt oder entfernt wird. `null`,
/// wenn doch nichts geschieht.
Future<PhotoReason?> showPhotoReasonSheet(
  BuildContext context, {
  required bool isRemoval,
}) => showModalBottomSheet<PhotoReason>(
  context: context,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.bg,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (_) => _PhotoReasonSheet(isRemoval: isRemoval),
);

class _PhotoReasonSheet extends ConsumerWidget {
  const _PhotoReasonSheet({required this.isRemoval});

  final bool isRemoval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String question = isRemoval
        ? 'editorial.photo.whyRemove'
        : 'editorial.photo.why';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          EditorialHeadline(strings.text(question), size: 22),
          const SizedBox(height: 6),
          EditorialBody(strings.text('$question.intro')),
          const SizedBox(height: 14),
          for (final PhotoReason reason in PhotoReason.values)
            EditorialRow(
              key: EditorialPhotoKeys.reason(reason),
              title: strings.text('editorial.photo.reason.${reason.name}'),
              onTap: () => context.pop(reason),
            ),
          EditorialQuietButton(
            label: strings.text('common.cancel'),
            onPressed: () => context.pop(),
          ),
        ],
      ),
    );
  }
}
