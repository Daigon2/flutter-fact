// Bringt fertige Fakten der Pipeline v6 über die Redaktionsverträge (P93) in die
// Datenbank: als angemeldete Redaktion, nie mit service_role.
//
// Aufruf:
//   dart run tool/import_pipeline_facts.dart <Lauf oder Batch>
//       [--nur <slug,slug>] [--schreiben] [--projekt <ref>]
//       [--freigeben --grund <Text> [--ohne-begehung] [--ohne-hook]]
//
// Ohne --schreiben ist es ein Trockenlauf: er liest nur Dateien, zeigt die
// Zuordnung und fragt weder nach einem Ziel noch nach einer Sitzung.
//
// Mit --schreiben kommen Ziel und Sitzung aus der Umgebung, nie aus einem
// Argument: FACT_SUPABASE_URL, FACT_SUPABASE_PUBLISHABLE_KEY und
// FACT_EDITOR_TOKEN. Jedes Ziel außer diesem Rechner braucht --projekt mit
// genau seiner Projektkennung.
//
// Anlegen und Freigeben sind zwei Schritte. --freigeben verlangt Namen und
// Grund, die FREIGABE.md im Batch und einen Entwurf, der der Datei gleicht.
//
// Was die Pipeline liefert und hier kein Zuhause hat, steht in
// docs/rebuild/p122-stammdaten-und-faktenweg.md.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Kategorie der Pipeline (agent_pipeline/kategorien.json) zu `app.categories`.
const Map<String, String> pipelineCategories = <String, String>{
  'Geschichte': 'hist',
  'Bauwerke & Stadtbild': 'arch',
  'Menschen': 'pers',
  'Kunst, Musik & Literatur': 'kult',
  'Legenden & Mythen': 'myth',
  'Kurioses': 'fun',
  'Natur & Wasser': 'geo',
  'Glaube & Kirchen': 'kirche',
  'Dunkle Seiten': 'dark',
  'Essen & Trinken': 'kul',
  'Stadt heute': 'heute',
  // Hat kein eigenes Kapitel (J125).
  'Wissen & Erfindungen': 'hist',
};

/// Unter diesem Namen kennt die Datenbank die Kennungen der Pipeline.
const String pipelineSourceSystem = 'fact_pipeline';

