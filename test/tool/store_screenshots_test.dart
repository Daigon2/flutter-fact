import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/store_screenshots.dart';

/// Das Werkzeug für die Store-Bilder und die Bilder, die im Repo liegen (P87).
void main() {
  group('PNG ohne Alphakanal', () {
    test('das geschriebene Bild kommt Pixel für Pixel zurück', () async {
      const int width = 37;
      const int height = 23;
      final math.Random random = math.Random(87);
      final Uint8List rgb = Uint8List.fromList(<int>[
        for (int i = 0; i < width * height; i++) ...<int>[
          i % 256,
          i < 300 ? 200 : random.nextInt(256),
          (i ~/ width) * 9 % 256,
        ],
      ]);

      final Uint8List png = encodeRgbPng(width, height, rgb);
      final PngInfo info = PngInfo.parse(png);
      expect((info.width, info.height), (width, height));
      expect(info.isRgbWithoutAlpha, isTrue);

      final ui.Codec codec = await ui.instantiateImageCodec(png);
      final ui.Image image = (await codec.getNextFrame()).image;
      final Uint8List rgba = (await image.toByteData())!.buffer.asUint8List();
      expect(<int>[
        for (int i = 0; i < width * height; i++)
          ...rgba.sublist(i * 4, i * 4 + 3),
      ], rgb);
    });

    test('eine falsche Datenmenge wird abgelehnt', () {
      expect(() => encodeRgbPng(2, 2, Uint8List(11)), throwsArgumentError);
    });
  });

  group('Aufnahme vom Emulator', () {
    Uint8List raw(int width, int height, {int format = 1}) {
      final BytesBuilder bytes = BytesBuilder();
      final ByteData head = ByteData(16)
        ..setUint32(0, width, Endian.little)
        ..setUint32(4, height, Endian.little)
        ..setUint32(8, format, Endian.little);
      bytes.add(head.buffer.asUint8List());
      for (int i = 0; i < width * height; i++) {
        bytes.add(<int>[i, i + 1, i + 2, 255]);
      }
      return bytes.toBytes();
    }

    test('der Ausschnitt beginnt links oben und lässt Alpha weg', () {
      final RawScreen screen = RawScreen.parse(raw(3, 2));
      expect(screen.cropRgb(2, 2), <int>[0, 1, 2, 1, 2, 3, 3, 4, 5, 4, 5, 6]);
    });

    test('ein zu großer Ausschnitt und ein fremdes Format fallen auf', () {
      expect(
        () => RawScreen.parse(raw(3, 2)).cropRgb(4, 2),
        throwsArgumentError,
      );
      expect(
        () => RawScreen.parse(raw(3, 2, format: 4)),
        throwsFormatException,
      );
      expect(() => RawScreen.parse(Uint8List(4)), throwsFormatException);
    });
  });

  group('Regeln der Stores, gelesen am 22.12.2026', () {
    test('Google Play: Zahl, Maße und Seitenverhältnis', () {
      const StoreTarget target = StoreTarget.googlePlay;
      expect(storeSceneNames.length, inInclusiveRange(4, 8));
      expect(target.width, greaterThanOrEqualTo(1080));
      expect(target.height, greaterThanOrEqualTo(1920));
      expect(target.height, lessThanOrEqualTo(3840));
      expect(target.width * 16, target.height * 9);
    });

    test('App Store: Zahl und Maße für das iPhone mit Dynamic Island', () {
      const StoreTarget target = StoreTarget.appStore;
      expect(storeSceneNames.length, inInclusiveRange(1, 10));
      expect(<(int, int)>[
        (1260, 2736),
        (1290, 2796),
        (1320, 2868),
      ], contains((target.width, target.height)));
    });
  });

  group('Reihen mit Handy (P100)', () {
    test('die Aufnahmen haben das Verhältnis heutiger Handys, 19,5 zu 9', () {
      expect(StoreTarget.mockup.width * 39, StoreTarget.mockup.height * 18);
      final List<StoreImage> captures = storeRowCaptures();
      expect(captures, hasLength(8));
      expect(storeSceneNames, containsAll(storeRowScenes));
      for (final StoreImage image in captures) {
        expect(image.target, StoreTarget.mockup);
        expect((image.width, image.height), (1080, 2340));
      }
      expect(
        captures.first.pathIn('C:/bilder'),
        'C:/bilder/quelle/de/01-karte.png',
      );
    });

    test('die Tablets haben 7 und 10 Zoll und zeigen die Tagesgeschichte', () {
      final List<StoreImage> captures = storeTabletCaptures();
      expect(captures, hasLength(16));
      expect(storeSceneNames, containsAll(storeTabletScenes));
      expect(storeTabletScenes, contains('06-tagesgeschichte'));
      for (final StoreTarget target in <StoreTarget>[
        StoreTarget.tablet7,
        StoreTarget.tablet10,
      ]) {
        expect(target.width * 16, target.height * 10);
        // Ab 600 Punkten an der kurzen Seite gilt das Layout für Tablets.
        expect(
          target.width / (target.density / 160),
          greaterThanOrEqualTo(600),
        );
      }
    });

    test('sie gehören nicht zu den Bildern, die ein Store bekommt', () {
      expect(
        storeImages().map((StoreImage image) => image.target).toSet(),
        <StoreTarget>{StoreTarget.googlePlay, StoreTarget.appStore},
      );
    });

    test('ein Ziel im Repo wird erkannt, auch über einen Umweg', () {
      expect(isInsideDirectory('.', '.'), isTrue);
      expect(isInsideDirectory('docs/store', '.'), isTrue);
      expect(isInsideDirectory('docs/../tool', '.'), isTrue);
      expect(isInsideDirectory('..', '.'), isFalse);
      expect(isInsideDirectory('../nebenan', '.'), isFalse);
      expect(isInsideDirectory('lib2', 'lib'), isFalse);
    });
  });

  group('Fertige Bilder', () {
    void expectComplete(StoreTarget target) {
      final List<StoreImage> images = storeImages()
          .where((StoreImage image) => image.target == target)
          .toList();
      final Set<String> files =
          Directory('$storeImageDirectory/${target.folder}')
              .listSync(recursive: true)
              .whereType<File>()
              .map((File file) => file.path.replaceAll(r'\', '/'))
              .toSet();
      expect(files, images.map((StoreImage image) => image.path).toSet());
      for (final StoreImage image in images) {
        final PngInfo info = PngInfo.parse(File(image.path).readAsBytesSync());
        expect(
          (info.width, info.height),
          (image.width, image.height),
          reason: image.path,
        );
        expect(info.isRgbWithoutAlpha, isTrue, reason: image.path);
      }
    }

    test('Google Play: beide Sprachen vollständig, exakt groß, ohne Alpha und '
        'zusammen klein genug fürs Repo', () {
      expectComplete(StoreTarget.googlePlay);
      final int bytes =
          Directory('$storeImageDirectory/${StoreTarget.googlePlay.folder}')
              .listSync(recursive: true)
              .whereType<File>()
              .fold(0, (int sum, File file) => sum + file.lengthSync());
      expect(bytes, lessThan(storeImageBudgetBytes));
    });

    test(
      'App Store: beide Sprachen vollständig, exakt groß und ohne Alpha',
      () => expectComplete(StoreTarget.appStore),
      // Der Satz liegt nicht im Repo, siehe `docs/rebuild/p87-screenshots.md`.
      skip:
          Directory(
            '$storeImageDirectory/${StoreTarget.appStore.folder}',
          ).existsSync()
          ? false
          : 'nicht erzeugt: dart run tool/store_screenshots.dart',
    );
  });
}
