// Spielt Bilder der Redaktion und Bildrätsel ein (P128, F12): als angemeldete
// Redaktion über die Edge Function editor-pictures, nie mit service_role.
//
// Aufruf:
//   dart run tool/import_pictures.dart <Ordner> [--nur <name,name>]
//       [--schreiben] [--projekt <ref>] [--freigeben --grund <Text>]
//   dart run tool/import_pictures.dart --zurueckziehen <Bild> --grund <Text>
//       [--projekt <ref>]
//
// <Bild> ist die Kennung des Bildes, seine Adresse oder der Fakt als
// <stadt>/<slug>. Anleitung: docs/operations/bilder-importieren.md
//
// Ohne --schreiben ist es ein Trockenlauf, der nur Dateien liest. Ziel und
// Sitzung kommen aus der Umgebung, wie bei tool/import_pipeline_facts.dart.
//
// Zu jedem Bild gehören drei Dateien: <name>.md, <name>_1600.jpg und
// <name>_800.jpg. Verkleinern und zuschneiden macht ein Bildprogramm vorher,
// Dart bringt dafür nichts mit.
//
// Die .md hat die Felder der Pipeline (PUZZLE_SCHEMA.md): FOTO_*, VERKEHR,
// STANDPUNKT_TYP und höchstens eine STUFE. Was die Pipeline noch nicht liefert
// (J152), heißt hier:
//   BILD: titelbild | damals | heute | raetsel
//   FAKT: <stadt>/<slug>
//   FOTO_TITEL, FOTO_ALT, FOTO_TEXT         (+ _EN, FOTO_ALT ist Pflicht)
//   STANDPUNKT: <Breite>, <Länge>   BLICK: <Grad gegen Nord>
//   HEUTE: <name>                           bei damals: das Bild von heute
//   OPTIONEN: A | B ✓ | …                   bei hotspot: die Liste, ab fünf
//   OHNE_BILD_LOESBAR, NACHWEIS_VERRAET: ja | nein
//   FASSUNG: 2                              nach einem Zurückziehen
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'import_pipeline_facts.dart';

/// `stadt/slug`.
final RegExp _factName = RegExp(r'^[a-z0-9-]+/[a-z0-9-]+$');

typedef _Size = ({int width, int height});

/// Ein Bild mit allem, was zu ihm gehört, und allem, was daran nicht stimmt.
class PictureFile {
  PictureFile._(this.name, this.problems);

  /// Der Dateiname ohne Endung.
  final String name;

  /// Was dieses Bild aufhält.
  final List<String> problems;

  /// titelbild, damals, heute oder raetsel.
  String purpose = '';

  /// Kennung des Fakts, `stadt/slug`.
  String fact = '';

  /// Der Name des Heute-Bilds zu einem Damals-Bild.
  String? today;

  /// Hochgezählt, wenn ein zurückgezogenes Bild neu kommen soll.
  String version = '1';

  /// Der Datensatz für `register_picture`, ohne Prüfsumme.
  Map<String, Object?> picture = const <String, Object?>{};

  /// Der Entwurf für `save_editor_puzzle_draft`.
  Map<String, Object?>? puzzle;

  /// Vielecke und Rand für `set_puzzle_picture`, `null` ohne Stelle.
  Map<String, Object?>? region;

  /// Ob sich das Rätsel auch ohne das Bild lösen lässt.
  bool solvableWithoutPicture = false;

  /// Ob der Nachweis die Lösung verrät. Ohne Angabe ja.
  bool creditRevealsAnswer = true;

  /// Beide Fassungen.
  List<int> large = const <int>[];
  List<int> small = const <int>[];
}

// Lesen --------------------------------------------------------------------------

/// Alle Bilder in [path], nach Namen.
List<PictureFile> readPictures(String path) {
  final Directory folder = Directory(path);
  if (!folder.existsSync()) {
    throw ImportRefused('$path gibt es nicht');
  }
  final List<File> files =
      folder
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.md'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    throw ImportRefused('in $path liegt keine Bildbeschreibung');
  }
  return <PictureFile>[for (final File file in files) _read(file)];
}

