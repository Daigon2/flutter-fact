/// Testbilder, im Test selbst erzeugt: im Repo liegt kein Foto.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Vier Farben, damit jede Drehung und Spiegelung auffällt: oben links Rot,
/// oben rechts Grün, unten links Blau, unten rechts Gelb.
img.Image quarters(int width, int height) {
  final img.Image picture = img.Image(width: width, height: height);
  for (final img.Pixel pixel in picture) {
    final bool left = pixel.x < width / 2;
    final bool top = pixel.y < height / 2;
    pixel.setRgb(
      top == left && top || !top && !left ? 220 : 20,
      !left ? 200 : 20,
      !top && left ? 220 : 20,
    );
  }
  return picture;
}

/// Welche der vier Farben bei [x], [y] steht.
String quarterAt(img.Image picture, int x, int y) {
  final img.Pixel pixel = picture.getPixel(x, y);
  return switch ((pixel.r > 120, pixel.g > 120, pixel.b > 120)) {
    (true, false, false) => 'rot',
    (false, true, false) => 'grün',
    (false, false, true) => 'blau',
    (true, true, false) => 'gelb',
    _ => '${pixel.r} ${pixel.g} ${pixel.b}',
  };
}

/// Die vier Ecken im Lesesinn.
List<String> corners(img.Image picture) => <String>[
  for (final (double x, double y) in const <(double, double)>[
    (0.1, 0.1),
    (0.9, 0.1),
    (0.1, 0.9),
    (0.9, 0.9),
  ])
    quarterAt(
      picture,
      (picture.width * x).floor(),
      (picture.height * y).floor(),
    ),
];

/// [upright], so gespeichert, wie eine Kamera es mit [orientation] ablegt.
img.Image storedAs(img.Image upright, int orientation) {
  img.Image turned(num angle) => img.copyRotate(upright, angle: angle);
  img.Image mirrored(img.Image of) => img.flipHorizontal(of);
  return switch (orientation) {
    1 => upright,
    2 => mirrored(upright),
    3 => turned(180),
    4 => img.flipVertical(upright),
    5 => mirrored(turned(90)),
    6 => turned(270),
    7 => mirrored(turned(270)),
    8 => turned(90),
    _ => throw ArgumentError.value(orientation),
  };
}

/// Rauschen, das sich schlecht packen lässt.
img.Image noise(int width, int height) {
  final Random random = Random(7);
  final img.Image picture = img.Image(width: width, height: height);
  final Uint8List bytes = picture.toUint8List();
  for (int i = 0; i < bytes.length; i++) {
    bytes[i] = random.nextInt(256);
  }
  return picture;
}

/// Woran man die Angaben der Kamera wiederfindet.
const String cameraName = 'FACT-Testkamera';

/// Ein JPEG wie von einem Handy: Kamera, Aufnahmeort, Drehung, Vorschaubild,
/// dazu XMP und ein Kommentar.
Uint8List cameraJpeg(img.Image picture, {int orientation = 1}) {
  picture.exif = img.ExifData();
  final Uint8List plain = img.encodeJpg(picture, quality: 90);
  final Uint8List thumbnail = img.encodeJpg(quarters(16, 12));
  final BytesBuilder file = BytesBuilder()
    ..add(plain.sublist(0, 2))
    ..add(_segment(0xe1, _exif(orientation, thumbnail)))
    ..add(
      _segment(
        0xe1,
        ascii.encode(
          'http://ns.adobe.com/xap/1.0/\x00<x:xmpmeta>$cameraName '
          'exif:GPSLatitude="48,8.2N"</x:xmpmeta>',
        ),
      ),
    )
    ..add(_segment(0xfe, ascii.encode('Kommentar $cameraName')))
    ..add(plain.sublist(2));
  return file.toBytes();
}

Uint8List _segment(int marker, List<int> body) => Uint8List.fromList(<int>[
  0xff,
  marker,
  (body.length + 2) >> 8,
  (body.length + 2) & 0xff,
  ...body,
]);

/// `Exif`, dann ein TIFF mit Marke, Drehung, GPS und Vorschaubild.
List<int> _exif(int orientation, Uint8List thumbnail) {
  final BytesBuilder tiff = BytesBuilder();
  void u16(int value) => tiff.add(<int>[value >> 8, value & 0xff]);
  void u32(int value) {
    u16(value >> 16);
    u16(value & 0xffff);
  }

  void entry(int tag, int type, int count, int value, {bool isShort = false}) {
    u16(tag);
    u16(type);
    u32(count);
    if (isShort) {
      u16(value);
      u16(0);
    } else {
      u32(value);
    }
  }

  final List<int> make = <int>[...ascii.encode(cameraName), 0];
  const int ifd0 = 8;
  const int gps = ifd0 + 2 + 3 * 12 + 4;
  const int ifd1 = gps + 2 + 4 * 12 + 4;
  const int data = ifd1 + 2 + 3 * 12 + 4;
  const int latitude = data;
  const int longitude = latitude + 24;
  const int name = longitude + 24;
  final int preview = name + make.length;
  tiff.add(ascii.encode('MM'));
  u16(42);
  u32(ifd0);
  u16(3);
  entry(0x010f, 2, make.length, name);
  entry(0x0112, 3, 1, orientation, isShort: true);
  entry(0x8825, 4, 1, gps);
  u32(ifd1);
  // 48° 8' 14" N, 11° 34' 31" O: der Marienplatz.
  u16(4);
  entry(1, 2, 2, 0x4e000000);
  entry(2, 5, 3, latitude);
  entry(3, 2, 2, 0x45000000);
  entry(4, 5, 3, longitude);
  u32(0);
  u16(3);
  entry(0x0103, 3, 1, 6, isShort: true);
  entry(0x0201, 4, 1, preview);
  entry(0x0202, 4, 1, thumbnail.length);
  u32(0);
  for (final int part in const <int>[48, 8, 14, 11, 34, 31]) {
    u32(part);
    u32(1);
  }
  tiff
    ..add(make)
    ..add(thumbnail);
  return <int>[...ascii.encode('Exif'), 0, 0, ...tiff.toBytes()];
}

/// Die Abschnitte eines JPEG bis zu den Bilddaten.
List<({int marker, Uint8List body})> jpegSegments(Uint8List bytes) {
  final List<({int marker, Uint8List body})> found =
      <({int marker, Uint8List body})>[];
  int at = 2;
  while (at < bytes.length) {
    final int marker = bytes[at + 1];
    final int length = bytes[at + 2] << 8 | bytes[at + 3];
    found.add((
      marker: marker,
      body: Uint8List.sublistView(bytes, at + 4, at + 2 + length),
    ));
    at += 2 + length;
    if (marker == 0xda) {
      break;
    }
  }
  return found;
}

/// Ob [text] irgendwo in [bytes] steht.
bool holds(Uint8List bytes, String text) => latin1.decode(bytes).contains(text);

/// Ein Ordner für einen Test.
Directory testFolder() => Directory.systemTemp.createTempSync('fact_fotos');
