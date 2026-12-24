/// Das eigene Foto in den Schritten des Creators und in „Meine Geschichten“
/// (P127, F7 und F8).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Knöpfe rund um das Foto.
abstract final class CreatorPhotoKeys {
  /// „Kamera“.
  static const Key take = Key('creator-photo-take');

  /// „Aus deinen Fotos“.
  static const Key choose = Key('creator-photo-choose');

  /// „Anderes Foto“.
  static const Key change = Key('creator-photo-change');

  /// „Foto entfernen“.
  static const Key remove = Key('creator-photo-remove');

  /// „Einstellungen“.
  static const Key settings = Key('creator-photo-settings');

  /// „Ohne Foto abschicken“.
  static const Key sendWithout = Key('creator-photo-send-without');

  /// „Später abschicken“ und „Morgen abschicken“.
  static const Key later = Key('creator-photo-later');
}

/// Das fertige Foto vom Gerät, so breit wie sein Platz.
class CreatorPhotoPicture extends ConsumerStatefulWidget {
  /// Zu [file].
  const CreatorPhotoPicture(this.file, {super.key});

  /// Name der Datei.
  final String file;

  @override
  ConsumerState<CreatorPhotoPicture> createState() =>
      _CreatorPhotoPictureState();
}

class _CreatorPhotoPictureState extends ConsumerState<CreatorPhotoPicture> {
  Uint8List? _shown;

  /// Flutter hebt entpackte Bilder sonst auf, auch wenn das Foto entfernt ist.
  void _forget() {
    if (_shown case final Uint8List bytes) {
      unawaited(MemoryImage(bytes).evict());
    }
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = ref
        .watch(creatorPhotoBytesProvider(widget.file))
        .value;
    if (!identical(bytes, _shown)) {
      _forget();
      _shown = bytes;
    }
    return bytes == null
        ? const SizedBox.shrink()
        : Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: ref
                .watch(appStringsProvider)
                .text('creator.photo.yours'),
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          );
  }
}

/// Die zwei Wege zu einem Foto, oder was sich mit dem vorhandenen tun lässt.
///
/// Gefragt wird das Handy nach der Kamera erst beim Tippen.
class CreatorPhotoButtons extends ConsumerWidget {
  /// Erzeugt sie.
  const CreatorPhotoButtons({this.isEnabled = true, super.key});

  /// Ob gerade etwas geht. Während des Abschickens nicht.
  final bool isEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool hasPhoto = ref.watch(
      creatorDraftProvider.select((StoryDraft draft) => draft.photo != null),
    );
    final bool isBusy = ref.watch(
      creatorPhotoDeskProvider.select((PhotoDesk desk) => desk.isBusy),
    );
    final CreatorPhotoDesk desk = ref.read(creatorPhotoDeskProvider.notifier);
    Widget chip(Key key, IconData icon, String text, VoidCallback onPressed) =>
        ActionChip(
          key: key,
          onPressed: isEnabled && !isBusy ? onPressed : null,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          backgroundColor: colors.surface3,
          disabledColor: colors.surface3,
          side: BorderSide.none,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          avatar: Icon(icon, size: 18, color: colors.ink),
          label: KeepWordsWhole(
            child: Text(strings.text(text), softWrap: true, maxLines: 3),
          ),
          labelStyle: FactTypography.heading.copyWith(
            fontSize: 14,
            color: colors.ink,
          ),
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: strings.text(
        hasPhoto ? 'creator.photo.yours' : 'creator.photo.title',
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: hasCreatorLargeText(context) ? 8 : 0,
        children: hasPhoto
            ? <Widget>[
                chip(
                  CreatorPhotoKeys.change,
                  Icons.photo_library_outlined,
                  'creator.photo.other',
                  () => unawaited(askForPhoto(context, ref)),
                ),
                chip(
                  CreatorPhotoKeys.remove,
                  Icons.delete_outline,
                  'creator.photo.remove',
                  () => unawaited(dropPhoto(ref)),
                ),
              ]
            : <Widget>[
                chip(
                  CreatorPhotoKeys.take,
                  Icons.photo_camera_outlined,
                  'creator.photo.camera',
                  () => unawaited(desk.take()),
                ),
                chip(
                  CreatorPhotoKeys.choose,
                  Icons.photo_library_outlined,
                  'creator.photo.library',
                  () => unawaited(desk.choose()),
                ),
              ],
      ),
    );
  }
}