PictureFile _read(File file) {
  final String base = file.path.substring(0, file.path.length - 3);
  final PictureFile result = PictureFile._(
    base.split(RegExp(r'[/\\]')).last,
    <String>[],
  );
  final List<String> problems = result.problems;
  final String text = file.readAsStringSync().replaceAll('\r\n', '\n');
  final List<RegExpMatch> levels = RegExp(
    r'^STUFE ([A-Z_]+):.*$',
    multiLine: true,
  ).allMatches(text).toList();
  final PipelineFields head = PipelineFields(
    levels.isEmpty ? text : text.substring(0, levels.first.start),
  );
  problems.addAll(<String>[
    for (final String key in head.conflicts) '$key steht zweimal da',
  ]);

  final _Size? size = _readFiles(base, result);
  result
    ..purpose = head['BILD'] ?? ''
    ..fact = head['FAKT'] ?? ''
    ..today = head['HEUTE']
    ..version = head['FASSUNG'] ?? '1'
    ..solvableWithoutPicture =
        _flag(head, 'OHNE_BILD_LOESBAR', problems) ?? false
    ..creditRevealsAnswer = _flag(head, 'NACHWEIS_VERRAET', problems) ?? true
    ..picture = _pictureOf(head, problems);
  if (!const <String>{
    'titelbild',
    'damals',
    'heute',
    'raetsel',
  }.contains(result.purpose)) {
    problems.add('BILD muss titelbild, damals, heute oder raetsel sein');
  }
  if (!_factName.hasMatch(result.fact)) {
    problems.add('FAKT ist keine Kennung wie stadt/slug');
  }
  if (result.today != null && result.purpose != 'damals') {
    problems.add('HEUTE gehört nur zu einem Damals-Bild');
  }
  if ((result.purpose == 'raetsel') != (levels.length == 1)) {
    problems.add(
      result.purpose == 'raetsel'
          ? 'ein Rätselbild braucht genau eine STUFE'
          : 'eine STUFE gehört nur zu einem Rätselbild',
    );
  } else if (levels.length == 1) {
    _readPuzzle(
      result,
      levels.single[1]!,
      PipelineFields(text.substring(levels.single.end)),
      size,
    );
  }
  return result;
}

/// Liest beide Fassungen und liefert die Größe der großen.
_Size? _readFiles(String base, PictureFile result) {
  final List<_Size?> sizes = <_Size?>[];
  // Dieselben Grenzen wie in der Edge Function editor-pictures.
  for (final (int longest, int kilobytes) in const <(int, int)>[
    (1600, 1024),
    (800, 300),
  ]) {
    final File file = File('${base}_$longest.jpg');
    final String name = '${result.name}_$longest.jpg';
    if (!file.existsSync()) {
      result.problems.add('$name fehlt');
      continue;
    }
    final List<int> bytes = file.readAsBytesSync();
    final _Size? size = _jpegSize(bytes);
    if (size == null) {
      result.problems.add('$name ist kein JPEG');
    } else if (max(size.width, size.height) > longest) {
      result.problems.add(
        '$name ist ${size.width} x ${size.height} groß, erlaubt sind '
        'höchstens $longest',
      );
    } else if (bytes.length > kilobytes * 1024) {
      result.problems.add('$name ist größer als $kilobytes KB');
    } else {
      sizes.add(size);
      longest == 800 ? result.small = bytes : result.large = bytes;
    }
  }
  if (sizes case [final _Size large, final _Size small]) {
    if ((large.width * small.height - small.width * large.height).abs() >
        max(large.width, large.height)) {
      result.problems.add('die beiden Fassungen haben verschiedene Formate');
    }
    return large;
  }
  return null;
}

/// Breite und Höhe aus dem Rahmen. Ob der Rest stimmt, prüft der Server.
_Size? _jpegSize(List<int> bytes) {
  if (bytes.length < 4 || bytes[0] != 0xff || bytes[1] != 0xd8) {
    return null;
  }
  int at = 2;
  while (at + 9 <= bytes.length && bytes[at] == 0xff) {
    final int marker = bytes[at + 1];
    if (marker >= 0xc0 && marker <= 0xc2) {
      return (
        width: bytes[at + 7] << 8 | bytes[at + 8],
        height: bytes[at + 5] << 8 | bytes[at + 6],
      );
    }
    at += 2 + (bytes[at + 2] << 8 | bytes[at + 3]);
  }
  return null;
}

