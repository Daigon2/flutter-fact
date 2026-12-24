// Tests für tool/import_pictures.dart (P128, F12): W1 bis W10 aus
// docs/rebuild/nv1-fotos-faelle.md. Fakt, Bild und Rätsel sind erfunden, die
// Bilddateien entstehen hier Byte für Byte.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/import_pictures.dart';
import '../../tool/import_pipeline_facts.dart';

const String _credit = '''
FAKT: musterstadt/probebrunnen
FOTO_TITEL: Der Probebrunnen
FOTO_URL: https://bilder.invalid/brunnen
FOTO_URHEBER: Erika Beispiel
FOTO_JAHR: um 1910
FOTO_LIZENZ: CC BY-SA 4.0
FOTO_LIZENZ_URL: https://creativecommons.org/licenses/by-sa/4.0/
FOTO_AUSSCHNITT: ja
FOTO_ALT: Ein Brunnen vor Häusern
FOTO_ALT_EN: A well in front of houses
''';

const String _then =
    '''
BILD: damals
$_credit
STANDPUNKT: 48.1360300, 11.5739600
BLICK: 45
VERKEHR: sicher
STANDPUNKT_TYP: platz
HEUTE: brunnen-heute
''';

final String _today = _then
    .replaceFirst('damals', 'heute')
    .replaceFirst('HEUTE: brunnen-heute\n', '');

const String _spot =
    '''
BILD: raetsel
$_credit
STUFE LEICHT:
TYP: hotspot
FRAGE: Wo sitzt der Löwe?
FRAGE_EN: Where is the lion?
HOTSPOT: 40,40; 60,40; 60,60; 40,60
TOLERANZ: 2 %
OPTIONEN: Dach | Becken ✓ | Tür | Fenster | Laterne
OPTIONEN_EN: Roof | Basin ✓ | Door | Window | Lantern
AUFLOESUNG: Er sitzt am Becken.
AUFLOESUNG_EN: He sits by the basin.
''';

/// Eine JPEG-Datei mit Kopf und ohne Inhalt.
List<int> _jpeg(int width, int height, [int noise = 1]) => <int>[
  0xff, 0xd8, 0xff, 0xc0, 0, 17, 8, //
  height >> 8, height & 0xff, width >> 8, width & 0xff, //
  3, 1, 0x11, 0, 2, 0x11, 0, 3, 0x11, 0, //
  0xff, 0xda, 0, 2, noise, 0xff, 0xd9,
];

String _id(int n) => '7d0f0a52-0000-4000-8000-00000000000$n';

/// Die Verträge, soweit das Werkzeug sich darauf verlässt.
class _Server {
  final Map<String, Object?> _receipts = <String, Object?>{};
  final Map<String, Map<String, Object?>> pictures =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> puzzles =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> attached =
      <String, Map<String, Object?>>{};
  final List<String> writes = <String>[];

  /// Bricht vor diesem Befehl einmal ab.
  String? breakBefore;

  Future<Object?> rpc(String name, Map<String, Object?> args) async {
    if (name == 'save_editor_fact_draft') {
      final Object? ref =
          (args['p_payload']! as Map<String, Object?>)['external_ref'];
      throw (ref! as Map<String, Object?>)['external_id'] ==
              'musterstadt/probebrunnen'
          ? const RpcError('23505', 'external id already linked', '7')
          : const RpcError('22023', 'invalid coordinates or quality');
    }
    return _once(name, args, args['p_operation']);
  }

  Future<Object?> function(String name, Map<String, Object?> args) async {
    expect(name, 'editor-pictures');
    return _once('${args['action']}', args, args['operation']);
  }

  Object? _once(String name, Map<String, Object?> args, Object? operation) {
    if (breakBefore == name) {
      breakBefore = null;
      throw const SocketException('weg');
    }
    if (operation == null) {
      return _answer(name, args);
    }
    final String text = jsonEncode(args);
    if (_receipts['$operation'] case (final String known, final Object? a)) {
      if (known != text) {
        throw const RpcError('22023', 'operation_id payload conflict');
      }
      return name == 'publish'
          ? <String, Object?>{
              ...a! as Map<String, Object?>,
              'state': pictures[(a as Map)['media_id']]!['state'],
            }
          : a;
    }
    final Object? answer = _answer(name, args);
    _receipts['$operation'] = (text, answer);
    writes.add(name);
    return answer;
  }

