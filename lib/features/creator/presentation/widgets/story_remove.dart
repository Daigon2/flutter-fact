import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Fragt, ob die nie abgeschickte Geschichte [submissionId] weg soll, und löscht
/// sie nach einem Ja (P110). Liefert, ob sie weg ist. Danebentippen und die
/// Zurück-Geste heißen nein.
///
/// Das geht auch ohne Netz: der Server erfährt es, sobald wieder eins da ist.
Future<bool> removeStory(
  BuildContext context,
  WidgetRef ref,
  String submissionId,
) async {
  final AppStrings strings = ref.read(appStringsProvider);
  final CreatorDraft drafts = ref.read(creatorDraftProvider.notifier);
  final bool isSure =
      await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          scrollable: true,
          title: KeepWordsWhole(
            child: Text(strings.text('creator.story.removeTitle')),
          ),
          content: KeepWordsWhole(
            child: Text(strings.text('creator.story.removeBody')),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => context.pop(false),
              child: KeepWordsWhole(child: Text(strings.text('common.cancel'))),
            ),
            TextButton(
              key: removeStoryConfirmKey,
              onPressed: () => context.pop(true),
              style: TextButton.styleFrom(
                foregroundColor: context.factColors.redText,
              ),
              child: KeepWordsWhole(
                child: Text(strings.text('creator.story.remove')),
              ),
            ),
          ],
        ),
      ) ??
      false;
  if (isSure) {
    await drafts.discard(submissionId);
  }
  return isSure;
}

/// Das Ja in [removeStory].
const Key removeStoryConfirmKey = Key('my-story-remove-confirm');