bool? _flag(PipelineFields f, String key, List<String> problems) {
  switch (f[key]) {
    case null:
      return null;
    case 'ja':
      return true;
    case 'nein':
      return false;
  }
  problems.add('$key muss ja oder nein sein');
  return null;
}

Map<String, Object?> _pictureOf(PipelineFields f, List<String> problems) {
  void refuseIf(bool wrong, String why) {
    if (wrong) {
      problems.add(why);
    }
  }

  final bool? cropped = _flag(f, 'FOTO_AUSSCHNITT', problems);
  refuseIf(
    f['FOTO_AUSSCHNITT'] == null,
    'FOTO_AUSSCHNITT muss ja oder nein sein',
  );
  for (final String key in const <String>['FOTO_ALT', 'FOTO_ALT_EN']) {
    refuseIf(f[key] == null, '$key fehlt');
  }
  for (final String key in const <String>['FOTO_URL', 'FOTO_LIZENZ_URL']) {
    refuseIf(
      !(f[key] ?? 'https://').startsWith('https://'),
      '$key ist keine https-Adresse',
    );
  }

  final String? license = f['FOTO_LIZENZ'];
  if (license == null) {
    problems.add('FOTO_LIZENZ fehlt');
  } else if (license == 'PD') {
    refuseIf(
      f['FOTO_GEMEINFREI_DE'] == null,
      'FOTO_GEMEINFREI_DE fehlt, PD allein gilt oft nur für die USA',
    );
  } else if (RegExp(r'^CC BY(-SA)? [1-4]\.\d( [a-z]{2})?$').hasMatch(license)) {
    refuseIf(f['FOTO_URHEBER'] == null, '$license braucht FOTO_URHEBER');
    refuseIf(f['FOTO_LIZENZ_URL'] == null, '$license braucht FOTO_LIZENZ_URL');
  } else {
    refuseIf(license != 'CC0', 'die Lizenz $license erlaubt das nicht');
  }
  refuseIf(
    f['FOTO_URL'] == null,
    'FOTO_URL fehlt, der Nachweis braucht eine Fundstelle',
  );

  final RegExpMatch? year = RegExp(
    r'^(um )?(1\d{3}|20\d{2})$',
  ).firstMatch(f['FOTO_JAHR'] ?? '');
  refuseIf(
    year == null && f['FOTO_JAHR'] != null,
    'FOTO_JAHR ist weder 1910 noch um 1910',
  );

  final RegExpMatch? at = RegExp(
    r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$',
  ).firstMatch(f['STANDPUNKT'] ?? '');
  final int? bearing = int.tryParse(f['BLICK'] ?? '');
  refuseIf(
    f['STANDPUNKT'] != null && at == null,
    'STANDPUNKT ist kein Paar aus Breite und Länge',
  );
  refuseIf(
    (f['STANDPUNKT'] == null) != (f['BLICK'] == null),
    'STANDPUNKT und BLICK gehören zusammen',
  );
  refuseIf(
    f['BLICK'] != null && (bearing == null || bearing < 0 || bearing > 359),
    'BLICK ist keine Richtung von 0 bis 359',
  );
  // Alte Aufnahmeorte liegen heute oft auf der Straße.
  refuseIf(
    at != null &&
        (f['VERKEHR'] != 'sicher' ||
            !const <String>{
              'gehweg',
              'fussgaengerzone',
              'platz',
              'park',
            }.contains(f['STANDPUNKT_TYP'])),
    'der Standpunkt ist nicht als sicher geprüft',
  );

  Map<String, Object?> textIn(
    String language,
    String suffix,
    String around,
    String change,
  ) => <String, Object?>{
    'language_code': language,
    'alt_text': f['FOTO_ALT$suffix'],
    'caption': f['FOTO_TEXT$suffix'],
    'year_label': year == null
        ? null
        : '${year[1] == null ? '' : '$around '}${year[2]}',
    'changes_note': cropped ?? false ? change : null,
  };
  refuseIf(
    (f['FOTO_TEXT'] == null) != (f['FOTO_TEXT_EN'] == null),
    'FOTO_TEXT gibt es nur in einer Sprache',
  );

  return <String, Object?>{
    'title': f['FOTO_TITEL'],
    'author': f['FOTO_URHEBER'],
    // Unter diesem Namen übersetzt die App es.
    'license': license == 'PD' ? 'Public domain' : license,
    'license_url': f['FOTO_LIZENZ_URL'],
    'source_url': f['FOTO_URL'],
    'year': year == null ? null : int.parse(year[2]!),
    'view_lat': at == null ? null : double.parse(at[1]!),
    'view_lng': at == null ? null : double.parse(at[2]!),
    'view_bearing': bearing,
    'texts': <Object?>[
      textIn('de', '', 'um', 'zugeschnitten'),
      textIn('en', '_EN', 'around', 'cropped'),
    ],
  };
}