  Object? _answer(String name, Map<String, Object?> args) {
    switch (name) {
      case 'publish':
        final String id = _id(pictures.length + 1);
        pictures[id] = <String, Object?>{'state': 'ready', ...args};
        return <String, Object?>{'media_id': id, 'state': 'ready'};
      case 'withdraw':
        pictures[args['media_id']]!['state'] = 'blocked';
        return <String, Object?>{'media_id': args['media_id']};
      case 'attach_fact_media':
        final String place = '${args['p_fact_id']}/${args['p_role']}';
        if (attached[place]?['p_media_id'] case final Object known
            when known != args['p_media_id'] &&
                pictures[known]!['state'] == 'ready') {
          throw RpcError(
            '55000',
            'fact already has a picture in this role',
            '$known',
          );
        }
        attached[place] = args;
        return const <String, Object?>{'data': <String, Object?>{}};
      case 'get_fact_media':
        String path(Object? id) => 'published-media/${id}_1600.jpg';
        return <Object?>[
          for (final Map<String, Object?> row in attached.values)
            if (pictures[row['p_media_id']]!['state'] == 'ready')
              <String, Object?>{
                'role': row['p_role'],
                'large': path(row['p_media_id']),
                'today': row['p_counterpart_media_id'] == null
                    ? null
                    : <String, Object?>{
                        'large': path(row['p_counterpart_media_id']),
                      },
              },
        ];
      case 'save_editor_puzzle_draft':
        final String id =
            args['p_id'] as String? ?? 'raetsel-${puzzles.length + 1}';
        final Map<String, Object?> p = puzzles.putIfAbsent(
          id,
          () => <String, Object?>{'version': 0},
        );
        _next(p, args);
        p['payload'] = args['p_payload'];
        p['picture'] = null;
        return <String, Object?>{
          'data': <String, Object?>{'puzzle_id': id},
        };
      case 'set_puzzle_picture':
        final Map<String, Object?> p = puzzles[args['p_id']]!;
        _next(p, args);
        p['picture'] = <String, Object?>{
          'media_id': args['p_media_id'],
          'region': args['p_region'],
        };
        p['flags'] = <String, Object?>{
          'solvable_without_picture': args['p_solvable_without_picture'],
          'credit_reveals_answer': args['p_credit_reveals_answer'],
        };
        return const <String, Object?>{};
      case 'publish_puzzle':
        final Map<String, Object?> p = puzzles[args['p_id']]!;
        _next(p, args);
        p['published'] = true;
        return const <String, Object?>{};
      case 'get_editor_puzzle_draft':
        final Map<String, Object?> p = puzzles[args['p_id']]!;
        if (p['published'] == true) {
          throw const RpcError('42501', 'new puzzle draft not accessible');
        }
        final Map<String, Object?> payload =
            jsonDecode(jsonEncode(p['payload'])) as Map<String, Object?>;
        final Map<String, Object?>? picture =
            p['picture'] as Map<String, Object?>?;
        return <String, Object?>{
          'puzzle': <String, Object?>{'version': p['version']},
          'version': <String, Object?>{
            'id': 'v-${args['p_id']}',
            ...payload,
            if (picture?['region'] != null) 'evaluation_type': 'region',
            ...?p['flags'] as Map<String, Object?>?,
          },
          'texts': payload['texts'],
          'picture': picture,
        };
    }
    throw StateError(name);
  }

