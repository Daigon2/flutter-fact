/// [PhotoSource] über `image_picker` (P127, F6).
library;

import 'package:fact_app/services/photos/device_photo_files.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Erfüllt [PhotoSource].
///
/// Auf Android öffnet das Paket die Kamera-App und die Auswahl des Systems;
/// beides geht ohne Erlaubnis, solange `CAMERA` nicht im Manifest steht. Auf
/// iOS fragt nur die Kamera. Die Mediathek fragte dort trotzdem, wenn
/// `requestFullMetadata` anbliebe, also ist es aus: gebraucht wird nichts davon.
class ImagePickerPhotoSource implements PhotoSource {
  /// Erzeugt die Quelle. Was sie liefert, liegt in [_files].
  ImagePickerPhotoSource(this._files, {ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final DevicePhotoFiles _files;
  final ImagePicker _picker;

  @override
  Future<PickedPhoto> take() => _pick(ImageSource.camera);

  @override
  Future<PickedPhoto> choose() => _pick(ImageSource.gallery);

  Future<PickedPhoto> _pick(ImageSource source) async {
    final XFile? file;
    try {
      // Ohne Maße und Qualität: sonst schriebe das Paket eine zweite Datei und
      // kopierte den Aufnahmeort hinein (E-411).
      file = await _picker.pickImage(
        source: source,
        requestFullMetadata: false,
      );
    } on PlatformException catch (error) {
      throw PhotoFailure(_troubleOf(error.code));
    } on MissingPluginException {
      throw const PhotoFailure(PhotoTrouble.noCamera);
    }
    if (file == null) {
      throw const PhotoFailure(PhotoTrouble.cancelled);
    }
    return _files.adopt(file.path);
  }

  static PhotoTrouble _troubleOf(String code) => switch (code) {
    // iOS fragt nur beim ersten Mal, danach hilft nur der Schalter.
    'camera_access_denied' => PhotoTrouble.deniedForever,
    'camera_access_restricted' => PhotoTrouble.denied,
    'no_available_camera' => PhotoTrouble.noCamera,
    // Doppelt getippt: das erste Fenster ist noch offen.
    'already_active' || 'multiple_request' => PhotoTrouble.cancelled,
    _ => PhotoTrouble.unreadable,
  };

  @override
  Future<PickedPhoto?> recoverLost() async {
    final LostDataResponse lost;
    try {
      lost = await _picker.retrieveLostData();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } on UnimplementedError {
      // Das gibt es nur auf Android.
      return null;
    }
    final List<XFile> files = lost.files ?? <XFile>[?lost.file];
    if (files.isEmpty) {
      return null;
    }
    try {
      return await _files.adopt(files.last.path);
    } on PhotoFailure {
      return null;
    }
  }

  @override
  Future<void> discard(PickedPhoto photo) => _files.release(photo);
}