void _readPuzzle(
  PictureFile result,
  String level,
  PipelineFields fields,
  _Size? size,
) {
  try {
    result.puzzle = pipelinePuzzle(
      level,
      fields,
      result.fact,
      withPicture: true,
    );
  } on ImportRefused catch (e) {
    result.problems.add('$level: ${e.message}');
    return;
  }
  if (fields['TYP'] != 'hotspot') {
    return;
  }
  final Object? german = (result.puzzle!['texts']! as List<Object?>).first;
  if (((german! as Map<String, Object?>)['choices']! as List<Object?>).length <
      5) {
    result.problems.add('$level: die Liste braucht mindestens fünf Antworten');
  }
  final int? margin = _perMille(
    RegExp(r'^(.*?)\s*%$').firstMatch(fields['TOLERANZ'] ?? '')?[1],
  );
  if (margin == null || margin > 100) {
    result.problems.add('TOLERANZ ist nicht 0 % bis 10 %');
  }
  final List<List<List<int>>>? polygons = _polygons(fields['HOTSPOT']);
  if (polygons == null) {
    result.problems.add('HOTSPOT ist kein Vieleck in Prozent');
  }
  if (margin == null || polygons == null || size == null) {
    return;
  }
  final double share = _share(polygons, margin, size) * 100;
  if (share < 1 || share > 15) {
    result.problems.add(
      'die Stelle deckt mit Rand ${share.toStringAsFixed(1).replaceFirst('.', ',')} % des Bildes, '
      'erlaubt sind 1 bis 15',
    );
  }
  result.region = <String, Object?>{'polygons': polygons, 'margin': margin};
}

/// `12.5` Prozent sind 125 Promille.
int? _perMille(String? percent) {
  final double? value = double.tryParse((percent ?? '').replaceFirst(',', '.'));
  return value == null || value < 0 || value > 100
      ? null
      : (value * 10).round();
}

/// `x1,y1; x2,y2; …`, mehrere Vielecke mit `|` getrennt.
List<List<List<int>>>? _polygons(String? text) {
  final List<List<List<int>>> all = <List<List<int>>>[];
  for (final String polygon in (text ?? '').split('|')) {
    final List<List<int>> corners = <List<int>>[];
    for (final String corner in polygon.split(';')) {
      final List<int?> at = corner
          .split(',')
          .map((String part) => _perMille(part.trim()))
          .toList();
      if (at case [final int x, final int y]) {
        corners.add(<int>[x, y]);
      } else {
        return null;
      }
    }
    if (corners.length < 3) {
      return null;
    }
    all.add(corners);
  }
  return all;
}

/// Welcher Teil des Bildes als Treffer zählt, auf einem Raster gemessen. Der
/// Rand gilt wie auf dem Server in Promille der längeren Seite; das letzte Wort
/// hat der Server.
double _share(List<List<List<int>>> polygons, int margin, _Size size) {
  final int longest = max(size.width, size.height);
  final double width = 1000 * size.width / longest;
  final double height = 1000 * size.height / longest;
  final List<List<Point<double>>> shapes = <List<Point<double>>>[
    for (final List<List<int>> polygon in polygons)
      <Point<double>>[
        for (final List<int> c in polygon)
          Point<double>(c[0] * width / 1000, c[1] * height / 1000),
      ],
  ];
  int inside = 0;
  int all = 0;
  for (double y = 1; y < height; y += 2) {
    for (double x = 1; x < width; x += 2) {
      all++;
      final Point<double> p = Point<double>(x, y);
      if (shapes.any((List<Point<double>> s) => _hits(s, p, margin))) {
        inside++;
      }
    }
  }
  return inside / all;
}

