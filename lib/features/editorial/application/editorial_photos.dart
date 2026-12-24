/// Fotos in der Redaktion: was wartet, das Bild dazu und die halbe Arbeit
/// daran (P127, F11).
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob die Redaktion Fotos prüft. `lib/app/` schaltet es mit `creator-photo`
/// ein; ohne ihn geht keine Anfrage dazu hinaus.
final editorialPhotosAreOnProvider = Provider<bool>((ref) => false);

/// Der Weg zum Server. Der Standard stellt keine Anfrage.
final editorialPhotoRepositoryProvider = Provider<EditorialPhotoRepository>(
  (ref) => unavailableEditorialPhotoRepository,
);

/// Die halbe Arbeit am Gerät.
final photoWorkStoreProvider = Provider<PhotoWorkStore>(
  (ref) => InMemoryPhotoWorkStore(),
);

/// Die wartenden Fotos.
final class ReviewPhotos {
  /// Erzeugt sie.
  const ReviewPhotos(this.photos, {this.refusal});

  /// Das Dringende zuerst.
  final List<ReviewPhoto> photos;

  /// Der Server zeigt keine, und daran ändert auch ein zweiter Versuch nichts.
  final EditorialFailureKind? refusal;

  /// Ob der Server noch gar keine Fotos kennt.
  bool get isMissing => refusal == EditorialFailureKind.notAvailableYet;
}

/// Alles, was für ein Konto zu prüfen ist. Leer, wenn Fotos ausgeschaltet sind.
// Der Typ der Familie liegt in `flutter_riverpod/misc.dart`.
// ignore: strict_top_level_inference
final reviewPhotosProvider = FutureProvider.autoDispose
    .family<ReviewPhotos, String>((Ref ref, String account) async {
      if (!ref.watch(editorialPhotosAreOnProvider)) {
        return const ReviewPhotos(<ReviewPhoto>[]);
      }
      refreshAfterAbsence(ref);
      final PhotoWorks works = ref.read(photoWorksProvider.notifier);
      final ReviewPhotos open = await loadWithRecovery(ref, () async {
        try {
          return ReviewPhotos(
            await ref
                .watch(editorialPhotoRepositoryProvider)
                .photosToReview(account),
          );
        } on EditorialFailure catch (failure) {
          if (failure.kind == EditorialFailureKind.notAllowed ||
              failure.kind == EditorialFailureKind.notAvailableYet) {
            return ReviewPhotos(const <ReviewPhoto>[], refusal: failure.kind);
          }
          rethrow;
        }
      });
      if (ref.mounted && open.refusal == null) {
        works.keepOnly(account, open.photos);
      }
      return open;
    }, retry: leaveToLoadRecovery);

/// Macht aus einer Datei ein Bild. Tests setzen ein fertiges ein.
final photoDecoderProvider = Provider<Future<ui.Image> Function(Uint8List)>(
  (ref) => (Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  },
);

/// Das Bild unter einem Pfad, `null` wenn es keines (mehr) gibt.
///
/// Es liegt nur im Arbeitsspeicher und nur, solange es jemand ansieht: nicht im
/// Bildspeicher von Flutter und auf keinem Datenträger.
// ignore: strict_top_level_inference
final reviewPictureProvider = FutureProvider.autoDispose
    .family<ui.Image?, String>((Ref ref, String path) async {
      final String? account = ref.watch(editorialAccountProvider);
      if (account == null) {
        return null;
      }
      final Future<ui.Image> Function(Uint8List) decode = ref.watch(
        photoDecoderProvider,
      );
      final Uint8List? bytes = await loadWithRecovery(ref, () async {
        try {
          return await ref
              .watch(editorialPhotoRepositoryProvider)
              .picture(account, path);
        } on EditorialFailure catch (failure) {
          if (failure.kind == EditorialFailureKind.gone) {
            // Dann steht vielleicht auch das Foto nicht mehr in der Liste.
            if (ref.mounted) {
              ref.invalidate(reviewPhotosProvider(account));
            }
            return null;
          }
          rethrow;
        }
      });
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

/// Was an den Fotos schon getan ist, je Kennung.
final photoWorksProvider = NotifierProvider<PhotoWorks, Map<String, PhotoWork>>(
  PhotoWorks.new,
);

/// Siehe [photoWorksProvider].
class PhotoWorks extends Notifier<Map<String, PhotoWork>> {
  @override
  Map<String, PhotoWork> build() {
    final String? account = ref.watch(editorialAccountProvider);
    return account == null
        ? const <String, PhotoWork>{}
        : ref.watch(photoWorkStoreProvider).read(account);
  }

  /// Die Arbeit am Foto [id], leer wenn es keine gibt.
  PhotoWork of(String id) => state[id] ?? PhotoWork(photoId: id);

  /// Ändert die Arbeit am Foto [id] und legt sie ab.
  void update(String id, PhotoWork Function(PhotoWork work) change) =>
      _save(<String, PhotoWork>{...state, id: change(of(id))});

  /// Vergisst die Arbeit am Foto [id].
  void forget(String id) {
    if (state.containsKey(id)) {
      _save(<String, PhotoWork>{...state}..remove(id));
    }
  }

  /// Behält nur, was zu einem der [photos] gehört.
  void keepOnly(String account, List<ReviewPhoto> photos) {
    if (ref.read(editorialAccountProvider) != account) {
      return;
    }
    final Map<String, PhotoWork> kept = <String, PhotoWork>{
      for (final ReviewPhoto photo in photos) photo.id: ?state[photo.id],
    };
    if (kept.length != state.length) {
      _save(kept);
    }
  }

  void _save(Map<String, PhotoWork> works) {
    final String? account = ref.read(editorialAccountProvider);
    if (account == null) {
      return;
    }
    state = works;
    reportDetached(
      ref.read(photoWorkStoreProvider).write(account, works),
      origin: 'editorial.photoWork',
    );
  }
}