/// Etwas verbietet den nächsten Schritt. [message] nennt nie einen Wert aus
/// der Umgebung.
class ImportRefused implements Exception {
  const ImportRefused(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Eine Ablehnung des Servers.
class RpcError implements Exception {
  const RpcError(this.code, this.message, [this.details]);
  final String code;
  final String message;
  final String? details;
  @override
  String toString() => 'Server lehnt ab ($code): $message';
}

/// Eine Quelle aus `sources/index.json` des Batches.
class SourceInfo {
  const SourceInfo(this.title, this.domain, this.fetchedOn);
  final String title;
  final String domain;
  final String? fetchedOn;
}

/// Ein Rätsel in der Form von `save_editor_puzzle_draft`.
class PipelinePuzzle {
  const PipelinePuzzle(this.level, this.payload);
  final String level;
  final Map<String, Object?> payload;
}

/// Ein fertiger Fakt, übersetzt in die Form der Verträge.
class PipelineFact {
  const PipelineFact({
    required this.slug,
    required this.citySlug,
    required this.title,
    required this.problems,
    required this.skipped,
    required this.warnings,
    required this.puzzles,
    required this.siteChecked,
    required this.batchApproved,
    required this.body,
  });

  final String slug;
  final String citySlug;
  final String title;

  /// Was den ganzen Fakt aufhält.
  final List<String> problems;

  /// Was fehlen darf, aber auffallen soll.
  final List<String> warnings;

  /// Rätselstufen, die nicht mitkommen, mit Grund.
  final List<String> skipped;
  final List<PipelinePuzzle> puzzles;

  /// Ob jemand den Standort des Rätsels vor Ort geprüft hat.
  final bool siteChecked;

  /// Ob im Batch die `FREIGABE.md` der Abnahme liegt.
  final bool batchApproved;

  /// Der Entwurf ohne Stadt, Freigabestand und Kennung.
  final Map<String, Object?> body;

  bool get hasHook => (body['texts']! as List<Object?>).every(
    (Object? text) => (text! as Map<String, Object?>).containsKey('hook'),
  );

  String get externalId => '$citySlug/$slug';

  Map<String, Object?> payload(String cityId, {bool approved = false}) =>
      <String, Object?>{
        'payload_version': 1,
        'city_id': cityId,
        ...body,
        'texts': <Object?>[
          for (final Object? text in body['texts']! as List<Object?>)
            <String, Object?>{
              ...text! as Map<String, Object?>,
              'translation_status': approved ? 'approved' : 'draft',
            },
        ],
        'external_ref': <String, Object?>{
          'source_system': pipelineSourceSystem,
          'external_id': externalId,
        },
      };
}

// Lesen --------------------------------------------------------------------------

/// Die Felder eines Blocks. Kommt eines mehrfach mit verschiedenem Wert vor,
/// steht es in [conflicts].
class PipelineFields {
  /// Liest `NAME: Wert`, eine Zeile je Feld.
  PipelineFields(String block) {
    for (final RegExpMatch m in RegExp(
      r'^([A-Z][A-Z0-9_]*):[ \t]*(.*)$',
      multiLine: true,
    ).allMatches(block)) {
      final String key = m[1]!;
      final String value = m[2]!.trim();
      if (_values.containsKey(key) && _values[key] != value) {
        conflicts.add(key);
      }
      _values.putIfAbsent(key, () => value);
    }
  }

  final Map<String, String> _values = <String, String>{};
  final Set<String> conflicts = <String>{};

  String? operator [](String key) {
    final String? value = _values[key];
    return value == null || value.isEmpty ? null : value;
  }

  bool get isEmpty => _values.isEmpty;
}

/// Liest eine `14_final.md`.
PipelineFact readPipelineFact(
  String slug,
  String text, {
  Map<String, SourceInfo> sources = const <String, SourceInfo>{},
  bool batchApproved = false,
}) {
  final String clean = text.replaceAll('\r\n', '\n');
  final int evidenceAt = clean.indexOf(RegExp(r'^BELEGE:', multiLine: true));
  final String body = evidenceAt < 0 ? clean : clean.substring(0, evidenceAt);
  final String evidence = evidenceAt < 0 ? '' : clean.substring(evidenceAt);
  final RegExp levelLine = RegExp(r'^STUFE ([A-Z_]+):.*$', multiLine: true);
  final List<RegExpMatch> levels = levelLine.allMatches(body).toList();
  final PipelineFields head = PipelineFields(
    levels.isEmpty ? body : body.substring(0, levels.first.start),
  );

  const List<String> required = <String>[
    'TITEL',
    'TITEL_EN',
    'KATEGORIE',
    'STADT',
    'ORT',
    'KOORDINATEN',
    'QUALITY',
    'FAKT',
    'FAKT_EN',
    'QUELLE',
    'QUELLE_EN',
  ];
  final List<String> problems = <String>[
    for (final String key in required)
      if (head[key] == null) '$key fehlt',
    for (final String key in required)
      if (head.conflicts.contains(key)) '$key steht zweimal da',
  ];

  // Der Anreißer auf der Karte. Grenze wie im Vertrag: Zeichen nach dem Trimmen.
  const List<String> hooks = <String>['HOOK', 'HOOK_EN'];
  problems.addAll(<String>[
    for (final String key in hooks)
      if (head.conflicts.contains(key)) '$key steht zweimal da',
    for (final String key in hooks)
      if ((head[key] ?? '').runes.length > 60)
        '$key hat ${head[key]!.runes.length} Zeichen, erlaubt sind 60',
    if ((head['HOOK'] == null) != (head['HOOK_EN'] == null))
      'den HOOK gibt es nur in einer Sprache',
  ]);

  final String? category = head['KATEGORIE'];
  if (category != null && !pipelineCategories.containsKey(category)) {
    problems.add('Kategorie "$category" hat in der Datenbank kein Zuhause');
  }
  final RegExpMatch? point = RegExp(
    r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$',
  ).firstMatch(head['KOORDINATEN'] ?? '');
  if (point == null && head['KOORDINATEN'] != null) {
    problems.add('KOORDINATEN sind kein Paar aus Breite und Länge');
  }
  final int? quality = _quality(head['QUALITY']);
  if (quality == null && head['QUALITY'] != null) {
    problems.add('QUALITY ist nicht 1, 2 oder 3');
  }
  final List<Object?> cited = _sources(evidence, sources);
  if (cited.isEmpty) {
    problems.add('BELEGE nennen keine Quelle');
  }

  final String citySlug = _slug(head['STADT'] ?? '');
  final List<String> skipped = <String>[];
  final List<PipelinePuzzle> puzzles = <PipelinePuzzle>[];
  for (int i = 0; i < levels.length; i++) {
    final String level = levels[i][1]!;
    final PipelineFields fields = PipelineFields(
      body.substring(
        levels[i].end,
        i + 1 < levels.length ? levels[i + 1].start : body.length,
      ),
    );
    // "STUFE KENNER: null (entfällt)": die Pipeline hat sie gestrichen.
    if (fields['TYP'] == null) {
      continue;
    }
    try {
      puzzles.add(
        PipelinePuzzle(level, pipelinePuzzle(level, fields, '$citySlug/$slug')),
      );
    } on ImportRefused catch (e) {
      skipped.add('$level: ${e.message}');
    }
  }

  Map<String, Object?> textIn(String language, String suffix) =>
      <String, Object?>{
        'language_code': language,
        'title': head['TITEL$suffix'],
        'hook': ?head['HOOK$suffix'],
        'body': head['FAKT$suffix'],
        // Ein Eigenname. Fehlt er im Englischen, lehnt validate_fact ab.
        'place': head['ORT'],
        'source_display': head['QUELLE$suffix'],
      };

  final String? checked = head['STANDORT_GEPRUEFT'];
  return PipelineFact(
    slug: slug,
    citySlug: citySlug,
    title: head['TITEL'] ?? '',
    problems: problems,
    skipped: skipped,
    warnings: <String>[
      if (head['HOOK'] == null && head['HOOK_EN'] == null)
        'HOOK fehlt, nach der Freigabe lässt er sich nicht nachtragen',
    ],
    puzzles: puzzles,
    // Form der Pipeline: "offen" oder "JJJJ-MM-TT GPS 6 m Name".
    siteChecked:
        checked != null && RegExp(r'^\d{4}-\d{2}-\d{2}\b').hasMatch(checked),
    batchApproved: batchApproved,
    body: <String, Object?>{
      'category_id': pipelineCategories[category],
      'latitude': point == null ? null : double.parse(point[1]!),
      'longitude': point == null ? null : double.parse(point[2]!),
      'quality_score': quality,
      'texts': <Object?>[textIn('de', ''), textIn('en', '_EN')],
      'sources': cited,
    },
  );
}

int? _quality(String? value) {
  final int? number = int.tryParse(value ?? '');
  return number != null && number >= 1 && number <= 3 ? number : null;
}

String _slug(String city) => city
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss')
    .replaceAll(RegExp('[^a-z0-9]+'), '-');

/// Jede Adresse aus den Belegen einmal, in der Reihenfolge ihres Auftretens.
List<Object?> _sources(String evidence, Map<String, SourceInfo> known) {
  final Set<String> urls = <String>{
    for (final RegExpMatch m in RegExp(r'https?://\S+').allMatches(evidence))
      m[0]!,
  };
  return <Object?>[
    for (final (int i, String url) in urls.indexed)
      <String, Object?>{
        'position': i + 1,
        'citation': switch (known[url]) {
          final SourceInfo s when s.title.isNotEmpty =>
            '${s.title} (${s.domain})',
          _ => Uri.parse(url).host,
        },
        'url': Uri.parse(url).toString(),
        'accessed_on': ?known[url]?.fetchedOn,
      },
  ];
}

const Map<String, String> _difficulties = <String, String>{
  'LEICHT': 'leicht',
  'STANDARD': 'mittel',
  'KENNER': 'schwer',
};

/// Ein Rätsel in der Form von `save_editor_puzzle_draft`.
///
/// [withPicture] nimmt auch `hotspot` an und liest dessen Liste aus `OPTIONEN`.
/// Ohne das hält ein Foto das Rätsel auf, dafür gibt es
/// `tool/import_pictures.dart`.
Map<String, Object?> pipelinePuzzle(
  String level,
  PipelineFields f,
  String factId, {
  bool withPicture = false,
}) {
  final String? difficulty = _difficulties[level];
  if (difficulty == null) {
    throw const ImportRefused(
      'zweiter Kandidat, die Begehung wählt zwischen ihm und STANDARD',
    );
  }
  final String type = f['TYP']!;
  final bool spot = withPicture && type == 'hotspot';
  if (!spot && !const <String>{'mcq', 'zahl', 'wort'}.contains(type)) {
    throw ImportRefused('Typ $type hat keinen Vertrag');
  }
  if (!withPicture && f['FOTO_URL'] != null) {
    throw const ImportRefused(
      'braucht ein Foto, das geht über tool/import_pictures.dart',
    );
  }
  if (f.conflicts.isNotEmpty) {
    throw ImportRefused('${f.conflicts.join(', ')} steht zweimal da');
  }

  String need(String key) => f[key] ?? (throw ImportRefused('$key fehlt'));
  // Was es in einer Sprache gibt, muss es in beiden geben.
  List<String> both(String key, String suffix) {
    if ((f[key] == null) != (f['${key}_EN'] == null)) {
      throw ImportRefused('$key gibt es nur in einer Sprache');
    }
    return <String>[?f['$key$suffix']];
  }

  List<String> split(String value) => <String>[
    for (final String part in value.split('|'))
      if (part.trim().isNotEmpty) part.trim(),
  ];

  final bool counted = type == 'zahl' && f['FORMAT'] == 'F9';
  // Einmal für beide Sprachen, damit dieselbe Kennung dieselbe Antwort meint.
  final List<int> order = spot || type == 'mcq'
      ? _shuffled(split(need('OPTIONEN')).length, '$factId/$level')
      : const <int>[];

  (List<Object?>, Map<String, Object?>) answerIn(String suffix) {
    switch (type) {
      case 'mcq' || 'hotspot':
        final List<String> options = split(need('OPTIONEN$suffix'));
        final List<String> german = split(need('OPTIONEN'));
        int correctOf(List<String> all) {
          final List<int> marked = <int>[
            for (final (int i, String o) in all.indexed)
              if (o.contains('✓')) i,
          ];
          return marked.length == 1
              ? marked.single
              : throw const ImportRefused(
                  'genau eine Option braucht den Haken',
                );
        }

        if (options.length < 2 ||
            options.length != german.length ||
            correctOf(options) != correctOf(german)) {
          throw const ImportRefused(
            'die Optionen beider Sprachen passen nicht zusammen',
          );
        }
        String idAt(int place) => String.fromCharCode(97 + place);
        return (
          <Object?>[
            for (final (int place, int source) in order.indexed)
              <String, Object?>{
                'id': idAt(place),
                'position': place + 1,
                'label': options[source].replaceAll('✓', '').trim(),
              },
          ],
          <String, Object?>{
            'correct_choice_id': idAt(order.indexOf(correctOf(german))),
          },
        );
      case 'zahl':
        final num expected = _number(need('ANTWORT'));
        final num tolerance = _tolerance(f['TOLERANZ'] ?? '0', expected);
        if (counted && (expected is! int || tolerance is! int)) {
          throw const ImportRefused('gezählt wird nur mit ganzen Zahlen');
        }
        return (
          const <Object?>[],
          <String, Object?>{
            'expected_number': expected,
            'tolerance': tolerance,
          },
        );
      default:
        return (
          const <Object?>[],
          <String, Object?>{
            'accepted_texts': <String>{
              ...split(f['ANTWORT$suffix'] ?? need('ANTWORT')),
              ...split(f['AKZEPTIERT$suffix'] ?? ''),
            }.toList(),
          },
        );
    }
  }

  Map<String, Object?> textIn(String language, String suffix) {
    final (List<Object?> choices, Map<String, Object?> solution) = answerIn(
      suffix,
    );
    return <String, Object?>{
      'language_code': language,
      'question': need('FRAGE$suffix'),
      'choices': choices,
      'solution': <String, Object?>{
        ...solution,
        'explanation': both('AUFLOESUNG', suffix).firstOrNull,
      },
      'hints': <String>[...both('TIPP_1', suffix), ...both('TIPP_2', suffix)],
    };
  }

  return <String, Object?>{
    'payload_version': 1,
    'presentation_type': spot || type == 'mcq'
        ? type
        : counted
        ? 'zaehlen'
        : 'vor-ort',
    'evaluation_type': switch (type) {
      'mcq' || 'hotspot' => 'choice',
      'wort' => 'text',
      _ => counted ? 'count' : 'number',
    },
    'difficulty': difficulty,
    'quality': _quality(f['QUALITAET']),
    'texts': <Object?>[textIn('de', ''), textIn('en', '_EN')],
  };
}

num _number(String value) {
  final String digits = RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(value)
      ? value.replaceAll(RegExp('[.,]'), '')
      : value.replaceFirst(',', '.');
  return num.tryParse(digits) ??
      (throw const ImportRefused('ANTWORT ist keine Zahl'));
}

/// `8 %` heißt in der Pipeline: Anteil der Antwort. Der Vertrag kennt nur die
/// feste Spanne.
num _tolerance(String value, num expected) {
  final RegExpMatch? m = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*(%?)$',
  ).firstMatch(value);
  if (m == null) {
    throw const ImportRefused('TOLERANZ ist weder Zahl noch Prozent');
  }
  final num amount = num.parse(m[1]!.replaceFirst(',', '.'));
  if (m[2]!.isEmpty) {
    return amount;
  }
  final num span = (expected * amount).round() / 100;
  return span == span.roundToDouble() ? span.round() : span;
}

/// FNV-1a, 64 Bit. Muss auf jedem Rechner und in jedem Lauf gleich sein, das
/// sichert `hashCode` nicht zu.
int _hash(String text, [int start = 0xcbf29ce4]) {
  int hash = (start << 32) | 0x84222325;
  for (final int byte in utf8.encode(text)) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  return hash;
}

/// Eine feste Mischung je [key]. Die Pipeline schreibt die richtige Antwort
/// meist zuerst, und die App mischt nicht.
List<int> _shuffled(int length, String key) {
  final List<int> order = List<int>.generate(length, (int i) => i);
  for (int i = length - 1; i > 0; i--) {
    final int j = (_hash('$key/$i') >>> 16) % (i + 1);
    final int kept = order[i];
    order[i] = order[j];
    order[j] = kept;
  }
  return order;
}

/// Alle fertigen Fakten eines Laufs oder eines einzelnen Batches: im
/// `00_batch.json` genannt und mit einer `14_final.md`. Alles andere mit einer
/// Endfassung ist verworfen oder alt.
List<PipelineFact> readRun(String path) {
  final List<Directory> batches = <Directory>[
    if (File('$path/00_batch.json').existsSync())
      Directory(path)
    else if (Directory(path).existsSync())
      for (final FileSystemEntity e in Directory(path).listSync())
        if (e is Directory && File('${e.path}/00_batch.json').existsSync()) e,
  ]..sort((Directory a, Directory b) => a.path.compareTo(b.path));
  if (batches.isEmpty) {
    throw const ImportRefused('unter dem Pfad liegt keine 00_batch.json');
  }
  final List<PipelineFact> facts = <PipelineFact>[];
  final Set<String> seen = <String>{};
  for (final Directory batch in batches) {
    final Map<String, SourceInfo> sources = _sourceIndex(batch);
    final bool approved = File('${batch.path}/FREIGABE.md').existsSync();
    final Map<String, Object?> plan =
        jsonDecode(File('${batch.path}/00_batch.json').readAsStringSync())
            as Map<String, Object?>;
    for (final Object? entry in plan['fakten']! as List<Object?>) {
      final String slug = (entry! as Map<String, Object?>)['slug']! as String;
      final File file = File('${batch.path}/$slug/14_final.md');
      if (!file.existsSync()) {
        continue;
      }
      if (!seen.add(slug)) {
        throw ImportRefused('$slug ist in zwei Batches fertig');
      }
      facts.add(
        readPipelineFact(
          slug,
          file.readAsStringSync(),
          sources: sources,
          batchApproved: approved,
        ),
      );
    }
  }
  return facts;
}

Map<String, SourceInfo> _sourceIndex(Directory batch) {
  final File file = File('${batch.path}/sources/index.json');
  if (!file.existsSync()) {
    return const <String, SourceInfo>{};
  }
  final Map<String, Object?> index =
      jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return <String, SourceInfo>{
    for (final Map<String, Object?> s
        in (index['sources']! as List<Object?>).cast<Map<String, Object?>>())
      s['url']! as String: SourceInfo(
        (s['title'] as String? ?? '').trim(),
        s['domain'] as String? ?? Uri.parse(s['url']! as String).host,
        RegExp(
          r'^\d{4}-\d{2}-\d{2}',
        ).stringMatch(s['fetched_at'] as String? ?? ''),
      ),
  };
}

// Ziel und Sitzung ---------------------------------------------------------------

/// Die Adresse, an die geschrieben werden darf, oder ein Abbruch.
Uri requireTarget(String? address, String? project) {
  final Uri? uri = Uri.tryParse(address ?? '');
  if (uri == null ||
      !uri.hasAuthority ||
      uri.userInfo.isNotEmpty ||
      !const <String>{'http', 'https'}.contains(uri.scheme)) {
    throw const ImportRefused('FACT_SUPABASE_URL ist keine Adresse');
  }
  final bool local = const <String>{
    '127.0.0.1',
    'localhost',
    '::1',
  }.contains(uri.host);
  if (project == null) {
    if (!local) {
      throw ImportRefused(
        '"${uri.host}" ist nicht dieser Rechner. Ein anderes Ziel braucht '
        '--projekt mit seiner Kennung.',
      );
    }
  } else if (!RegExp(r'^[a-z]{20}$').hasMatch(project) ||
      uri.scheme != 'https' ||
      uri.port != 443 ||
      uri.host != '$project.supabase.co') {
    throw const ImportRefused(
      '--projekt und FACT_SUPABASE_URL meinen nicht dasselbe Projekt',
    );
  }
  return Uri(scheme: uri.scheme, host: uri.host, port: uri.port);
}

Map<String, Object?> _claims(String token) {
  try {
    return jsonDecode(
          utf8.decode(
            base64Url.decode(base64Url.normalize(token.split('.')[1])),
          ),
        )
        as Map<String, Object?>;
  } on Object {
    return const <String, Object?>{};
  }
}

/// Das Konto hinter [token], oder ein Abbruch. Die Rolle editor prüft der
/// Server, hier geht es nur darum, keinen Generalschlüssel anzunehmen.
String requireSession(String? token, String? apiKey) {
  if (apiKey == null ||
      apiKey.isEmpty ||
      apiKey.startsWith('sb_secret_') ||
      _claims(apiKey)['role'] == 'service_role') {
    throw const ImportRefused(
      'FACT_SUPABASE_PUBLISHABLE_KEY muss der öffentliche Schlüssel sein',
    );
  }
  final Map<String, Object?> claims = _claims(token ?? '');
  final Object? account = claims['sub'];
  if (claims['role'] != 'authenticated' ||
      claims['is_anonymous'] == true ||
      account is! String) {
    throw const ImportRefused(
      'FACT_EDITOR_TOKEN muss die Sitzung eines angemeldeten Kontos sein',
    );
  }
  return account;
}

/// Eine angemeldete Verbindung zur öffentlichen Schnittstelle.
class SupabaseSession {
  SupabaseSession(this._target, this._apiKey, this._token);