bool _hits(List<Point<double>> shape, Point<double> p, int margin) {
  bool inside = false;
  for (int i = 0; i < shape.length; i++) {
    final Point<double> a = shape[i];
    final Point<double> b = shape[(i + 1) % shape.length];
    final Point<double> side = b - a;
    final double length = side.x * side.x + side.y * side.y;
    final Point<double> to = p - a;
    final double along = length == 0
        ? 0
        : ((to.x * side.x + to.y * side.y) / length).clamp(0, 1);
    if (p.distanceTo(a + side * along) <= margin) {
      return true;
    }
    if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + side.x * to.y / side.y) {
      inside = !inside;
    }
  }
  return inside;
}

// Schreiben ----------------------------------------------------------------------

/// Legt Bilder und Rätselentwürfe an und gibt sie frei.
///
/// Wiederholbar ohne eigenes Gedächtnis: Die Vorgangsnummer eines Bildes
/// entsteht aus seinem Inhalt. Derselbe Inhalt trifft dieselbe Quittung und
/// damit dasselbe Bild. Quittungen gehören einem Konto, deshalb muss immer
/// dasselbe Konto einspielen.
class PictureImporter {
  PictureImporter({
    required this._rpc,
    required this._edgeFunction,
    required this._cityId,
  });

  static const String _function = 'editor-pictures';

  final Rpc _rpc;
  final Rpc _edgeFunction;
  final Future<String> Function(String slug) _cityId;

  /// Spielt das Bild ein, zu einem Rätselbild auch den Entwurf. Danach ist
  /// noch nichts davon in der App.
  Future<List<String>> save(PictureFile file) async {
    _requireSound(file);
    final int fact = await _factOf(file.fact);
    final String media = await _upload(file);
    final List<String> log = <String>['Bild $media liegt im Speicher'];
    if (file.puzzle case final Map<String, Object?> payload) {
      final String id = await _puzzleId(file, fact);
      Map<String, Object?>? draft = await _draft(id);
      if (draft == null) {
        return log..add('das Rätsel ist schon veröffentlicht');
      }
      if (_matches(draft, file, media)) {
        return log..add('Rätsel unverändert');
      }
      if (!sameContent(_puzzleIn(draft), comparablePuzzle(payload))) {
        await _rpc('save_editor_puzzle_draft', <String, Object?>{
          'p_id': id,
          'p_fact_id': fact,
          'p_expected_version': _version(draft),
          'p_payload': payload,
          'p_operation': randomOperation(),
        });
        draft = (await _draft(id))!;
      }
      await _rpc('set_puzzle_picture', <String, Object?>{
        'p_id': id,
        'p_expected_version': _version(draft),
        'p_media_id': media,
        'p_region': file.region,
        'p_solvable_without_picture': file.solvableWithoutPicture,
        'p_credit_reveals_answer': file.creditRevealsAnswer,
        'p_operation': randomOperation(),
      });
      log.add('Rätsel als Entwurf gespeichert');
    }
    return log;
  }

