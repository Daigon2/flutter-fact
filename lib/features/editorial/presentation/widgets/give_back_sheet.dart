import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Gründe, die einen fertigen Satz haben. Ihr Schlüssel endet so.
const List<String> giveBackReasons = <String>[
  'more',
  'source',
  'privacy',
  'known',
  'place',
  'ad',
];

/// Fragt, was die Person wissen soll. `null`, wenn es doch nicht zurückgeht.
/// [photoNote] sagt, was mit ihrem Foto geschieht.
Future<String?> showGiveBackSheet(
  BuildContext context,
  OpenStory story, {
  String? photoNote,
}) => showModalBottomSheet<String>(
  context: context,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface2,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext context) =>
      GiveBackSheet(story: story, photoNote: photoNote),
);

/// Das Blatt dazu.
class GiveBackSheet extends ConsumerStatefulWidget {
  /// Erzeugt es.
  const GiveBackSheet({required this.story, this.photoNote, super.key});

  /// Das Feld für den Satz.
  static const Key noteKey = Key('editorial-note');

  /// „Zurückschicken“.
  static const Key sendKey = Key('editorial-send-back');

  /// Der Knopf zu einem der [giveBackReasons].
  static Key reasonKey(String reason) => Key('editorial-reason-$reason');

  /// Worüber.
  final OpenStory story;

  /// Was mit dem Foto geschieht, `null` ohne eines.
  final String? photoNote;

  @override
  ConsumerState<GiveBackSheet> createState() => _GiveBackSheetState();
}

class _GiveBackSheetState extends ConsumerState<GiveBackSheet> {
  late final TextEditingController _note = TextEditingController(
    text: ref.read(storyWorksProvider.notifier).of(widget.story).note,
  );

  /// Der Satz geht in der Sprache hinaus, in der die Person geschrieben hat.
  late final AppStrings _theirs = AppStrings.of(
    AppLanguage.fromCode(widget.story.original?.languageCode ?? '') ??
        AppLanguage.fallback,
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _keep() {
    setState(() {});
    ref
        .read(storyWorksProvider.notifier)
        .update(widget.story, (work) => work.copyWith(note: _note.text));
  }

  /// Ersetzt eine andere Vorlage. An einen eigenen Satz hängt sie sich an.
  void _take(String reason) {
    final String text = _theirs.text('editorial.back.$reason.text');
    final String now = _note.text.trim();
    final bool isTemplate = giveBackReasons.any(
      (String r) => _theirs.text('editorial.back.$r.text') == now,
    );
    if (now.contains(text)) {
      return;
    }
    _note.text = now.isEmpty || isTemplate ? text : '$now\n\n$text';
    _keep();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final int length = _note.text.trim().runes.length;
    final bool isTooLong = length > reviewNoteMaxLength;
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EditorialHeadline(strings.text('editorial.back.title'), size: 22),
            const SizedBox(height: 6),
            Text(
              strings.text('editorial.back.intro'),
              style: editorialText(colors),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final String reason in giveBackReasons)
                  ActionChip(
                    key: GiveBackSheet.reasonKey(reason),
                    label: ChipLabel(strings.text('editorial.back.$reason')),
                    onPressed: () => _take(reason),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    backgroundColor: colors.surface,
                    side: BorderSide(color: colors.border2),
                    labelStyle: FactTypography.heading.copyWith(
                      fontSize: 14,
                      color: colors.ink,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            EditorialField(
              fieldKey: GiveBackSheet.noteKey,
              label: strings.text('editorial.back.field'),
              controller: _note,
              onChanged: _keep,
              minLines: 3,
              maxLines: 8,
              // Erst zählen, wenn es knapp wird.
              help: length > reviewNoteMaxLength - 500
                  ? '$length/$reviewNoteMaxLength'
                  : null,
              isProblem: isTooLong,
            ),
            const SizedBox(height: 10),
            Text(
              strings.text('editorial.back.again'),
              style: editorialText(colors, 13.5),
            ),
            if (widget.photoNote case final String note) ...<Widget>[
              const SizedBox(height: 6),
              WholeWordText(note, style: editorialText(colors, 13.5)),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              key: GiveBackSheet.sendKey,
              label: strings.text('editorial.back.send'),
              onPressed: length == 0 || isTooLong
                  ? null
                  : () => context.pop(_note.text.trim()),
            ),
            const SizedBox(height: 8),
            EditorialQuietButton(
              label: strings.text('common.cancel'),
              onPressed: () => context.pop(),
            ),
          ],
        ),
      ),
    );
  }
}
