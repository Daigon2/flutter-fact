import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Titel, Text und Quelle einer Sprache zum Ändern. In der zweiten Sprache
/// steht über jedem Feld das Original.
///
/// Jeder Buchstabe liegt sofort in der Arbeit am Gerät.
class StoryTextsForm extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const StoryTextsForm({
    required this.story,
    required this.isTranslation,
    super.key,
  });

  /// Das Feld [name]: `title`, `body` oder `source`.
  static Key fieldKey(String name) => Key('editorial-field-$name');

  /// Welche Geschichte.
  final OpenStory story;

  /// Die zweite Sprache statt der ersten.
  final bool isTranslation;

  @override
  ConsumerState<StoryTextsForm> createState() => _StoryTextsFormState();
}

class _StoryTextsFormState extends ConsumerState<StoryTextsForm> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _source;

  @override
  void initState() {
    super.initState();
    final StoryWork work = ref
        .read(storyWorksProvider.notifier)
        .of(widget.story);
    final published = storyAsPublished(widget.story, work);
    final StoryText text = widget.isTranslation
        ? published.other
        : published.original;
    _title = TextEditingController(text: text.title);
    _body = TextEditingController(text: text.body);
    _source = TextEditingController(
      text: widget.isTranslation
          ? work.translatedSource ?? ''
          : published.source,
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _source.dispose();
    super.dispose();
  }

  void _keep() => ref
      .read(storyWorksProvider.notifier)
      .update(
        widget.story,
        (StoryWork work) => widget.isTranslation
            ? work.copyWith(
                translatedTitle: _title.text,
                translatedBody: _body.text,
                translatedSource: _source.text,
              )
            : work.copyWith(
                title: _title.text,
                body: _body.text,
                source: _source.text,
              ),
      );

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final published = storyAsPublished(
      widget.story,
      workOn(ref.watch(storyWorksProvider), widget.story),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ..._field(strings, 'title', _title, published.original.title),
        ..._field(strings, 'body', _body, published.original.body, lines: 6),
        // Ohne Quelle im Original gibt es auch nichts zu übersetzen.
        if (!widget.isTranslation || published.source.trim().isNotEmpty)
          ..._field(
            strings,
            'source',
            _source,
            published.source,
            help: widget.isTranslation
                ? strings.text('editorial.field.sourceEmpty')
                : null,
          ),
      ],
    );
  }

  List<Widget> _field(
    AppStrings strings,
    String name,
    TextEditingController controller,
    String original, {
    int lines = 1,
    String? help,
  }) {
    final FactColors colors = context.factColors;
    return <Widget>[
      const SizedBox(height: 28),
      if (widget.isTranslation) ...<Widget>[
        StoryWords(
          original,
          language: widget.story.original?.languageCode,
          style: editorialText(colors),
        ),
        const SizedBox(height: 12),
      ],
      EditorialField(
        fieldKey: StoryTextsForm.fieldKey(name),
        label: strings.text('editorial.field.$name'),
        controller: controller,
        onChanged: _keep,
        minLines: lines,
        help: help,
      ),
    ];
  }
}