  /// Zeigt das Bild in der App. [all] sind die Dateien des Ordners, in ihnen
  /// sucht ein Damals-Bild sein Heute-Bild.
  Future<List<String>> approve(
    PictureFile file,
    List<PictureFile> all,
    String reason,
  ) async {
    _requireSound(file);
    final int fact = await _factOf(file.fact);
    switch (file.purpose) {
      case 'heute':
        return <String>['kommt mit seinem Damals-Bild'];
      case 'raetsel':
        final String media = await _upload(file);
        final String id = await _puzzleId(file, fact);
        final Map<String, Object?>? draft = await _draft(id);
        if (draft == null) {
          return <String>['das Rätsel war schon veröffentlicht'];
        }
        if (!_matches(draft, file, media)) {
          throw const ImportRefused(
            'der Entwurf gleicht der Datei nicht, erst neu einspielen',
          );
        }
        await _rpc('publish_puzzle', <String, Object?>{
          'p_id': id,
          'p_version_id': (draft['version']! as Map<String, Object?>)['id'],
          'p_expected_version': _version(draft),
          'p_reason': reason,
          'p_operation': randomOperation(),
        });
        return <String>['Rätsel veröffentlicht'];
    }
    String? today;
    if (file.today case final String name) {
      final PictureFile? other = all
          .where((PictureFile f) => f.name == name && f.purpose == 'heute')
          .firstOrNull;
      if (other == null) {
        throw ImportRefused('$name.md fehlt oder ist kein Heute-Bild');
      }
      _requireSound(other);
      today = await _upload(other);
    }
    final String media = await _upload(file);
    try {
      await _rpc('attach_fact_media', <String, Object?>{
        'p_fact_id': fact,
        'p_media_id': media,
        'p_role': file.purpose == 'damals' ? 'historical' : 'hero',
        'p_counterpart_media_id': today,
        'p_operation': operationFor('fact_pictures/attach/$fact/$media/$today'),
      });
    } on RpcError catch (e) {
      if (e.message.contains('already has a picture')) {
        throw ImportRefused(
          'am Fakt hängt schon ein anderes Bild, erst zurückziehen: '
          '${e.details}',
        );
      }
      rethrow;
    }
    return <String>['Bild $media hängt am Fakt $fact'];
  }

  static final RegExp _mediaId = RegExp(
    '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',
  );

  /// Nimmt ein Bild aus der App, löscht seine Dateien und liefert die Kennung.
  /// Endgültig.
  ///
  /// [which] ist die Kennung, eine Adresse mit ihr darin oder ein Fakt. Wer sich
  /// beschwert, kennt höchstens eine Adresse oder die Geschichte.
  Future<String> withdraw(String which, String reason) async {
    final String media =
        _mediaId.firstMatch(which)?.group(0) ?? await _onlyPictureOf(which);
    await _edgeFunction(_function, <String, Object?>{
      'action': 'withdraw',
      'operation': randomOperation(),
      'media_id': media,
      'reason': reason,
    });
    return media;
  }

  Future<String> _onlyPictureOf(String fact) async {
    if (!_factName.hasMatch(fact)) {
      throw ImportRefused('$fact ist weder ein Bild noch ein Fakt');
    }
    final List<Object?> rows =
        (await _rpc('get_fact_media', <String, Object?>{
              'p_fact_id': await _factOf(fact),
            }))!
            as List<Object?>;
    String? idIn(Object? picture) => switch (picture) {
      {'large': final String path} => _mediaId.firstMatch(path)?.group(0),
      _ => null,
    };
    final Map<String, String> found = <String, String>{
      for (final Map<String, Object?> row
          in rows.cast<Map<String, Object?>>()) ...<String, String>{
        row['role'] == 'hero' ? 'titelbild' : 'damals': ?idIn(row),
        'heute': ?idIn(row['today']),
      },
    };
    return switch (found.values.toList()) {
      [] => throw ImportRefused(
        'an $fact hängt weder ein Titelbild noch ein Damals-Bild. Ein '
        'Rätselbild geht nur über seine Kennung',
      ),
      [final String media] => media,
      _ => throw ImportRefused(
        'an $fact hängen mehrere Bilder, nimm eine Kennung davon: '
        '${found.entries.map((MapEntry<String, String> e) => '${e.key} ${e.value}').join(', ')}',
      ),
    };
  }

  void _requireSound(PictureFile file) {
    if (file.problems.isNotEmpty) {
      throw ImportRefused(file.problems.join('; '));
    }
  }

  Future<int> _factOf(String fact) async {
    final int? id = await findFact(_rpc, <String, Object?>{
      'payload_version': 1,
      'city_id': await _cityId(fact.split('/').first),
      'category_id': 'hist',
      'longitude': 0,
      'texts': const <Object?>[],
      'sources': const <Object?>[],
      'external_ref': <String, Object?>{
        'source_system': pipelineSourceSystem,
        'external_id': fact,
      },
    });
    return id ?? (throw ImportRefused('den Fakt $fact gibt es nicht'));
  }