  final Uri _target;
  final String _apiKey;
  final String _token;
  // Kein Umweg über einen Proxy aus der Umgebung: der sähe die Sitzung.
  final HttpClient _http = HttpClient()..findProxy = ((_) => 'DIRECT');

  Future<Object?> rpc(String name, Map<String, Object?> arguments) =>
      _send('POST', _target.replace(path: '/rest/v1/rpc/$name'), arguments);

  /// Ruft eine Edge Function. Eine Absage trägt deren Kürzel als Code.
  Future<Object?> edgeFunction(String name, Map<String, Object?> arguments) =>
      _send('POST', _target.replace(path: '/functions/v1/$name'), arguments);

  Future<String> cityId(String slug) async {
    final Object? rows = await _send(
      'GET',
      _target.replace(
        path: '/rest/v1/cities',
        queryParameters: <String, String>{'slug': 'eq.$slug', 'select': 'id'},
      ),
    );
    final Object? row = (rows! as List<Object?>).singleOrNull;
    if (row == null) {
      throw ImportRefused('die Stadt $slug ist nicht live');
    }
    return (row as Map<String, Object?>)['id']! as String;
  }

  Future<Object?> _send(String method, Uri uri, [Object? body]) async {
    final HttpClientRequest request = await _http.openUrl(method, uri)
      ..followRedirects = false;
    request.headers
      ..set('apikey', _apiKey)
      ..set(HttpHeaders.authorizationHeader, 'Bearer $_token')
      ..contentType = ContentType.json;
    if (body != null) {
      request.add(utf8.encode(jsonEncode(body)));
    }
    final HttpClientResponse response = await request.close();
    final String text = await utf8.decodeStream(response);
    if (response.statusCode == HttpStatus.ok) {
      return jsonDecode(text);
    }
    Object? error;
    try {
      error = jsonDecode(text);
    } on FormatException {
      error = null;
    }
    if (error case {'error': final String refusal}) {
      throw RpcError(refusal, 'Edge Function');
    }
    throw error is Map<String, Object?> && error['code'] is String
        ? RpcError(
            error['code']! as String,
            '${error['message']}',
            error['details'] as String?,
          )
        : RpcError('HTTP ${response.statusCode}', 'keine lesbare Antwort');
  }

