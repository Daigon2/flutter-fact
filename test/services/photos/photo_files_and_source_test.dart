import 'dart:io';

import 'package:fact_app/services/photos/device_photo_files.dart';
import 'package:fact_app/services/photos/image_picker_photo_source.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'test_photos.dart';

void main() {
  late Directory folder;
  late List<String> excluded;
  late DevicePhotoFiles files;

  setUp(() {
    folder = testFolder();
    excluded = <String>[];
    files = DevicePhotoFiles(
      support: () async => folder,
      exclude: (String path) async => excluded.add(path),
    );
  });
  tearDown(() => folder.deleteSync(recursive: true));

  List<String> filesLeft() => <String>[
    for (final FileSystemEntity entity in folder.listSync(recursive: true))
      if (entity is File) entity.path.split(RegExp(r'[/\\]')).last,
  ];

  Matcher fails(PhotoTrouble trouble) => throwsA(
    isA<PhotoFailure>().having((PhotoFailure f) => f.trouble, 'Grund', trouble),
  );

  final Uint8List jpeg = Uint8List.fromList(<int>[1, 2, 3]);

  group('Ablage', () {
    test('ablegen, lesen, löschen', () async {
      final String file = await files.keep('anna', jpeg);
      expect(await files.read('anna', file), jpeg);
      await files.delete('anna', file);
      expect(await files.read('anna', file), isNull);
      await files.delete('anna', file);
      expect(filesLeft(), isEmpty);
    });

    test('kein Konto sieht das andere', () async {
      final String file = await files.keep('anna', jpeg);
      expect(await files.read('ben', file), isNull);
      await files.deleteAll('ben');
      expect(await files.read('anna', file), jpeg);
      await files.deleteAll('anna');
      expect(filesLeft(), isEmpty);
    });

    test('Namen führen nicht aus dem Ordner hinaus', () async {
      File('${folder.path}/geheim.jpg').writeAsBytesSync(jpeg);
      expect(await files.read('anna', '../../../geheim.jpg'), isNull);
      await files.delete('anna', '../../../geheim.jpg');
      final String file = await files.keep('../x', jpeg);
      await files.deleteAll('../x');
      expect(await files.read('../x', file), isNull);
      expect(filesLeft(), <String>['geheim.jpg']);
    });

    test('der Ordner ist von der Sicherung ausgenommen, bevor etwas darin '
        'liegt', () async {
      int before = -1;
      files = DevicePhotoFiles(
        support: () async => folder,
        exclude: (String path) async => before = filesLeft().length,
      );
      await files.keep('anna', jpeg);
      expect(before, 0);
    });

    test('ohne Ausnahme von der Sicherung wird nichts abgelegt', () async {
      files = DevicePhotoFiles(
        support: () async => folder,
        exclude: (_) async => throw PlatformException(code: 'nein'),
      );
      await expectLater(files.keep('anna', jpeg), fails(PhotoTrouble.notSaved));
      expect(filesLeft(), isEmpty);
    });

    test(
      'C6: lässt sich nichts schreiben, bleibt nichts halb liegen',
      () async {
        // Wo der Ordner hinsoll, liegt eine Datei.
        File('${folder.path}/story_photos').writeAsStringSync('im Weg');
        await expectLater(
          files.keep('anna', jpeg),
          fails(PhotoTrouble.notSaved),
        );
        expect(filesLeft(), <String>['story_photos']);
      },
    );

    test('C9: der Start löscht alles, worauf kein Entwurf zeigt', () async {
      final String kept = await files.keep('anna', jpeg);
      await files.keep('anna', jpeg);
      final String orphan = await files.keep('ben', jpeg);
      final File camera = File('${folder.path}/kamera')..writeAsBytesSync(jpeg);
      await files.adopt(camera.path);
      expect(filesLeft(), hasLength(4));

      await files.sweep((String account) => account == 'anna' ? kept : null);
      expect(filesLeft(), <String>[kept]);
      expect(await files.read('ben', orphan), isNull);
    });

    test('ohne Ordner gibt es nichts zu räumen', () async {
      await files.sweep((_) => null);
      expect(folder.listSync(), isEmpty);
      expect(excluded, isEmpty);
    });
  });

  group('Quelle', () {
    late _FakePicker picker;
    late ImagePickerPhotoSource source;

    setUp(() {
      picker = _FakePicker();
      source = ImagePickerPhotoSource(files, picker: picker);
    });

    File inCache() {
      final Directory cache = Directory(
        '${folder.path}/cache/0f8fad5b-d9cb-469f-a165-70867728950e',
      )..createSync(recursive: true);
      return File('${cache.path}/IMG_1.jpg')..writeAsBytesSync(jpeg);
    }

    test('das gewählte Bild liegt danach nur noch bei uns', () async {
      final File cached = inCache();
      picker.answer = XFile(cached.path);
      final PickedPhoto photo = await source.choose();
      expect(File(photo.path).readAsBytesSync(), jpeg);
      expect(cached.parent.existsSync(), isFalse);
      expect(cached.parent.parent.existsSync(), isTrue);
      expect(filesLeft(), hasLength(1));

      await source.discard(photo);
      expect(filesLeft(), isEmpty);
    });

    test(
      'gefragt wird ohne Zugriff auf die Mediathek und ohne Verkleinern',
      () async {
        picker.answer = null;
        await expectLater(source.choose(), fails(PhotoTrouble.cancelled));
        await expectLater(source.take(), fails(PhotoTrouble.cancelled));
        expect(picker.calls, <String>[
          'gallery voll:false null null null',
          'camera voll:false null null null',
        ]);
      },
    );

    test('Q7: jeder Grund bekommt seinen Namen', () async {
      for (final (String code, PhotoTrouble trouble)
          in const <(String, PhotoTrouble)>[
            ('camera_access_denied', PhotoTrouble.deniedForever),
            ('camera_access_restricted', PhotoTrouble.denied),
            ('no_available_camera', PhotoTrouble.noCamera),
            ('already_active', PhotoTrouble.cancelled),
            ('invalid_image', PhotoTrouble.unreadable),
          ]) {
        picker.error = PlatformException(code: code);
        await expectLater(source.take(), fails(trouble), reason: code);
      }
    });

    test('ein verlorenes Bild kommt zurück, aber nur eines', () async {
      expect(await source.recoverLost(), isNull);
      final File cached = inCache();
      picker.lost = LostDataResponse(
        file: XFile(cached.path),
        files: <XFile>[XFile(cached.path)],
        type: RetrieveType.image,
      );
      final PickedPhoto? photo = await source.recoverLost();
      expect(File(photo!.path).readAsBytesSync(), jpeg);
      expect(cached.existsSync(), isFalse);
    });

    test(
      'war das Verlorene ein Fehler oder ist es weg, kommt nichts',
      () async {
        picker.lost = LostDataResponse(
          exception: PlatformException(code: 'no_available_camera'),
          type: RetrieveType.image,
        );
        expect(await source.recoverLost(), isNull);
        picker.lost = LostDataResponse(
          file: XFile('${folder.path}/weg.jpg'),
          type: RetrieveType.image,
        );
        expect(await source.recoverLost(), isNull);
      },
    );
  });
}

class _FakePicker implements ImagePicker {
  XFile? answer;
  PlatformException? error;
  LostDataResponse lost = LostDataResponse.empty();
  final List<String> calls = <String>[];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls.add(
      '${source.name} voll:$requestFullMetadata '
      '$maxWidth $maxHeight $imageQuality',
    );
    if (error case final PlatformException error) {
      throw error;
    }
    return answer;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async => lost;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
