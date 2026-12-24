/// Das freigegebene Nutzerfoto zu einer Geschichte (P127, F14).
///
/// Nichts davon kommt auf einen Datenträger oder in den Bildspeicher von
/// Flutter. Wer die Seite schließt, hat das Foto nicht mehr, und beim nächsten
/// Öffnen entscheidet wieder der Server.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob Nutzerfotos zu sehen sind. `lib/app/` schaltet sie mit `creator-photo`
/// ein.
final Provider<bool> userPhotosAreOnProvider = Provider<bool>((ref) => false);

/// Woher sie kommen. `lib/app/` setzt den Adapter ein.
final Provider<UserPhotoRepository> userPhotoRepositoryProvider =
    Provider<UserPhotoRepository>((ref) => unavailableUserPhotoRepository);

/// Welche Fotos auf diesem Handy nicht mehr erscheinen, je Kennung: gemeldet
/// und ausgeblendet, oder beim Melden schon weg. Gilt bis zum nächsten Start,
/// danach weiß es der Server.
final NotifierProvider<HiddenUserPhotos, Set<String>> hiddenUserPhotosProvider =
    NotifierProvider<HiddenUserPhotos, Set<String>>(HiddenUserPhotos.new);

/// Siehe [hiddenUserPhotosProvider].
class HiddenUserPhotos extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// Nimmt das Foto [id] sofort weg.
  void hide(String id) => state = <String>{...state, id};
}

/// Für wen und zu welcher Geschichte. Das Konto gehört dazu, weil ein Block das
/// Foto verbirgt: nach einem Wechsel zählt die alte Antwort nicht mehr.
typedef UserPhotoKey = ({String? account, FactId factId});

/// Welches Foto eine Geschichte hat.
///
/// Fragt nach einer längeren Pause noch einmal, auch für Gäste: es kann
/// inzwischen entfernt sein.
final userPhotoProvider = FutureProvider.autoDispose
    .family<UserPhoto?, UserPhotoKey>((Ref ref, UserPhotoKey key) {
      refreshAfterAbsence(ref);
      return loadWithRecovery(
        ref,
        () => ref.watch(userPhotoRepositoryProvider).of(key.factId),
      );
    }, retry: leaveToLoadRecovery);

/// Das Bild unter einem Pfad, `null` wenn es keines (mehr) gibt.
final _pictureProvider = FutureProvider.autoDispose
    .family<ui.Image?, ({String? account, String path})>((
      Ref ref,
      ({String? account, String path}) key,
    ) async {
      final Future<ui.Image> Function(Uint8List) decode = ref.watch(
        photoDecoderProvider,
      );
      final Uint8List? bytes = await loadWithRecovery(
        ref,
        () => ref.watch(userPhotoRepositoryProvider).picture(key.path),
      );
      if (bytes == null || !ref.mounted) {
        return null;
      }
      final ui.Image picture;
      try {
        picture = await decode(bytes);
      } on Exception {
        return null;
      }
      if (!ref.mounted) {
        picture.dispose();
        return null;
      }
      ref.onDispose(picture.dispose);
      return picture;
    }, retry: leaveToLoadRecovery);

/// Ein Foto, das ganz da ist.
typedef ShownUserPhoto = ({UserPhoto photo, ui.Image image});

/// Das Foto zu einer Geschichte, sobald es zu sehen sein darf und geladen ist.
/// Bis dahin `null`: Name und Melden ohne Foto ergäben keinen Sinn.
final shownUserPhotoProvider = Provider.autoDispose
    .family<ShownUserPhoto?, FactId>((Ref ref, FactId factId) {
      if (!ref.watch(userPhotosAreOnProvider)) {
        return null;
      }
      final String? account = ref.watch(collectedFactsAccountProvider);
      final UserPhoto? photo = ref
          .watch(userPhotoProvider((account: account, factId: factId)))
          .value;
      if (photo == null ||
          ref.watch(
            hiddenUserPhotosProvider.select(
              (Set<String> hidden) => hidden.contains(photo.id),
            ),
          )) {
        return null;
      }
      final AsyncValue<ui.Image?> picture = ref.watch(
        _pictureProvider((account: account, path: photo.path)),
      );
      // Lädt es neu, ist das alte schon freigegeben.
      final ui.Image? image = picture.isLoading ? null : picture.value;
      return image == null ? null : (photo: photo, image: image);
    });
