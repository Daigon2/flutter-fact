import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fact_app/services/photos/engine_photo_preparer.dart';
import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'test_photos.dart';

void main() {
  const EnginePhotoPreparer preparer = EnginePhotoPreparer();
  late Directory folder;

  setUp(() => folder = testFolder());
  tearDown(() => folder.deleteSync(recursive: true));

  PickedPhoto photo(List<int> bytes, [String name = 'bild.jpg']) {
    final File file = File('${folder.path}/$name')..writeAsBytesSync(bytes);
    return PickedPhoto(file.path);
  }

  Future<PreparedPhoto> whole(PickedPhoto picked, {int turns = 0}) async {
    final OpenPhoto open = await preparer.open(picked);
    addTearDown(open.dispose);
    return preparer.prepare(
      picked,
      PhotoCrop.whole(open.width, open.height, turns: turns),
    );
  }

  Matcher fails(PhotoTrouble trouble) => throwsA(
    isA<PhotoFailure>().having((PhotoFailure f) => f.trouble, 'Grund', trouble),
  );

  group('Q1: Aufnahmeort, Kamera und Vorschaubild', () {
    test('das Testbild bringt alles mit', () {
      final Uint8List bytes = cameraJpeg(quarters(800, 600));
      final img.ExifData exif = img.decodeJpgExif(bytes)!;
      expect(exif.gpsIfd.isEmpty, isFalse);
      expect(exif.imageIfd['Make'].toString(), contains(cameraName));
      expect(holds(bytes, cameraName), isTrue);
    });

    test('nichts davon steht in den fertigen Bytes', () async {
      final PreparedPhoto result = await whole(
        photo(cameraJpeg(quarters(800, 600))),
      );
      for (final String trace in <String>[
        cameraName,
        'Exif',
        'GPS',
        'xmpmeta',
        'http',
      ]) {
        expect(holds(result.bytes, trace), isFalse, reason: trace);
      }
      expect(img.decodeJpgExif(result.bytes)?.isEmpty ?? true, isTrue);
    });

    test(
      'nur Abschnitte, die zum Bild gehören, und kein zweites Bild',
      () async {
        final Uint8List bytes = (await whole(
          photo(cameraJpeg(quarters(800, 600))),
        )).bytes;
        final List<({int marker, Uint8List body})> segments = jpegSegments(
          bytes,
        );
        expect(
          segments.map((s) => s.marker).toSet(),
          // JFIF, Tabellen, Maße, Bilddaten.
          everyElement(isIn(<int>[0xe0, 0xdb, 0xc0, 0xc4, 0xda])),
        );
        final Uint8List jfif = segments
            .firstWhere((s) => s.marker == 0xe0)
            .body;
        expect(jfif, hasLength(14), reason: 'ohne eingebettetes Vorschaubild');
        int starts = 0;
        for (int i = 0; i + 2 < bytes.length; i++) {
          if (bytes[i] == 0xff &&
              bytes[i + 1] == 0xd8 &&
              bytes[i + 2] == 0xff) {
            starts++;
          }
        }
        expect(starts, 1);
      },
    );
  });

  group('Q2: jede Drehung der Kamera liegt aufrecht', () {
    for (int orientation = 1; orientation <= 8; orientation++) {
      test('$orientation', () async {
        final PreparedPhoto result = await whole(
          photo(
            cameraJpeg(
              storedAs(quarters(800, 600), orientation),
              orientation: orientation,
            ),
          ),
        );
        expect((result.width, result.height), (800, 600));
        expect(corners(img.decodeJpg(result.bytes)!), <String>[
          'rot',
          'grün',
          'blau',
          'gelb',
        ]);
      });
    }
  });

  group('Q3: ein großes Bild', () {
    test(
      '8000 × 6000 gibt 1600 × 1200 und höchstens 2 MB',
      () async {
        final PreparedPhoto result = await whole(
          photo(img.encodeJpg(noise(8000, 6000), quality: 70)),
        );
        expect((result.width, result.height), (1600, 1200));
        expect(result.bytes.length, lessThanOrEqualTo(photoMaxBytes));
        final img.Image read = img.decodeJpg(result.bytes)!;
        expect((read.width, read.height), (1600, 1200));
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );

    test('Rauschen in voller Schärfe bleibt unter der Grenze', () {
      final Uint8List rgba = noise(
        1600,
        1200,
      ).convert(numChannels: 4, alpha: 255).toUint8List();
      final PreparedPhoto result = writePhoto(rgba, 1600, 1200);
      expect(result.bytes.length, lessThanOrEqualTo(photoMaxBytes));
      expect(math.min(result.width, result.height), greaterThanOrEqualTo(600));
    });

    test('erst weniger Qualität, dann 1280 Punkte, dann Schluss', () {
      final Uint8List rgba = noise(
        1600,
        1200,
      ).convert(numChannels: 4, alpha: 255).toUint8List();
      PreparedPhoto write(int maxBytes) =>
          writePhoto(rgba, 1600, 1200, maxBytes: maxBytes);

      final PreparedPhoto best = write(1 << 30);
      final PreparedPhoto less = write(best.bytes.length - 1);
      expect(less.width, 1600);
      expect(less.bytes.length, lessThan(best.bytes.length));
      final PreparedPhoto small = write(best.bytes.length ~/ 2);
      expect((small.width, small.height), (1280, 960));
      expect(() => write(1000), throwsA(isA<PhotoFailure>()));
    });

    test('gerechnet wird mit höchstens 4096 Punkten', () {
      expect(photoWorkingSize(8000, 6000), (width: 4096, height: 3072));
      expect(photoWorkingSize(1200, 900), (width: 1200, height: 900));
      // Ein Panorama behielte sonst zu wenig Höhe.
      expect(photoWorkingSize(12000, 1200), (width: 6000, height: 600));
    });
  });

  group('Q4: kein lesbares Bild', () {
    test('leer, Text, halb', () async {
      final Uint8List jpeg = cameraJpeg(noise(900, 700));
      for (final (String name, List<int> bytes) in <(String, List<int>)>[
        ('leer', <int>[]),
        ('Text', 'Das ist kein Bild, es heißt nur so.'.codeUnits),
        ('halb', jpeg.sublist(0, jpeg.length ~/ 2)),
      ]) {
        await expectLater(
          preparer.open(photo(bytes, '$name.jpg')),
          fails(PhotoTrouble.unreadable),
          reason: name,
        );
      }
    });

    test(
      'eine fehlende Datei',
      () => expectLater(
        preparer.open(PickedPhoto('${folder.path}/weg.jpg')),
        fails(PhotoTrouble.unreadable),
      ),
    );

    test('mehr Bildpunkte, als das Handy trägt', () async {
      // Ein PNG liest die Engine erst ganz. 9000 × 6000 passen in ein paar
      // Kilobyte und wären 216 MB im Speicher.
      final Uint8List png = img.encodePng(
        img.Image(
          width: 9000,
          height: 6000,
          numChannels: 1,
          format: img.Format.uint1,
        ),
      );
      await expectLater(
        preparer.open(photo(png, 'bombe.png')),
        fails(PhotoTrouble.tooLarge),
      );
    });

    test('ein angehängtes Video hinter dem Bild stört nicht', () async {
      final Uint8List jpeg = cameraJpeg(quarters(800, 600));
      final OpenPhoto open = await preparer.open(
        photo(<int>[...jpeg, ...List<int>.filled(5000, 7)]),
      );
      addTearDown(open.dispose);
      expect((open.width, open.height), (800, 600));
    });
  });

  test('Q5: gedreht wird im Uhrzeigersinn, viermal ist wie keinmal', () async {
    final PickedPhoto picked = photo(cameraJpeg(quarters(800, 800)));
    final PreparedPhoto once = await whole(picked, turns: 1);
    expect(corners(img.decodeJpg(once.bytes)!), <String>[
      'blau',
      'rot',
      'gelb',
      'grün',
    ]);
    final PhotoCrop start = PhotoCrop.whole(800, 800);
    final PhotoCrop round = start.turned().turned().turned().turned();
    expect(round, start);
    expect(
      (await preparer.prepare(picked, round)).bytes,
      (await preparer.prepare(picked, start)).bytes,
    );
  });

  test('Q6: 599 geht nicht, 600 schon', () async {
    await expectLater(
      preparer.open(photo(img.encodeJpg(quarters(900, 599)))),
      fails(PhotoTrouble.tooSmall),
    );
    final PreparedPhoto result = await whole(
      photo(img.encodeJpg(quarters(900, 600)), 'ok.jpg'),
    );
    expect((result.width, result.height), (800, 600));
  });

  test('ein Ausschnitt zeigt genau seine Stelle', () async {
    final PickedPhoto picked = photo(img.encodeJpg(quarters(4000, 3000)));
    // Ganz hinein und in die Ecke unten rechts.
    final PhotoCrop crop = PhotoCrop.whole(4000, 3000).zoomedBy(4, x: 1, y: 1);
    final PreparedPhoto result = await preparer.prepare(picked, crop);
    expect((result.width, result.height), (1000, 750));
    expect(
      corners(img.decodeJpg(result.bytes)!),
      List<String>.filled(4, 'gelb'),
    );
  });

  test('Durchsichtiges wird weiß, nicht schwarz', () async {
    final Uint8List png = img.encodePng(
      img.Image(width: 800, height: 600, numChannels: 4),
    );
    final PreparedPhoto result = await whole(photo(png, 'logo.png'));
    final img.Pixel pixel = img.decodeJpg(result.bytes)!.getPixel(400, 300);
    expect(pixel.r, greaterThan(250));
  });
}