/// Nimmt das Foto vom Entwurf. Die Datei geht mit.
Future<void> dropPhoto(WidgetRef ref) => ref
    .read(creatorDraftProvider.notifier)
    .edit((StoryDraft draft) => draft.copyWith(clearPhoto: true));

/// „Foto dazu?“ in der Vorschau. Immer freiwillig.
class CreatorPhotoCard extends ConsumerWidget {
  /// Erzeugt sie.
  const CreatorPhotoCard({required this.isEnabled, super.key});

  /// Siehe [CreatorPhotoButtons.isEnabled].
  final bool isEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    final bool hasPhoto = draft.photo != null;
    final Map<String, SubmissionPhoto> photos = ref.watch(
      myStoryPhotosProvider,
    );
    // Das Foto der alten Fassung, oder eines von einem anderen Handy.
    final bool hadPhoto =
        photos.containsKey(draft.revision?.id) ||
        photos.containsKey(draft.attempt?.submissionId);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(color: colors.border2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            KeepWordsWhole(
              child: Text(
                strings.text(
                  hasPhoto ? 'creator.photo.yours' : 'creator.photo.title',
                ),
                style: FactTypography.heading.copyWith(
                  fontSize: 16,
                  height: 1.25,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 2),
            KeepWordsWhole(
              child: Text(
                strings.text(
                  hasPhoto
                      ? 'creator.photo.editors'
                      : hadPhoto
                      ? 'creator.photo.earlier'
                      : 'creator.photo.optional',
                ),
                style: creatorText(colors, 13),
              ),
            ),
            const SizedBox(height: 6),
            CreatorPhotoButtons(isEnabled: isEnabled),
          ],
        ),
      ),
    );
  }
}

/// Der Stand eines eingereichten Fotos, neben dem der Geschichte.
class StoryPhotoLine extends ConsumerWidget {
  /// Zu [photo].
  const StoryPhotoLine(this.photo, {super.key});

  /// Was der Server sagt.
  final SubmissionPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? reason = switch (photo.reason) {
      final SubmissionPhotoReason reason
          when photo.state == SubmissionPhotoState.rejected =>
        strings.text('creator.photo.reason.${reason.name}'),
      _ => null,
    };
    final String state = strings.text(_key);
    return KeepWordsWhole(
      child: Text(
        reason == null ? state : '$state $reason',
        style: creatorText(context.factColors, 13),
      ),
    );
  }

  String get _key => switch (photo.state) {
    SubmissionPhotoState.approved || SubmissionPhotoState.published
        when photo.isReplaced =>
      'creator.photo.state.replaced',
    // Ein neuer Zustand ist am ehesten einer, über den noch entschieden wird.
    SubmissionPhotoState.unknown => 'creator.photo.state.uploaded',
    _ => 'creator.photo.state.${photo.state.name}',
  };
}

Widget _dialog(
  BuildContext context,
  AppStrings strings, {
  required String title,
  required List<Widget> actions,
  String? body,
}) => AlertDialog(
  scrollable: true,
  title: MediaQuery.withClampedTextScaling(
    maxScaleFactor: creatorHeadingMaxScale,
    child: KeepWordsWhole(
      child: Text(title, style: FactTypography.heading.copyWith(fontSize: 21)),
    ),
  ),
  content: body == null
      ? null
      : KeepWordsWhole(child: Text(strings.text(body))),
  actionsOverflowButtonSpacing: 4,
  actions: actions,
);

/// Schließt das Fenster und tut dann [then].
Widget _action(
  BuildContext context,
  AppStrings strings,
  String text, {
  Key? key,
  VoidCallback? then,
}) => TextButton(
  key: key,
  onPressed: () {
    context.pop();
    then?.call();
  },
  child: KeepWordsWhole(child: Text(strings.text(text))),
);

