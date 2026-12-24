/// [PhotoPreparer] über die Flutter-Engine und `image` (P127, F6).
///
/// Lesen kann die Engine auch HEIC, das `image` nicht kennt, und sie verkleinert
/// schon beim Lesen. Schreiben kann sie kein JPEG, das macht `image`. In das
/// JPEG kommen nur Bildpunkte: weder Aufnahmeort noch Kamera noch Vorschaubild
/// haben einen Weg dorthin. Auf die Verkleinerung von `image_picker` ist dafür
/// kein Verlass, sie schreibt den Aufnahmeort in die kleine Datei hinüber
/// (E-411).
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_crop_painting.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:fact_app/services/photos/sha256.dart';
import 'package:image/image.dart' as img;

/// Größere Dateien öffnet die App nicht. Ein Foto mit 200 Megapixeln hat etwa
/// halb so viel.
const int photoMaxFileBytes = 80 * 1024 * 1024;

/// So viele Bildpunkte darf ein JPEG haben. Die Engine liest es gleich
/// verkleinert, deshalb kostet auch ein großes wenig Speicher.
const int photoMaxJpegPixels = 210 * 1000 * 1000;

/// So viele darf jede andere Datei haben. Die liest die Engine erst ganz und
/// verkleinert danach; 50 Megapixel sind dann schon 200 MB.
const int photoMaxPixels = 50 * 1000 * 1000;

/// Damit rechnet der Zuschnitt höchstens.
const int photoWorkingSide = 4096;

/// Siehe [photoWorkingSide]. Ein sehr breites Bild darf länger bleiben, damit
/// seine kurze Seite reicht.
({int width, int height}) photoWorkingSize(int width, int height) {
  final double scale = math.min(
    1,
    math.max(
      photoWorkingSide / math.max(width, height),
      photoShortestSide / math.min(width, height),
    ),
  );
  return (width: (width * scale).round(), height: (height * scale).round());
}

/// Erfüllt [PhotoPreparer].
class EnginePhotoPreparer implements PhotoPreparer {
  /// Erzeugt ihn.
  const EnginePhotoPreparer();

  @override
  Future<OpenPhoto> open(PickedPhoto photo) => _reading(photo, (
    ui.ImageDescriptor source,
    ({int width, int height}) size,
  ) async {
    final double scale = math.min(
      1,
      photoLongestSide / math.max(size.width, size.height),
    );
    return OpenPhoto(
      width: size.width,
      height: size.height,
      picture: await _decode(
        source,
        (size.width * scale).round(),
        (size.height * scale).round(),
      ),
    );
  });

  @override
  Future<PreparedPhoto> prepare(PickedPhoto photo, PhotoCrop crop) => _reading(
    photo,
    (ui.ImageDescriptor source, ({int width, int height}) size) async {
      final ({int width, int height}) output = crop.output;
      // Nur so groß lesen, wie der Ausschnitt es braucht.
      final double scale = math.min(1, output.width / crop.width);
      final ui.Image picture = await _decode(
        source,
        (size.width * scale).round(),
        (size.height * scale).round(),
      );
      final ByteData? pixels;
      try {
        pixels = await _pixels(picture, crop, output);
      } finally {
        picture.dispose();
      }
      if (pixels == null) {
        throw const PhotoFailure(PhotoTrouble.unreadable);
      }
      final TransferableTypedData raw = TransferableTypedData.fromList(
        <TypedData>[pixels],
      );
      return _writeElsewhere(raw, output.width, output.height);
    },
  );

  /// Eine eigene Funktion, damit der Isolate nur mitbekommt, was er braucht.
  static Future<PreparedPhoto> _writeElsewhere(
    TransferableTypedData raw,
    int width,
    int height,
  ) => Isolate.run(
    () => writePhoto(raw.materialize().asUint8List(), width, height),
  );