  Future<String> _upload(PictureFile file) async {
    final Map<String, Object?> content = <String, Object?>{
      'picture': file.picture,
      'large': base64Encode(file.large),
      'small': base64Encode(file.small),
    };
    final Map<String, Object?> answer =
        (await _edgeFunction(_function, <String, Object?>{
              'action': 'publish',
              'operation': operationFor(
                'fact_pictures/${file.version}/${jsonEncode(content)}',
              ),
              ...content,
            }))!
            as Map<String, Object?>;
    if (answer['state'] != 'ready') {
      throw const ImportRefused(
        'dieses Bild ist zurückgezogen oder zu lange liegen geblieben. Soll es '
        'wiederkommen, braucht die Datei eine höhere FASSUNG',
      );
    }
    return answer['media_id']! as String;
  }

  /// Das Rätsel zu dieser Datei, beim ersten Mal ein leeres. Die Hülle darf
  /// sich nie ändern, sonst passt die Quittung nicht mehr.
  Future<String> _puzzleId(PictureFile file, int fact) async {
    final Object? made = await _rpc(
      'save_editor_puzzle_draft',
      <String, Object?>{
        'p_id': null,
        'p_fact_id': fact,
        'p_expected_version': 0,
        'p_payload': const <String, Object?>{
          'payload_version': 1,
          'presentation_type': 'vor-ort',
          'evaluation_type': 'text',
          'difficulty': 'mittel',
          'texts': <Object?>[],
        },
        'p_operation': operationFor(
          'fact_pictures/puzzle/${file.fact}/${file.name}',
        ),
      },
    );
    final Object? data = (made! as Map<String, Object?>)['data'];
    return (data! as Map<String, Object?>)['puzzle_id']! as String;
  }

  /// Der Entwurf, oder `null`, wenn er keiner mehr ist.
  Future<Map<String, Object?>?> _draft(String id) async {
    try {
      return (await _rpc('get_editor_puzzle_draft', <String, Object?>{
            'p_id': id,
          }))!
          as Map<String, Object?>;
    } on RpcError catch (e) {
      if (e.code == '42501' && e.message.contains('not accessible')) {
        return null;
      }
      rethrow;
    }
  }

  static bool _matches(
    Map<String, Object?> draft,
    PictureFile file,
    String media,
  ) {
    final Map<String, Object?> version =
        draft['version']! as Map<String, Object?>;
    final Object? picture = draft['picture'];
    if (picture is! Map<String, Object?>) {
      return false;
    }
    final Map<String, Object?>? region =
        picture['region'] as Map<String, Object?>?;
    return picture['media_id'] == media &&
        version['solvable_without_picture'] == file.solvableWithoutPicture &&
        version['credit_reveals_answer'] == file.creditRevealsAnswer &&
        sameContent(
          <Object?>[region?['margin'], region?['polygons']],
          <Object?>[file.region?['margin'], file.region?['polygons']],
        ) &&
        sameContent(_puzzleIn(draft), comparablePuzzle(file.puzzle!));
  }

  /// Der Entwurf zum Vergleichen. Aus einer Auswahl mit Stelle macht der
  /// Server `region`, in der Datei bleibt es eine Auswahl.
  static Object _puzzleIn(Map<String, Object?> draft) {
    final Map<String, Object?> version =
        draft['version']! as Map<String, Object?>;
    return comparablePuzzle(<String, Object?>{
      ...draft,
      'version': <String, Object?>{
        ...version,
        if (version['evaluation_type'] == 'region') 'evaluation_type': 'choice',
      },
    });
  }

  static int _version(Map<String, Object?> draft) =>
      (draft['puzzle']! as Map<String, Object?>)['version']! as int;
}

// Befehl -------------------------------------------------------------------------