List<Widget> _sources(
  BuildContext context,
  AppStrings strings,
  CreatorPhotoDesk desk, {
  bool hasCamera = true,
}) => <Widget>[
  if (hasCamera)
    _action(
      context,
      strings,
      'creator.photo.camera',
      key: CreatorPhotoKeys.take,
      then: () => unawaited(desk.take()),
    ),
  _action(
    context,
    strings,
    'creator.photo.library',
    key: CreatorPhotoKeys.choose,
    then: () => unawaited(desk.choose()),
  ),
];

/// Fragt, woher das andere Foto kommt.
Future<void> askForPhoto(BuildContext context, WidgetRef ref) {
  final AppStrings strings = ref.read(appStringsProvider);
  final CreatorPhotoDesk desk = ref.read(creatorPhotoDeskProvider.notifier);
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => _dialog(
      context,
      strings,
      title: strings.text('creator.photo.other'),
      actions: _sources(context, strings, desk),
    ),
  );
}

/// Sagt, warum ein Foto nicht dazukam, und wie es weitergeht.
Future<void> showPhotoTrouble(
  BuildContext context,
  WidgetRef ref,
  PhotoTrouble trouble,
) {
  final AppStrings strings = ref.read(appStringsProvider);
  final CreatorPhotoDesk desk = ref.read(creatorPhotoDeskProvider.notifier);
  final Future<void> Function() openSettings = ref.read(
    creatorPhotoSettingsProvider,
  );
  final bool isCamera = switch (trouble) {
    PhotoTrouble.denied ||
    PhotoTrouble.deniedForever ||
    PhotoTrouble.noCamera => true,
    _ => false,
  };
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => _dialog(
      context,
      strings,
      title: strings.text(
        isCamera
            ? 'creator.photo.trouble.camera'
            : 'creator.photo.trouble.title',
      ),
      body: 'creator.photo.trouble.${trouble.name}',
      actions: <Widget>[
        if (trouble == PhotoTrouble.deniedForever)
          _action(
            context,
            strings,
            'creator.photo.settings',
            key: CreatorPhotoKeys.settings,
            then: () => unawaited(openSettings()),
          ),
        // Beim Zuschneiden ist noch ein Foto offen; dort geht es nur weiter.
        if (ref.read(creatorPhotoDeskProvider).open == null)
          ..._sources(context, strings, desk, hasCamera: !isCamera),
        _action(context, strings, 'common.close'),
      ],
    ),
  );
}

/// Welcher Satz zu einem Fehler am Foto gehört.
String photoFailureKey(SubmissionFailureKind kind) => switch (kind) {
  SubmissionFailureKind.photoLimit => 'creator.photo.send.limit',
  SubmissionFailureKind.photoMissing => 'creator.photo.send.missing',
  SubmissionFailureKind.photoOff => 'creator.photo.send.off',
  _ => 'creator.photo.send.refused',
};

/// Das Foto hielt das Abschicken auf. Ohne Foto geht die Geschichte nur, wenn
/// jemand das hier wählt (E-406).
Future<void> showPhotoFailure(
  BuildContext context,
  WidgetRef ref,
  SubmissionFailureKind kind, {
  required VoidCallback onSendWithout,
  required VoidCallback onLater,
}) {
  final AppStrings strings = ref.read(appStringsProvider);
  final bool isOn = ref.read(creatorPhotosAreOnProvider);
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialog) => _dialog(
      dialog,
      strings,
      title: strings.text('creator.photo.send.title'),
      body: photoFailureKey(kind),
      actions: <Widget>[
        // Bei erreichter Grenze hülfe auch ein anderes heute nicht.
        if (isOn &&
            (kind == SubmissionFailureKind.photoRefused ||
                kind == SubmissionFailureKind.photoMissing))
          _action(
            dialog,
            strings,
            'creator.photo.other',
            key: CreatorPhotoKeys.change,
            then: () => unawaited(askForPhoto(context, ref)),
          ),
        _action(
          dialog,
          strings,
          'creator.photo.sendWithout',
          key: CreatorPhotoKeys.sendWithout,
          then: onSendWithout,
        ),
        _action(
          dialog,
          strings,
          kind == SubmissionFailureKind.photoLimit
              ? 'creator.photo.sendTomorrow'
              : 'creator.photo.sendLater',
          key: CreatorPhotoKeys.later,
          then: onLater,
        ),
      ],
    ),
  );
}
