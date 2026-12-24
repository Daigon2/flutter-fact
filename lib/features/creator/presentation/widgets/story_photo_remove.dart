/// Das eigene, schon abgeschickte Foto wieder entfernen (P127, E-816).
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Fragt, ob das Foto [photoId] weg soll, entfernt es nach einem Ja und sagt,
/// was daraus wurde. Danebentippen und die Zurück-Geste heißen nein.
///
/// [isPublic] heißt, dass andere es gerade sehen können.
Future<void> removeStoryPhoto(
  BuildContext context,
  WidgetRef ref,
  String photoId, {
  required bool isPublic,
}) async {
  // Alles vor der Frage geholt: danach kann die Seite weg sein, und auch das
  // Konto. Entfernt wird nur für das, das gefragt wurde.
  final String? account = ref.read(creatorAccountProvider);
  final AppStrings strings = ref.read(appStringsProvider);
  final CreatorPhotoRemovals removals = ref.read(
    creatorPhotoRemovalsProvider.notifier,
  );
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (account == null) {
    return;
  }
  final bool isSure =
      await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => _Question(isPublic: isPublic),
      ) ??
      false;
  if (!isSure) {
    return;
  }
  final PhotoRemoval? result = await removals.remove(account, photoId);
  if (result == null) {
    return;
  }
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: KeepWordsWhole(
          child: Text(
            strings.text(switch (result) {
              PhotoRemoval.done => 'creator.photo.removed',
              PhotoRemoval.failed => 'creator.photo.removeFailed',
              PhotoRemoval.sending => 'creator.photo.removeSending',
              PhotoRemoval.account => 'creator.photo.removeAccount',
            }),
          ),
        ),
      ),
    );
}

/// Das Ja in [removeStoryPhoto].
const Key removeStoryPhotoConfirmKey = Key('story-photo-remove-confirm');

class _Question extends ConsumerWidget {
  const _Question({required this.isPublic});

  final bool isPublic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    Widget words(String key) => KeepWordsWhole(child: Text(strings.text(key)));
    return AlertDialog(
      scrollable: true,
      title: words('creator.photo.removeTitle'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          words('creator.photo.removeBody'),
          if (isPublic) ...<Widget>[
            const SizedBox(height: 10),
            words('creator.photo.removeOpen'),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => context.pop(false),
          child: words('common.cancel'),
        ),
        TextButton(
          key: removeStoryPhotoConfirmKey,
          onPressed: () => context.pop(true),
          style: TextButton.styleFrom(
            foregroundColor: context.factColors.redText,
          ),
          child: words('creator.photo.remove'),
        ),
      ],
    );
  }
}

/// „Foto entfernen“ als Zeile unter der eigenen Geschichte.
class RemoveStoryPhotoButton extends ConsumerWidget {
  /// Zu [photo].
  const RemoveStoryPhotoButton(this.photo, {super.key});

  /// Der Stand beim Server.
  final SubmissionPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isRunning = _isRunning(ref, photo.id);
    return TextButton(
      onPressed: isRunning
          ? null
          : () => unawaited(
              removeStoryPhoto(
                context,
                ref,
                photo.id,
                isPublic:
                    photo.state == SubmissionPhotoState.published &&
                    !photo.isReplaced,
              ),
            ),
      style: TextButton.styleFrom(
        foregroundColor: context.factColors.ink,
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
      ),
      child: KeepWordsWhole(
        child: Text(
          ref
              .watch(appStringsProvider)
              .text(
                isRunning ? 'creator.photo.removing' : 'creator.photo.remove',
              ),
        ),
      ),
    );
  }
}

/// Dasselbe als Knopf auf dem Foto in der erschienenen Geschichte. Er steht
/// dort, wo an fremden Fotos das Fähnchen zum Melden steht, und sieht aus wie
/// dieses.
class RemoveStoryPhotoIcon extends ConsumerWidget {
  /// Zum Foto [photoId].
  const RemoveStoryPhotoIcon(this.photoId, {super.key});

  /// Der Knopf.
  static const Key buttonKey = Key('story-photo-remove');

  /// Die Kennung des Fotos.
  final String photoId;

  @override
  // Der Kopf gibt feste 48 Punkte vor, das Quadrat hat 36.
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: IconButton(
      key: buttonKey,
      onPressed: _isRunning(ref, photoId)
          ? null
          : () => unawaited(
              removeStoryPhoto(context, ref, photoId, isPublic: true),
            ),
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFFFFFFFF),
        disabledForegroundColor: const Color(0x99FFFFFF),
        backgroundColor: const Color(0x8C000000),
        disabledBackgroundColor: const Color(0x8C000000),
        fixedSize: const Size.square(36),
        minimumSize: const Size.square(36),
        padding: EdgeInsets.zero,
        side: const BorderSide(color: Color(0x33FFFFFF)),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(11)),
        ),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
      icon: Icon(
        Icons.delete_outline,
        size: 19,
        semanticLabel: ref
            .watch(appStringsProvider)
            .text('creator.photo.remove'),
      ),
    ),
  );
}

bool _isRunning(WidgetRef ref, String photoId) => ref.watch(
  creatorPhotoRemovalsProvider.select(
    (PhotoRemovals now) => now.running.contains(photoId),
  ),
);