  void close() => _http.close();
}

// Schreiben ----------------------------------------------------------------------

typedef Rpc = Future<Object?> Function(String name, Map<String, Object?> args);

/// Legt Entwürfe an und gibt sie frei.
///
/// Wiederholbar ohne eigenes Gedächtnis: den Fakt findet die externe Kennung.
/// Für Rätsel gibt es keine (D33), sie findet die Quittung ihrer Anlage: das
/// leere Rätsel entsteht immer mit derselben Vorgangsnummer, und der Server
/// antwortet darauf jedes Mal mit demselben Rätsel. Quittungen gehören einem
/// Konto, deshalb muss auch immer dasselbe Konto importieren.
class FactImporter {
  FactImporter(this._rpc, this._account);

  final Rpc _rpc;
  final String _account;

  /// Legt [fact] als Entwurf an oder zieht den Entwurf nach.
  Future<List<String>> saveDrafts(PipelineFact fact, String cityId) async {
    _requireMapped(fact);
    final List<String> log = <String>[];
    final Map<String, Object?> payload = fact.payload(cityId);
    int? id = await _find(fact, cityId);
    if (id == null) {
      final Map<String, Object?> saved = await _saveFact(null, 0, payload);
      id = _data(saved)['fact_id']! as int;
      log.add('Entwurf $id angelegt');
    } else {
      final Map<String, Object?>? draft = await _factDraft(id);
      if (draft == null) {
        // Der Vertrag ändert Veröffentlichtes nicht.
        return <String>['Fakt $id ist kein Entwurf mehr, nichts geändert'];
      }
      if (sameContent(_factOf(draft), _factOf(payload))) {
        log.add('Entwurf $id unverändert');
      } else {
        await _saveFact(id, _version(draft['fact']), payload);
        log.add('Entwurf $id nachgezogen');
      }
    }
    for (final PipelinePuzzle puzzle in fact.puzzles) {
      final String puzzleId = await _puzzleId(fact, puzzle, id);
      final Map<String, Object?>? draft = await _puzzleDraft(puzzleId);
      if (draft == null) {
        log.add('Rätsel ${puzzle.level} ist schon veröffentlicht');
      } else if (sameContent(
        comparablePuzzle(draft),
        comparablePuzzle(puzzle.payload),
      )) {
        log.add('Rätsel ${puzzle.level} unverändert');
      } else {
        await _rpc('save_editor_puzzle_draft', <String, Object?>{
          'p_id': puzzleId,
          'p_fact_id': id,
          'p_expected_version': _version(draft['puzzle']),
          'p_payload': puzzle.payload,
          'p_operation': randomOperation(),
        });
        log.add('Rätsel ${puzzle.level} gespeichert');
      }
    }
    return log;
  }