/// Führt den Befehl aus und liefert den Exitcode.
Future<int> runPictures(
  List<String> arguments,
  Map<String, String> environment,
  StringSink out,
) async {
  SupabaseSession? session;
  try {
    final _Options options = _Options.parse(arguments);
    PictureImporter? importer;
    if (options.write) {
      final Uri target = requireTarget(
        environment['FACT_SUPABASE_URL'],
        options.values['--projekt'],
      );
      final String? key = environment['FACT_SUPABASE_PUBLISHABLE_KEY'];
      final String? token = environment['FACT_EDITOR_TOKEN'];
      requireSession(token, key);
      final SupabaseSession open = session = SupabaseSession(
        target,
        key!,
        token!,
      );
      importer = PictureImporter(
        rpc: open.rpc,
        edgeFunction: open.edgeFunction,
        cityId: open.cityId,
      );
      out.writeln('Ziel: ${target.host}');
    } else {
      out.writeln('Trockenlauf, es wird nichts geschrieben.');
    }
    if (options.values['--zurueckziehen'] case final String which) {
      final String media = await importer!.withdraw(which, options.reason);
      out.writeln('Bild $media ist zurückgezogen, die Dateien sind gelöscht.');
      return 0;
    }

    final List<PictureFile> all = readPictures(options.path!);
    final Set<String> missing = options.only.difference(<String>{
      for (final PictureFile f in all) f.name,
    });
    if (missing.isNotEmpty) {
      throw ImportRefused('nicht da: ${missing.join(', ')}');
    }
    int refused = 0;
    int count = 0;
    for (final PictureFile file in all) {
      if (options.only.isNotEmpty && !options.only.contains(file.name)) {
        continue;
      }
      count++;
      try {
        if (importer == null) {
          if (file.problems.isNotEmpty) {
            throw ImportRefused(file.problems.join('; '));
          }
          out.writeln('${file.name}.md: ${file.purpose} für ${file.fact}');
          continue;
        }
        final List<String> log = options.approve
            ? await importer.approve(file, all, options.reason)
            : await importer.save(file);
        for (final String line in log) {
          out.writeln('${file.name}.md: $line');
        }
      } on ImportRefused catch (e) {
        refused++;
        out.writeln('${file.name}.md: ABGELEHNT: $e');
      } on RpcError catch (e) {
        refused++;
        out.writeln('${file.name}.md: ABGELEHNT: $e');
      }
    }
    out.writeln('$count Bilder gelesen, $refused abgelehnt.');
    return refused == 0 ? 0 : 1;
  } on ImportRefused catch (e) {
    out.writeln('Abbruch: $e');
    return 1;
  } on RpcError catch (e) {
    out.writeln('Abbruch: $e');
    return 1;
  } on IOException catch (e) {
    // Nur die Art: eine Netzmeldung kann die Adresse mit Anhang tragen.
    out.writeln('Abbruch: ${e.runtimeType}');
    return 1;
  } finally {
    session?.close();
  }
}

class _Options {
  factory _Options.parse(List<String> arguments) {
    final List<String> rest = <String>[];
    final Map<String, String> values = <String, String>{};
    final Set<String> flags = <String>{};
    for (int i = 0; i < arguments.length; i++) {
      final String a = arguments[i];
      if (const <String>{
        '--nur',
        '--projekt',
        '--grund',
        '--zurueckziehen',
      }.contains(a)) {
        if (++i == arguments.length) {
          throw ImportRefused('$a braucht einen Wert');
        }
        values[a] = arguments[i];
      } else if (a == '--schreiben' || a == '--freigeben') {
        flags.add(a);
      } else if (a.startsWith('--')) {
        throw ImportRefused('$a gibt es nicht');
      } else {
        rest.add(a);
      }
    }
    final _Options options = _Options._(rest.firstOrNull, values, flags);
    final bool withdraw = values.containsKey('--zurueckziehen');
    if (rest.length != (withdraw ? 0 : 1)) {
      throw const ImportRefused(
        'genau ein Ordner, oder --zurueckziehen ohne Ordner',
      );
    }
    if (withdraw && options.reason.isEmpty) {
      throw const ImportRefused('--zurueckziehen braucht --grund');
    }
    if (options.approve && (options.only.isEmpty || options.reason.isEmpty)) {
      throw const ImportRefused('--freigeben braucht --nur und --grund');
    }
    return options;
  }

  _Options._(this.path, this.values, this._flags);

  final String? path;
  final Map<String, String> values;
  final Set<String> _flags;

  String get reason => (values['--grund'] ?? '').trim();
  bool get approve => _flags.contains('--freigeben');
  bool get write => _flags.isNotEmpty || values.containsKey('--zurueckziehen');
  Set<String> get only => <String>{
    for (final String s in (values['--nur'] ?? '').split(','))
      if (s.trim().isNotEmpty) s.trim(),
  };
}

Future<void> main(List<String> arguments) async {
  exitCode = await runPictures(arguments, Platform.environment, stdout);
}