  static Future<T> _reading<T>(
    PickedPhoto photo,
    Future<T> Function(
      ui.ImageDescriptor source,
      ({int width, int height}) size,
    )
    read,
  ) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? source;
    try {
      final _PhotoFile file = await _inspect(photo.path);
      if (file == _PhotoFile.tooLarge) {
        throw const PhotoFailure(PhotoTrouble.tooLarge);
      }
      if (file == _PhotoFile.broken) {
        throw const PhotoFailure(PhotoTrouble.unreadable);
      }
      buffer = await ui.ImmutableBuffer.fromFilePath(photo.path);
      source = await ui.ImageDescriptor.encoded(buffer);
      if (source.width * source.height >
          (file == _PhotoFile.jpeg ? photoMaxJpegPixels : photoMaxPixels)) {
        throw const PhotoFailure(PhotoTrouble.tooLarge);
      }
      if (PhotoCrop.isTooSmall(source.width, source.height)) {
        throw const PhotoFailure(PhotoTrouble.tooSmall);
      }
      return await read(source, photoWorkingSize(source.width, source.height));
    } on PhotoFailure {
      rethrow;
    } on Object {
      // Die Engine wirft je nach Fehler etwas anderes, manches mit dem Pfad
      // darin. Nach außen geht nur, dass dieses Bild nicht geht.
      throw const PhotoFailure(PhotoTrouble.unreadable);
    } finally {
      source?.dispose();
      buffer?.dispose();
    }
  }

  static Future<_PhotoFile> _inspect(String path) =>
      Isolate.run(() => _inspectNow(path));

  static _PhotoFile _inspectNow(String path) {
    final File file = File(path);
    final int length = file.lengthSync();
    if (length > photoMaxFileBytes) {
      return _PhotoFile.tooLarge;
    }
    final Uint8List bytes = file.readAsBytesSync();
    if (bytes.length < 4) {
      return _PhotoFile.broken;
    }
    if (bytes[0] != 0xff || bytes[1] != 0xd8) {
      return _PhotoFile.other;
    }
    return isWholeJpeg(bytes) ? _PhotoFile.jpeg : _PhotoFile.broken;
  }

  static Future<ui.Image> _decode(
    ui.ImageDescriptor source,
    int width,
    int height,
  ) async {
    final ui.Codec codec = await source.instantiateCodec(
      targetWidth: width,
      targetHeight: height,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<ByteData?> _pixels(
    ui.Image picture,
    PhotoCrop crop,
    ({int width, int height}) output,
  ) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    paintPhotoCrop(
      canvas,
      ui.Size(output.width.toDouble(), output.height.toDouble()),
      picture,
      crop,
    );
    final ui.Picture drawing = recorder.endRecording();
    ui.Image? cut;
    try {
      cut = await drawing.toImage(output.width, output.height);
      return await cut.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      cut?.dispose();
      drawing.dispose();
    }
  }
}

enum _PhotoFile { jpeg, other, broken, tooLarge }

/// Ob nach den Bilddaten ein Ende kommt. Die Engine zeigt ein halb übertragenes
/// JPEG mit grauem Rest, statt es abzulehnen.
///
/// Gesucht wird erst hinter dem Kopf: das Vorschaubild darin hat ein eigenes
/// Ende. Hinter dem Ende darf noch etwas kommen, manche Handys hängen dort ein
/// kurzes Video an.
bool isWholeJpeg(Uint8List bytes) {
  int at = 2;
  while (at + 4 <= bytes.length) {
    if (bytes[at] != 0xff) {
      return false;
    }
    final int marker = bytes[at + 1];
    if (marker == 0xff) {
      at++;
      continue;
    }
    final int length = bytes[at + 2] << 8 | bytes[at + 3];
    if (length < 2) {
      return false;
    }
    at += 2 + length;
    if (marker == 0xda) {
      for (int i = at; i + 1 < bytes.length; i++) {
        if (bytes[i] == 0xff && bytes[i + 1] == 0xd9) {
          return true;
        }
      }
      return false;
    }
  }
  return false;
}

/// Schreibt aus [rgba] das JPEG, höchstens [photoMaxBytes] groß: Qualität 82,
/// sonst 75, sonst 65, sonst mit 1280 Punkten.
///
/// Rechnet mehrere hundert Millisekunden und gehört nie in den Hauptstrang.
PreparedPhoto writePhoto(
  Uint8List rgba,
  int width,
  int height, {
  int maxBytes = photoMaxBytes,
}) {
  img.Image picture = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  );
  Uint8List write(int quality) =>
      img.encodeJpg(picture, quality: quality, chroma: img.JpegChroma.yuv420);

  Uint8List bytes = write(82);
  for (final int quality in const <int>[75, 65]) {
    if (bytes.length > maxBytes) {
      bytes = write(quality);
    }
  }
  if (bytes.length > maxBytes && math.max(width, height) > 1280) {
    picture = img.copyResize(
      picture,
      width: width >= height ? 1280 : null,
      height: width >= height ? null : 1280,
      interpolation: img.Interpolation.average,
    );
    bytes = write(65);
  }
  if (bytes.length > maxBytes) {
    throw const PhotoFailure(PhotoTrouble.tooLarge);
  }
  return PreparedPhoto(
    bytes: bytes,
    width: picture.width,
    height: picture.height,
    sha256: sha256Hex(bytes),
  );
}
