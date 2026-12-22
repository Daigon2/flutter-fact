import 'dart:io';

import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Stadtbilder und ihre Nachweise (P95). Fehlt zu einer Karte die Datei
/// oder ein Teil des Nachweises, ist dieser Test rot.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Set<String> used = <String>{
    for (final CityIntro intro in cityIntrosBySlug.values)
      for (final CityIntroCard card in intro.cards) ?card.pictureId,
  };

  test('jede Karte mit Bild hat einen Eintrag, und keiner ist verwaist', () {
    expect(used, hasLength(16));
    expect(cityPicturesById.keys.toSet(), used);
    for (final MapEntry<String, CityPicture> entry
        in cityPicturesById.entries) {
      expect(entry.value.id, entry.key);
    }
  });

  test('jedes Bild liegt als Asset bei, und keine Datei ist übrig', () async {
    final Set<String> files = <String>{
      for (final FileSystemEntity file in Directory('assets/city').listSync())
        file.uri.pathSegments.last,
    };
    expect(files, <String>{for (final String id in used) '$id.jpg'});
    for (final CityPicture picture in cityPicturesById.values) {
      // Über `rootBundle`: scheitert auch, wenn `pubspec.yaml` es nicht nennt.
      final ByteData data = await rootBundle.load(picture.assetPath);
      expect(data.getUint16(0), 0xFFD8, reason: '${picture.id} ist kein JPEG');
      expect(
        data.lengthInBytes,
        lessThan(320 * 1024),
        reason: '${picture.id} ist zu groß für die App',
      );
    }
  });

  group('der Nachweis ist vollständig', () {
    for (final CityPicture picture in cityPicturesById.values) {
      test(picture.id, () {
        expect(picture.title.trim(), isNotEmpty);
        expect(picture.title.toLowerCase(), isNot(endsWith('.jpg')));
        expect(picture.author.trim(), isNotEmpty);
        expect(picture.license.shortName.trim(), isNotEmpty);
        expect(picture.licenseUri.scheme, 'https');
        expect(picture.sourceUri.scheme, 'https');
        expect(picture.sourceUri.host, 'commons.wikimedia.org');
        expect(picture.sourceUri.path, startsWith('/wiki/File:'));
      });
    }

    test('jede CC-Lizenz verlinkt ihren eigenen Text', () {
      var checked = 0;
      for (final CityPictureLicense license in CityPictureLicense.values) {
        final RegExpMatch? cc = RegExp(
          r'^CC (BY|BY-SA) (\d\.\d)$',
        ).firstMatch(license.shortName);
        if (cc == null) continue;
        checked++;
        expect(
          license.url,
          'https://creativecommons.org/licenses/'
          '${cc.group(1)!.toLowerCase()}/${cc.group(2)}/',
        );
      }
      expect(checked, CityPictureLicense.values.length - 2);
    });

    test('Wünsche und Bearbeiter stehen so, wie die Urheber es wollen', () {
      expect(cityPicturesById['muenchen_3']!.author, 'Kajebi II.');
      expect(cityPicturesById['muenchen_3']!.numberPlatesObscured, isTrue);
      expect(cityPicturesById['goettingen_1']!.author, 'Daniel Schwen');
      expect(cityPicturesById['goettingen_1']!.editor, 'Antilived');
      expect(
        cityPicturesById['wien_1']!.requestedCredit,
        'Dietmar Rabich / Wikimedia Commons / „Wien, Stephansdom, Blick vom '
        'Südturm -- 2018 -- 3271-3“ / CC BY-SA 4.0',
      );
      expect(
        cityPicturesById['muenchen_1']!.originalUri?.host,
        'www.flickr.com',
      );
    });

    test('die drei ersetzten Bilder sind gemeinfrei', () {
      for (final String id in <String>['muenchen_5', 'rom_1', 'weimar_1']) {
        expect(
          cityPicturesById[id]!.license,
          isIn(<CityPictureLicense>[
            CityPictureLicense.publicDomain,
            CityPictureLicense.cc0,
          ]),
        );
      }
    });
  });

  test('eingefärbt wird kein Bild unter CC BY-SA', () {
    for (final CityPictureLicense license in CityPictureLicense.values) {
      expect(
        license.allowsTint,
        !license.shortName.contains('SA'),
        reason: license.shortName,
      );
    }
    expect(cityPicturesById['rom_1']!.license.allowsTint, isTrue);
    expect(cityPicturesById['wien_1']!.license.allowsTint, isFalse);
  });

  test('isTintedInIntro: nur Städte mit Karten ohne eigenes Bild', () {
    expect(isTintedInIntro(cityPicturesById['rom_1']!), isTrue);
    // CC BY-SA: nie eingefärbt.
    expect(isTintedInIntro(cityPicturesById['wien_1']!), isFalse);
    // Jede Karte Münchens hat ihr eigenes Bild.
    expect(isTintedInIntro(cityPicturesById['muenchen_1']!), isFalse);
  });

  test('kein Stadtbild kommt mehr aus dem Netz', () {
    final List<String> hits = <String>[
      for (final FileSystemEntity file in <FileSystemEntity>[
        ...Directory('lib/features/city').listSync(recursive: true),
        ...Directory('lib/app/city').listSync(recursive: true),
      ])
        if (file is File && file.path.endsWith('.dart'))
          for (final String forbidden in <String>[
            'NetworkImage(',
            'Image.network(',
            'FadeInImage',
            'HttpClient',
            'upload.wikimedia.org',
            'thumb.wikimedia.org',
          ])
            if (file.readAsStringSync().contains(forbidden))
              '${file.path}: $forbidden',
    ];
    expect(hits, isEmpty);
  });
}