  /// Veröffentlicht den Entwurf von [fact], und seine Rätsel, sobald der
  /// Standort geprüft ist oder [withoutSiteCheck] es ausdrücklich erlaubt.
  Future<List<String>> approve(
    PipelineFact fact,
    String cityId,
    String reason, {
    bool withoutSiteCheck = false,
    bool withoutHook = false,
  }) async {
    _requireMapped(fact);
    if (!fact.batchApproved) {
      throw const ImportRefused('im Batch fehlt die FREIGABE.md der Abnahme');
    }
    final int? id = await _find(fact, cityId);
    if (id == null) {
      throw const ImportRefused('es gibt noch keinen Entwurf');
    }
    final Map<String, Object?>? draft = await _factDraft(id);
    final Map<String, Object?> payload = fact.payload(cityId, approved: true);
    if (draft != null && !sameContent(_factOf(draft), _factOf(payload))) {
      throw const ImportRefused(
        'der Entwurf gleicht der Datei nicht, erst neu anlegen',
      );
    }
    if (draft != null && !fact.hasHook && !withoutHook) {
      throw const ImportRefused(
        'ohne HOOK nur mit --ohne-hook, nachtragen geht später nicht',
      );
    }
    // Erst alles prüfen, dann veröffentlichen: ein Fakt lässt sich danach
    // nicht mehr ändern.
    final List<(String, String, Map<String, Object?>)> waiting =
        <(String, String, Map<String, Object?>)>[];
    final bool withPuzzles = fact.siteChecked || withoutSiteCheck;
    if (withPuzzles) {
      for (final PipelinePuzzle puzzle in fact.puzzles) {
        final String puzzleId = await _puzzleId(fact, puzzle, id);
        final Map<String, Object?>? now = await _puzzleDraft(puzzleId);
        if (now == null) {
          continue;
        }
        if (!sameContent(
          comparablePuzzle(now),
          comparablePuzzle(puzzle.payload),
        )) {
          throw ImportRefused(
            'Rätsel ${puzzle.level} gleicht der Datei nicht, erst neu anlegen',
          );
        }
        waiting.add((puzzle.level, puzzleId, now));
      }
    }

    final List<String> log = <String>[];
    if (draft == null) {
      log.add('Fakt $id war schon veröffentlicht');
    } else {
      final Map<String, Object?> saved = await _saveFact(
        id,
        _version(draft['fact']),
        payload,
      );
      await _rpc('publish_fact', <String, Object?>{
        'p_id': id,
        'p_expected_version': saved['entity_version'],
        'p_reason': reason,
        'p_operation': randomOperation(),
      });
      log.add('Fakt $id veröffentlicht');
    }
    for (final (String level, String puzzleId, Map<String, Object?> now)
        in waiting) {
      await _rpc('publish_puzzle', <String, Object?>{
        'p_id': puzzleId,
        'p_version_id': (now['version']! as Map<String, Object?>)['id'],
        'p_expected_version': _version(now['puzzle']),
        'p_reason': reason,
        'p_operation': randomOperation(),
      });
      log.add('Rätsel $level veröffentlicht');
    }
    if (!withPuzzles && fact.puzzles.isNotEmpty) {
      log.add('Rätsel warten auf die Begehung');
    }
    return log;
  }

