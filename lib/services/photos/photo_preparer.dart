/// Macht aus einem gewählten Foto die Datei, die hinausgeht (P127, F6).
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_source.dart';

/// Größer nimmt der Server keine Datei an.
const int photoMaxBytes = 2 * 1024 * 1024;

/// Ein geöffnetes Foto zum Zuschneiden.
///
/// [width] und [height] sind die Maße, in denen [PhotoCrop] rechnet. Sie sind
/// aufrecht und können kleiner sein als die der Datei, siehe
/// [PhotoPreparer.open].
final class OpenPhoto {
  /// Erzeugt es.
  const OpenPhoto({
    required this.width,
    required this.height,
    required this.picture,
  });

  /// Breite.
  final int width;

  /// Höhe.
  final int height;

  /// Das aufrechte Bild für den Schirm, höchstens 1600 Punkte lang. Wer es
  /// bekommt, gibt es mit [dispose] frei.
  final ui.Image picture;

  /// Gibt den Speicher frei.
  void dispose() => picture.dispose();
}

/// Das fertige Foto: ein aufrechtes JPEG ohne jede Angabe außer dem Bild.
final class PreparedPhoto {
  /// Erzeugt es.
  const PreparedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
    required this.sha256,
  });

  /// Die Datei.
  final Uint8List bytes;

  /// Breite.
  final int width;

  /// Höhe.
  final int height;

  /// Prüfsumme von [bytes], 64 Hexziffern. Der Server vergleicht damit, ob die
  /// Datei heil ankam.
  final String sha256;
}

/// Öffnet und bereitet Fotos auf.
abstract interface class PhotoPreparer {
  /// Öffnet [photo]. Ein sehr großes Bild rechnet ab hier mit höchstens 4096
  /// Punkten: 48 Megapixel in voller Größe wären knapp 200 MB im Speicher.
  /// Scheitert nur mit [PhotoFailure].
  Future<OpenPhoto> open(PickedPhoto photo);

  /// Schneidet zu, dreht, verkleinert und schreibt das JPEG neu. Aus der alten
  /// Datei wandert dabei kein Byte hinüber. Scheitert nur mit [PhotoFailure].
  Future<PreparedPhoto> prepare(PickedPhoto photo, PhotoCrop crop);
}

/// Der untätige Standard.
const PhotoPreparer unavailablePhotoPreparer = _UnavailablePhotoPreparer();

final class _UnavailablePhotoPreparer implements PhotoPreparer {
  const _UnavailablePhotoPreparer();

  @override
  Future<OpenPhoto> open(PickedPhoto photo) async =>
      throw const PhotoFailure(PhotoTrouble.unreadable);

  @override
  Future<PreparedPhoto> prepare(PickedPhoto photo, PhotoCrop crop) async =>
      throw const PhotoFailure(PhotoTrouble.unreadable);
}