  void _next(Map<String, Object?> row, Map<String, Object?> args) {
    if (row['version'] != args['p_expected_version']) {
      throw const RpcError('40001', 'conflict');
    }
    row['version'] = (row['version']! as int) + 1;
  }
}

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('fact_bilder'));
  tearDown(() => folder.deleteSync(recursive: true));

  void put(
    String name,
    String text, {
    (int, int) large = (1600, 1200),
    (int, int) small = (800, 600),
    int noise = 1,
  }) {
    File('${folder.path}/$name.md').writeAsStringSync(text);
    File(
      '${folder.path}/${name}_1600.jpg',
    ).writeAsBytesSync(_jpeg(large.$1, large.$2, noise));
    File(
      '${folder.path}/${name}_800.jpg',
    ).writeAsBytesSync(_jpeg(small.$1, small.$2, noise));
  }

  List<String> problemsOf(String text) {
    put('brunnen', text);
    return readPictures(folder.path).single.problems;
  }

  group('abgelehnt mit Grund:', () {
    final Map<String, (String, String)> cases = <String, (String, String)>{
      'W1 Ausschnitt fehlt': (
        _spot.replaceFirst('FOTO_AUSSCHNITT: ja\n', ''),
        'FOTO_AUSSCHNITT muss ja oder nein sein',
      ),
      'W2 Toleranz fehlt': (
        _spot.replaceFirst('TOLERANZ: 2 %\n', ''),
        'TOLERANZ ist nicht 0 % bis 10 %',
      ),
      'W3 Fläche zu groß': (
        _spot.replaceFirst('60,40; 60,60; 40,60', '90,40; 90,90; 40,90'),
        'die Stelle deckt mit Rand 29,9 % des Bildes, erlaubt sind 1 bis 15',
      ),
      'W3 erst der Rand macht sie zu groß': (
        _spot.replaceFirst('TOLERANZ: 2 %', 'TOLERANZ: 10 %'),
        'die Stelle deckt mit Rand 17,5 % des Bildes, erlaubt sind 1 bis 15',
      ),
      'W4 Alternativtext fehlt': (
        _spot.replaceFirst('FOTO_ALT_EN: A well in front of houses\n', ''),
        'FOTO_ALT_EN fehlt',
      ),
      'W5 Liste unter fünf': (
        _spot.replaceFirst(' | Laterne', '').replaceFirst(' | Lantern', ''),
        'LEICHT: die Liste braucht mindestens fünf Antworten',
      ),
      'W6 ohne Bearbeitung': (
        _spot.replaceFirst('CC BY-SA 4.0', 'CC BY-ND 4.0'),
        'die Lizenz CC BY-ND 4.0 erlaubt das nicht',
      ),
      'W6 nur nicht kommerziell': (
        _spot.replaceFirst('CC BY-SA 4.0', 'CC BY-NC 4.0'),
        'die Lizenz CC BY-NC 4.0 erlaubt das nicht',
      ),
      'W6 gemeinfrei nur in den USA': (
        _spot.replaceFirst('CC BY-SA 4.0', 'PD'),
        'FOTO_GEMEINFREI_DE fehlt, PD allein gilt oft nur für die USA',
      ),
      'CC ohne Urheber': (
        _spot.replaceFirst('FOTO_URHEBER: Erika Beispiel\n', ''),
        'CC BY-SA 4.0 braucht FOTO_URHEBER',
      ),
      'CC ohne Lizenztext': (
        _spot.replaceFirst(RegExp('FOTO_LIZENZ_URL: .*\n'), ''),
        'CC BY-SA 4.0 braucht FOTO_LIZENZ_URL',
      ),
      'W7 Standpunkt auf der Fahrbahn': (
        _then.replaceFirst('VERKEHR: sicher', 'VERKEHR: pruefen'),
        'der Standpunkt ist nicht als sicher geprüft',
      ),
      'W7 Standpunkt auf einer Straße': (
        _then.replaceFirst('platz', 'fahrbahn'),
        'der Standpunkt ist nicht als sicher geprüft',
      ),
      'Standpunkt ohne Blickrichtung': (
        _then.replaceFirst('BLICK: 45\n', ''),
        'STANDPUNKT und BLICK gehören zusammen',
      ),
      'W8 Fotoaufgabe': (
        _spot.replaceFirst('TYP: hotspot', 'TYP: foto'),
        'LEICHT: Typ foto hat keinen Vertrag',
      ),
      'Stelle außerhalb des Bildes': (
        _spot.replaceFirst('60,60;', '60,101;'),
        'HOTSPOT ist kein Vieleck in Prozent',
      ),
      'kein Vieleck': (
        _spot.replaceFirst('; 60,60; 40,60', ''),
        'HOTSPOT ist kein Vieleck in Prozent',
      ),
      'Rätselbild ohne Rätsel': (
        _spot.substring(0, _spot.indexOf('STUFE')),
        'ein Rätselbild braucht genau eine STUFE',
      ),
      'unbekannter Zweck': (
        _spot.replaceFirst('BILD: raetsel', 'BILD: poster'),
        'BILD muss titelbild, damals, heute oder raetsel sein',
      ),
      'zwei Lizenzen': (
        '${_then}FOTO_LIZENZ: CC0\n',
        'FOTO_LIZENZ steht zweimal da',
      ),
    };
    for (final MapEntry<String, (String, String)>(key: name, value: (text, why))
        in cases.entries) {
      test(name, () => expect(problemsOf(text), contains(why)));
    }

    test('fehlende, falsche und ungleiche Dateien', () {
      put('brunnen', _spot);
      final File large = File('${folder.path}/brunnen_1600.jpg');
      String? first() => readPictures(folder.path).single.problems.firstOrNull;
      expect(first(), isNull);
      large.writeAsStringSync('<svg/>');
      expect(first(), 'brunnen_1600.jpg ist kein JPEG');
      large.writeAsBytesSync(_jpeg(4000, 3000));
      expect(
        first(),
        'brunnen_1600.jpg ist 4000 x 3000 groß, erlaubt sind '
        'höchstens 1600',
      );
      large.writeAsBytesSync(
        _jpeg(1600, 1200) + List<int>.filled(1024 * 1024, 0),
      );
      expect(first(), 'brunnen_1600.jpg ist größer als 1024 KB');
      large.writeAsBytesSync(_jpeg(1200, 1600));
      expect(first(), 'die beiden Fassungen haben verschiedene Formate');
      large.deleteSync();
      expect(first(), 'brunnen_1600.jpg fehlt');
    });

    test('der Grund steht hinter dem Dateinamen', () async {
      put('brunnen', _spot.replaceFirst('TOLERANZ: 2 %\n', ''));
      final StringBuffer out = StringBuffer();
      expect(
        await runPictures(<String>[folder.path], const <String, String>{}, out),
        1,
      );
      expect('$out', contains('brunnen.md: ABGELEHNT: TOLERANZ'));
      expect('$out', contains('Trockenlauf'));
    });
  });

  test('das Bild trägt Nachweis, Texte, Jahr und Standpunkt', () {
    put('brunnen', _then);
    final PictureFile file = readPictures(folder.path).single;
    expect(file.problems, isEmpty);
    expect(file.picture, <String, Object?>{
      'title': 'Der Probebrunnen',
      'author': 'Erika Beispiel',
      'license': 'CC BY-SA 4.0',
      'license_url': 'https://creativecommons.org/licenses/by-sa/4.0/',
      'source_url': 'https://bilder.invalid/brunnen',
      'year': 1910,
      'view_lat': 48.13603,
      'view_lng': 11.57396,
      'view_bearing': 45,
      'texts': <Object?>[
        <String, Object?>{
          'language_code': 'de',
          'alt_text': 'Ein Brunnen vor Häusern',
          'caption': null,
          'year_label': 'um 1910',
          'changes_note': 'zugeschnitten',
        },
        <String, Object?>{
          'language_code': 'en',
          'alt_text': 'A well in front of houses',
          'caption': null,
          'year_label': 'around 1910',
          'changes_note': 'cropped',
        },
      ],
    });
  });

  test('gemeinfrei mit Grund für Deutschland geht durch', () {
    put(
      'brunnen',
      _spot
          .replaceFirst('CC BY-SA 4.0', 'PD')
          .replaceFirst(
            'FOTO_AUSSCHNITT: ja',
            'FOTO_AUSSCHNITT: nein\nFOTO_GEMEINFREI_DE: Fotograf † 1937',
          ),
    );
    final PictureFile file = readPictures(folder.path).single;
    expect(file.problems, isEmpty);
    // So kennt es die App, „PD“ stünde dort unübersetzt.
    expect(file.picture['license'], 'Public domain');
  });

  group('schreiben:', () {
    late _Server server;
    late PictureImporter importer;
    setUp(() {
      server = _Server();
      importer = PictureImporter(
        rpc: server.rpc,
        edgeFunction: server.function,
        cityId: (_) async => 'stadt-1',
      );
      put('brunnen', _spot);
      put('damals', _then);
      put('brunnen-heute', _today, noise: 2);
    });

    Future<void> save() async {
      final List<PictureFile> files = readPictures(folder.path);
      for (final PictureFile file in files) {
        await importer.save(file);
      }
    }

    Future<void> approve(String name) async {
      final List<PictureFile> files = readPictures(folder.path);
      await importer.approve(
        files.singleWhere((PictureFile f) => f.name == name),
        files,
        'Test',
      );
    }

    test('W9: zweimal eingespielt ergibt ein Bild', () async {
      await save();
      final List<String> once = List<String>.of(server.writes);
      await save();
      expect(server.writes, once);
      expect(server.pictures, hasLength(3));
      expect(server.puzzles, hasLength(1));
      final Map<String, Object?> puzzle = server.puzzles.values.single;
      expect(puzzle['picture'], <String, Object?>{
        'media_id': _id(2),
        'region': <String, Object?>{
          'polygons': <Object?>[
            <Object?>[
              <int>[400, 400],
              <int>[600, 400],
              <int>[600, 600],
              <int>[400, 600],
            ],
          ],
          'margin': 20,
        },
      });
      expect(puzzle['flags'], <String, Object?>{
        'solvable_without_picture': false,
        'credit_reveals_answer': true,
      });
      expect(puzzle['published'], isNull);
      expect(server.attached, isEmpty);
    });

    for (final String step in <String>[
      'publish',
      'save_editor_puzzle_draft',
      'set_puzzle_picture',
    ]) {
      test('W10: abgebrochen vor $step und wiederholt', () async {
        await save();
        final String whole = jsonEncode(<Object?>[
          server.pictures,
          server.puzzles,
        ]);
        server = _Server()..breakBefore = step;
        importer = PictureImporter(
          rpc: server.rpc,
          edgeFunction: server.function,
          cityId: (_) async => 'stadt-1',
        );
        await expectLater(save(), throwsA(isA<SocketException>()));
        await save();
        expect(jsonEncode(<Object?>[server.pictures, server.puzzles]), whole);
      });
    }

    test('nur die Stelle geändert: der Entwurf zieht nach', () async {
      await save();
      put('brunnen', _spot.replaceFirst('TOLERANZ: 2 %', 'TOLERANZ: 3 %'));
      await save();
      final Map<String, Object?> picture =
          server.puzzles.values.single['picture']! as Map<String, Object?>;
      expect((picture['region']! as Map<String, Object?>)['margin'], 30);
      expect(server.pictures, hasLength(3));
    });

    test('freigeben hängt Damals mit Heute an und veröffentlicht das '
        'Rätsel, auch zweimal', () async {
      await save();
      for (int i = 0; i < 2; i++) {
        await approve('damals');
        await approve('brunnen');
      }
      final Map<String, Object?> pair = server.attached['7/historical']!;
      final String today = pair['p_counterpart_media_id']! as String;
      String large(Object? id) => server.pictures[id]!['large']! as String;
      expect(large(pair['p_media_id']), base64Encode(_jpeg(1600, 1200)));
      expect(large(today), base64Encode(_jpeg(1600, 1200, 2)));
      expect(server.puzzles.values.single['published'], isTrue);
      expect(
        server.writes.where((String w) => w == 'publish_puzzle'),
        hasLength(1),
      );
    });

    test('Damals ohne die Heute-Datei bleibt liegen', () async {
      await save();
      File('${folder.path}/brunnen-heute.md').deleteSync();
      await expectLater(
        approve('damals'),
        throwsA(
          isA<ImportRefused>().having(
            (ImportRefused e) => e.message,
            'message',
            'brunnen-heute.md fehlt oder ist kein Heute-Bild',
          ),
        ),
      );
    });

    test('ein geänderter Entwurf wird nicht einfach veröffentlicht', () async {
      await save();
      put('brunnen', _spot.replaceFirst('der Löwe', 'der Adler'));
      await expectLater(approve('brunnen'), throwsA(isA<ImportRefused>()));
      expect(server.puzzles.values.single['published'], isNull);
    });

    test('ein gesperrtes Bild kommt nicht von selbst zurück', () async {
      await save();
      await importer.withdraw(_id(2), 'Rechte');
      await expectLater(save(), throwsA(isA<ImportRefused>()));
      expect(server.pictures[_id(2)]!['state'], 'blocked');
      put('brunnen', _spot.replaceFirst('BILD:', 'FASSUNG: 2\nBILD:'));
      await save();
      expect(server.pictures, hasLength(4));
    });

    /// Wie die echten, damit sie sich in einer Adresse erkennen lassen.
    String media(int n) => server.pictures.keys.elementAt(n - 1);

    test('zurückziehen über die Kennung, die Adresse oder den Fakt', () async {
      put(
        'titel',
        _then
            .replaceFirst('damals', 'titelbild')
            .replaceFirst('HEUTE: brunnen-heute\n', ''),
        noise: 3,
      );
      await save();
      await approve('titel');
      expect(
        await importer.withdraw('musterstadt/probebrunnen', 'Beschwerde'),
        media(4),
      );
      expect(server.pictures[media(4)]!['state'], 'blocked');
      expect(
        await importer.withdraw(
          'https://x.supabase.co/storage/v1/object/public/published-media/'
              '${media(1)}_800.jpg',
          'Beschwerde',
        ),
        media(1),
      );
      expect(await importer.withdraw(media(2), 'Beschwerde'), media(2));
      await expectLater(
        importer.withdraw('musterstadt/probebrunnen', 'Beschwerde'),
        throwsA(
          isA<ImportRefused>().having(
            (ImportRefused e) => e.message,
            'message',
            'an musterstadt/probebrunnen hängt weder ein Titelbild noch ein '
                'Damals-Bild. Ein Rätselbild geht nur über seine Kennung',
          ),
        ),
      );
      await expectLater(
        importer.withdraw('irgendwas', 'Beschwerde'),
        throwsA(isA<ImportRefused>()),
      );
    });

    test('hängen mehrere Bilder am Fakt, nennt es sie und fragt', () async {
      await save();
      await approve('damals');
      await expectLater(
        importer.withdraw('musterstadt/probebrunnen', 'Beschwerde'),
        throwsA(
          isA<ImportRefused>().having(
            (ImportRefused e) => e.message,
            'message',
            allOf(
              contains('damals ${media(3)}'),
              contains('heute ${media(1)}'),
            ),
          ),
        ),
      );
      expect(
        server.pictures.values.map((p) => p['state']),
        everyElement('ready'),
      );
    });

    test('tauschen: erst zurückziehen, dann freigeben', () async {
      final String hero = _then
          .replaceFirst('damals', 'titelbild')
          .replaceFirst('HEUTE: brunnen-heute\n', '');
      put('titel', hero, noise: 3);
      await save();
      await approve('titel');
      put('titel', hero, noise: 4);
      await save();
      await expectLater(
        approve('titel'),
        throwsA(
          isA<ImportRefused>().having(
            (ImportRefused e) => e.message,
            'message',
            contains('erst zurückziehen: ${media(4)}'),
          ),
        ),
      );
      await importer.withdraw(media(4), 'falsches Bild');
      await approve('titel');
      expect(server.attached['7/hero']!['p_media_id'], media(5));
    });

    test('ein unbekannter Fakt hält alles auf', () async {
      put('brunnen', _spot.replaceFirst('/probebrunnen', '/gibtsnicht'));
      final PictureFile file = readPictures(
        folder.path,
      ).singleWhere((PictureFile f) => f.name == 'brunnen');
      await expectLater(importer.save(file), throwsA(isA<ImportRefused>()));
      expect(server.writes, isEmpty);
    });
  });

  test('Freigeben braucht Namen und Grund, Zurückziehen einen Grund', () async {
    put('brunnen', _spot);
    for (final List<String> more in <List<String>>[
      <String>['--freigeben'],
      <String>['--freigeben', '--nur', 'brunnen'],
      <String>['--freigeben', '--nur', 'brunnen', '--grund', ' '],
      <String>['--zurueckziehen', 'bild-1'],
      <String>['--gibtsnicht'],
    ]) {
      final StringBuffer out = StringBuffer();
      expect(
        await runPictures(
          <String>[folder.path, ...more],
          const <String, String>{},
          out,
        ),
        1,
        reason: '$more',
      );
      expect('$out', contains('Abbruch'));
    }
  });

  test(
    'schreiben ohne Sitzung oder mit dem Generalschlüssel endet vorher',
    () async {
      put('brunnen', _spot);
      for (final Map<String, String> environment in <Map<String, String>>[
        <String, String>{},
        <String, String>{
          'FACT_SUPABASE_URL': 'http://127.0.0.1:1',
          'FACT_SUPABASE_PUBLISHABLE_KEY': 'sb_secret_nie',
          'FACT_EDITOR_TOKEN': 'x.y.z',
        },
      ]) {
        final StringBuffer out = StringBuffer();
        expect(
          await runPictures(
            <String>[folder.path, '--schreiben'],
            environment,
            out,
          ),
          1,
        );
        expect('$out', contains('Abbruch'));
        expect('$out', isNot(contains('sb_secret_nie')));
      }
    },
  );
}