  void _requireMapped(PipelineFact fact) {
    if (fact.problems.isNotEmpty) {
      throw ImportRefused(fact.problems.join('; '));
    }
  }

  Future<int?> _find(PipelineFact fact, String cityId) =>
      findFact(_rpc, fact.payload(cityId));

  Future<Map<String, Object?>> _saveFact(
    int? id,
    int version,
    Map<String, Object?> payload,
  ) async =>
      (await _rpc('save_editor_fact_draft', <String, Object?>{
            'p_id': id,
            'p_expected_version': version,
            'p_payload': payload,
            'p_operation': randomOperation(),
          }))!
          as Map<String, Object?>;

  Future<Map<String, Object?>?> _factDraft(int id) async {
    final Map<String, Object?>? draft = await _draft(
      'get_editor_fact_draft',
      id,
    );
    if (draft != null &&
        (draft['fact']! as Map<String, Object?>)['author_id'] != _account) {
      throw const ImportRefused(
        'der Entwurf gehört einem anderen Konto, dessen Rätsel dieses hier '
        'nicht wiederfindet',
      );
    }
    return draft;
  }

  Future<Map<String, Object?>?> _puzzleDraft(String id) =>
      _draft('get_editor_puzzle_draft', id);

  /// Der Entwurf, oder null, wenn er keiner mehr ist.
  Future<Map<String, Object?>?> _draft(String name, Object id) async {
    try {
      return (await _rpc(name, <String, Object?>{'p_id': id}))!
          as Map<String, Object?>;
    } on RpcError catch (e) {
      if (e.code == '42501' && e.message.contains('not accessible')) {
        return null;
      }
      rethrow;
    }
  }

  Future<String> _puzzleId(
    PipelineFact fact,
    PipelinePuzzle puzzle,
    int factId,
  ) async {
    final String key =
        '$pipelineSourceSystem/${fact.externalId}/${puzzle.level}';
    // Diese Hülle darf sich nie ändern, sonst passt die Quittung nicht mehr.
    final Object? made = await _rpc(
      'save_editor_puzzle_draft',
      <String, Object?>{
        'p_id': null,
        'p_fact_id': factId,
        'p_expected_version': 0,
        'p_payload': const <String, Object?>{
          'payload_version': 1,
          'presentation_type': 'vor-ort',
          'evaluation_type': 'text',
          'difficulty': 'mittel',
          'texts': <Object?>[],
        },
        'p_operation': operationFor(key),
      },
    );
    return _data(made! as Map<String, Object?>)['puzzle_id']! as String;
  }

  static Map<String, Object?> _data(Map<String, Object?> answer) =>
      answer['data']! as Map<String, Object?>;

  static int _version(Object? row) =>
      (row! as Map<String, Object?>)['version']! as int;
}

/// Der Fakt zur externen Kennung in [payload], ohne etwas anzulegen.
///
/// Einen Lesevertrag dafür gibt es nicht. Der Entwurfsvertrag prüft die
/// Kennung aber vor den Koordinaten: ist sie vergeben, nennt er den Fakt,
/// sonst scheitert er an der unmöglichen Breite.
Future<int?> findFact(Rpc rpc, Map<String, Object?> payload) async {
  try {
    await rpc('save_editor_fact_draft', <String, Object?>{
      'p_id': null,
      'p_expected_version': 0,
      'p_payload': <String, Object?>{...payload, 'latitude': 999},
      'p_operation': randomOperation(),
    });
  } on RpcError catch (e) {
    if (e.code == '23505' && e.details != null) {
      return int.parse(e.details!);
    }
    if (e.code == '22023' && e.message.contains('coordinates')) {
      return null;
    }
    rethrow;
  }
  throw const ImportRefused('der Vertrag nahm eine unmögliche Breite an');
}

/// Was an einem Fakt verglichen wird, aus dem Entwurf oder aus dem Payload.
/// Der Freigabestand der Texte gehört nicht dazu.
Object _factOf(Map<String, Object?> value) {
  final Map<String, Object?> f =
      value['fact'] as Map<String, Object?>? ?? value;
  final (double, double) at = f.containsKey('location')
      ? pointOf(f['location'])
      : (
          (f['latitude']! as num).toDouble(),
          (f['longitude']! as num).toDouble(),
        );
  return <Object?>[
    _pick(f, const <String>['city_id', 'category_id', 'quality_score']),
    at.$1.toStringAsFixed(7),
    at.$2.toStringAsFixed(7),
    for (final Object? t in value['texts']! as List<Object?>)
      _pick(t! as Map<String, Object?>, const <String>[
        'language_code',
        'title',
        'body',
        'place',
        'source_display',
        'hook',
        // Kommt nicht aus der Pipeline. Hat die Redaktion hier von Hand etwas
        // ergänzt, soll das auffallen.
        'caption',
        'body_extra',
        'body_background',
        'body_today',
      ]),
    for (final Object? s in value['sources']! as List<Object?>)
      _pick(s! as Map<String, Object?>, const <String>[
        'position',
        'citation',
        'url',
        'accessed_on',
      ]),
  ];
}

/// Was an einem Rätsel verglichen wird, aus dem Entwurf oder aus dem Payload.
Object comparablePuzzle(Map<String, Object?> value) => <Object?>[
  _pick(value['version'] as Map<String, Object?>? ?? value, const <String>[
    'presentation_type',
    'evaluation_type',
    'difficulty',
    'quality',
  ]),
  for (final Map<String, Object?> t
      in (value['texts']! as List<Object?>).cast<Map<String, Object?>>())
    <Object?>[
      _pick(t, const <String>['language_code', 'question', 'hints']),
      for (final Object? c in t['choices']! as List<Object?>)
        _pick(c! as Map<String, Object?>, const <String>[
          'id',
          'position',
          'label',
        ]),
      _pick(
        t['solution'] as Map<String, Object?>? ?? const <String, Object?>{},
        const <String>[
          'correct_choice_id',
          'accepted_texts',
          'expected_number',
          'tolerance',
          'explanation',
        ],
      ),
    ],
];

List<Object?> _pick(Map<String, Object?> row, List<String> keys) => <Object?>[
  // 6150 und 6150.0 sind dieselbe Zahl.
  for (final String key in keys)
    row[key] is num ? (row[key]! as num).toDouble() : row[key],
];

/// Ob zwei Vergleichswerte gleich sind.
bool sameContent(Object a, Object b) => jsonEncode(a) == jsonEncode(b);

/// Breite und Länge aus der Spalte `location`: GeoJSON oder EWKB.
(double, double) pointOf(Object? location) {
  if (location is Map<String, Object?>) {
    final List<Object?> at = location['coordinates']! as List<Object?>;
    return ((at[1]! as num).toDouble(), (at[0]! as num).toDouble());
  }
  final String hex = location! as String;
  final ByteData bytes = ByteData.sublistView(
    Uint8List.fromList(<int>[
      for (int i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ]),
  );
  final Endian order = bytes.getUint8(0) == 1 ? Endian.little : Endian.big;
  final int start = bytes.lengthInBytes - 16;
  return (bytes.getFloat64(start + 8, order), bytes.getFloat64(start, order));
}

/// Eine Vorgangsnummer für etwas, das sich nicht wiederholen soll.
String randomOperation() {
  final Random random = Random.secure();
  int half() => (random.nextInt(1 << 32) << 32) | random.nextInt(1 << 32);
  return _uuid(half(), half());
}

/// Die Vorgangsnummer zu [key], in jedem Lauf dieselbe.
String operationFor(String key) => _uuid(_hash(key), _hash(key, 0x6c62272e));

/// 128 Bit als UUID der Fassung 4.
String _uuid(int high, int low) {
  final ByteData bytes = ByteData(16)
    ..setInt64(0, high)
    ..setInt64(8, low);
  bytes
    ..setUint8(6, bytes.getUint8(6) & 0x0f | 0x40)
    ..setUint8(8, bytes.getUint8(8) & 0x3f | 0x80);
  final String hex = <String>[
    for (int i = 0; i < 16; i++)
      bytes.getUint8(i).toRadixString(16).padLeft(2, '0'),
  ].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

// Befehl -------------------------------------------------------------------------

/// Führt den Befehl aus und liefert den Exitcode.
Future<int> runImport(
  List<String> arguments,
  Map<String, String> environment,
  StringSink out,
) async {
  SupabaseSession? session;
  try {
    final _Options options = _Options.parse(arguments);
    List<PipelineFact> facts = readRun(options.path);
    if (options.only.isNotEmpty) {
      final Set<String> known = <String>{
        for (final PipelineFact f in facts) f.slug,
      };
      final Set<String> missing = options.only.difference(known);
      if (missing.isNotEmpty) {
        throw ImportRefused('nicht fertig: ${missing.join(', ')}');
      }
      facts = <PipelineFact>[
        for (final PipelineFact f in facts)
          if (options.only.contains(f.slug)) f,
      ];
    }

    FactImporter? importer;
    if (options.write) {
      final Uri target = requireTarget(
        environment['FACT_SUPABASE_URL'],
        options.project,
      );
      final String? key = environment['FACT_SUPABASE_PUBLISHABLE_KEY'];
      final String? token = environment['FACT_EDITOR_TOKEN'];
      final String account = requireSession(token, key);
      session = SupabaseSession(target, key!, token!);
      importer = FactImporter(session.rpc, account);
      out.writeln('Ziel: ${target.host}');
    } else {
      out.writeln('Trockenlauf, es wird nichts geschrieben.');
    }

    final Map<String, String> cities = <String, String>{};
    int refused = 0;
    for (final PipelineFact fact in facts) {
      out.writeln(
        '${fact.slug}: "${fact.title}", '
        '${fact.puzzles.length} Rätsel (${fact.puzzles.map((PipelinePuzzle p) => p.level).join(', ')})',
      );
      for (final String line in fact.warnings) {
        out.writeln('  WARNUNG: $line');
      }
      for (final String line in fact.skipped) {
        out.writeln('  ausgelassen, $line');
      }
      try {
        if (fact.problems.isNotEmpty) {
          throw ImportRefused(fact.problems.join('; '));
        }
        if (importer == null) {
          continue;
        }
        final String city = cities[fact.citySlug] ??= await session!.cityId(
          fact.citySlug,
        );
        final List<String> log = options.approve
            ? await importer.approve(
                fact,
                city,
                options.reason!,
                withoutSiteCheck: options.withoutSiteCheck,
                withoutHook: options.withoutHook,
              )
            : await importer.saveDrafts(fact, city);
        for (final String line in log) {
          out.writeln('  $line');
        }
      } on ImportRefused catch (e) {
        refused++;
        out.writeln('  ABGELEHNT: $e');
      } on RpcError catch (e) {
        refused++;
        out.writeln('  ABGELEHNT: $e');
      }
    }
    final int bare = facts.where((PipelineFact f) => !f.hasHook).length;
    out.writeln(
      '${facts.length} Fakten gelesen, $refused abgelehnt, $bare ohne Hook.',
    );
    return refused == 0 ? 0 : 1;
  } on ImportRefused catch (e) {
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
  _Options._(this.path);

  factory _Options.parse(List<String> arguments) {
    final List<String> rest = <String>[];
    final Map<String, String> values = <String, String>{};
    final Set<String> flags = <String>{};
    for (int i = 0; i < arguments.length; i++) {
      final String a = arguments[i];
      if (const <String>{'--nur', '--projekt', '--grund'}.contains(a)) {
        if (++i == arguments.length) {
          throw ImportRefused('$a braucht einen Wert');
        }
        values[a] = arguments[i];
      } else if (const <String>{
        '--schreiben',
        '--freigeben',
        '--ohne-begehung',
        '--ohne-hook',
      }.contains(a)) {
        flags.add(a);
      } else if (a.startsWith('--')) {
        throw ImportRefused('$a gibt es nicht');
      } else {
        rest.add(a);
      }
    }
    if (rest.length != 1) {
      throw const ImportRefused('genau ein Pfad zu einem Lauf oder Batch');
    }
    final _Options options = _Options._(rest.single)
      ..only = <String>{
        for (final String s in (values['--nur'] ?? '').split(','))
          if (s.trim().isNotEmpty) s.trim(),
      }
      ..project = values['--projekt']
      ..reason = values['--grund']?.trim()
      ..write = flags.contains('--schreiben')
      ..approve = flags.contains('--freigeben')
      ..withoutSiteCheck = flags.contains('--ohne-begehung')
      ..withoutHook = flags.contains('--ohne-hook');
    if (options.approve &&
        (options.only.isEmpty || (options.reason ?? '').isEmpty)) {
      throw const ImportRefused('--freigeben braucht --nur und --grund');
    }
    return options;
  }

  final String path;
  Set<String> only = <String>{};
  String? project;
  String? reason;
  bool write = false;
  bool approve = false;
  bool withoutSiteCheck = false;
  bool withoutHook = false;
}

Future<void> main(List<String> arguments) async {
  exitCode = await runImport(arguments, Platform.environment, stdout);
}
