// Tests für tool/import_pipeline_facts.dart (P122). Der Fakt ist erfunden, das
// Repository ist öffentlich. Den Weg durch die echte Datenbank zeigt die Probe
// in docs/rebuild/p122-stammdaten-und-faktenweg.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/import_pipeline_facts.dart';

/// Eine erfundene Projektkennung.
const String _ref = 'abcdefghijklmnopqrst';

const String _head = '''
# FACT-App Fakt: probebrunnen

---
TITEL: Der Brunnen ohne Wasser
TITEL_EN: The Well Without Water
HOOK: Warum blieb er trocken?
HOOK_EN: Why did it stay dry?
KATEGORIE: Dunkle Seiten
KATEGORIE_EN: Dark Sides
STIMMUNG: staunen
STADT: München
ORT: Probebrunnen
KOORDINATEN: 48.1360300, 11.5739600
QUALITY: 2
SENSIBEL: nein
FAKT: Der Brunnen blieb trocken. Niemand weiß, warum.
FAKT_EN: The well stayed dry. Nobody knows why.
QUELLE: Probearchiv (example.org); Müllers Heft (example.com)
QUELLE_EN: Sample archive (example.org); Müller's notebook (example.com)
STATION: ja
STANDORT_GEPRUEFT: offen
HINWEIS_1: Sucht den Platz.
HINWEIS_1_EN: Find the square.
SENSIBEL: nein
''';

const String _easy = '''

STUFE LEICHT:
FORMAT: F1
TYP: mcq
FRAGE: Was fehlt dem Brunnen?
FRAGE_EN: What is the well missing?
OPTIONEN: Wasser ✓ | Eimer | Dach
OPTIONEN_EN: Water ✓ | Bucket | Roof
TIPP_1: Schaut hinein.
TIPP_1_EN: Look inside.
TIPP_2: Es ist nass.
TIPP_2_EN: It is wet.
AUFLOESUNG: Er war immer trocken.
AUFLOESUNG_EN: It was always dry.
QUALITAET: 3
''';

const String _standard = '''

STUFE STANDARD:
FORMAT: F8
TYP: zahl
FRAGE: Wie tief ist er in Metern?
FRAGE_EN: How deep is it in metres?
ANTWORT: 41.000
ANTWORT_EN: 41,000
AKZEPTIERT: 41000
AKZEPTIERT_EN: 41000
TOLERANZ: 15 %
AUFLOESUNG: Tief.
AUFLOESUNG_EN: Deep.
QUALITAET: 2
''';

const String _expert = '''

STUFE KENNER:
FORMAT: F10
TYP: wort
FRAGE: Wer baute ihn?
FRAGE_EN: Who built it?
ANTWORT: Meister Müller
ANTWORT_EN: Master Müller
AKZEPTIERT: Müller | Meister Müller
AKZEPTIERT_EN: Muller | Müller
AUFLOESUNG: Sein Name steht am Rand.
AUFLOESUNG_EN: His name is on the rim.
''';

const String _evidence = '''

BELEGE:
- Satz 1: „Der Brunnen blieb trocken.“
  - C1 / S01 https://example.org/brunnen_(Stadt) „Zitat eins“
  - C2 / S02 https://example.com/müller „Zitat zwei“
  - C2 / S01 https://example.org/brunnen_(Stadt) „Zitat drei“
''';

const String _full = '$_head$_easy$_standard$_expert$_evidence';

final String _noHook = _full.replaceAll(
  RegExp(r'^HOOK(_EN)?:.*\n', multiLine: true),
  '',
);

const Map<String, SourceInfo> _index = <String, SourceInfo>{
  'https://example.org/brunnen_(Stadt)': SourceInfo(
    'Der Brunnen',
    'example.org',
    '2026-10-23',
  ),
};

PipelineFact _read(
  String text, {
  String slug = 'probebrunnen',
  bool approved = false,
}) => readPipelineFact(slug, text, sources: _index, batchApproved: approved);

/// Ein Entwurfsspeicher mit dem Verhalten der Verträge, soweit das Werkzeug
/// sich darauf verlässt.
class _Server {
  String actor = 'konto-a';
  int _next = 100;
  final Map<int, Map<String, Object?>> facts = <int, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> puzzles =
      <String, Map<String, Object?>>{};
  final Map<String, Object?> _receipts = <String, Object?>{};
  final List<String> writes = <String>[];

  Future<Object?> call(String name, Map<String, Object?> args) async {
    final Object? operation = args['p_operation'];
    final String receipt = '$actor/$operation';
    if (operation != null && _receipts.containsKey(receipt)) {
      return _receipts[receipt];
    }
    final Object? answer = switch (name) {
      'save_editor_fact_draft' => _saveFact(args),
      'get_editor_fact_draft' => _getFact(args['p_id']! as int),
      'save_editor_puzzle_draft' => _savePuzzle(args),
      'get_editor_puzzle_draft' => _getPuzzle(args['p_id']! as String),
      'publish_fact' => _publishFact(args),
      'publish_puzzle' => _publishPuzzle(args),
      _ => throw StateError(name),
    };
    if (operation != null) {
      _receipts[receipt] = answer;
      writes.add(name);
    }
    return answer;
  }

  Object? _saveFact(Map<String, Object?> args) {
    final Map<String, Object?> payload =
        args['p_payload']! as Map<String, Object?>;
    final Object? id = args['p_id'];
    final String external =
        (payload['external_ref']! as Map<String, Object?>)['external_id']!
            as String;
    for (final MapEntry<int, Map<String, Object?>> f in facts.entries) {
      if (f.value['external'] == external && f.key != id) {
        throw RpcError('23505', 'external id already linked', '${f.key}');
      }
    }
    if ((payload['latitude']! as num) > 90) {
      throw const RpcError('22023', 'invalid coordinates or quality');
    }
    if (id == null) {
      facts[++_next] = <String, Object?>{
        'external': external,
        'author': actor,
        'version': 1,
        'status': 'draft',
        'payload': payload,
      };
      return <String, Object?>{
        'entity_version': 1,
        'data': <String, Object?>{'fact_id': _next},
      };
    }
    final Map<String, Object?> f = facts[id]!;
    if (f['version'] != args['p_expected_version'] || f['status'] != 'draft') {
      throw const RpcError('40001', 'conflict');
    }
    f['payload'] = payload;
    f['version'] = (f['version']! as int) + 1;
    return <String, Object?>{
      'entity_version': f['version'],
      'data': <String, Object?>{'fact_id': id},
    };
  }

  Object? _getFact(int id) {
    final Map<String, Object?> f = facts[id]!;
    if (f['status'] != 'draft') {
      throw const RpcError('42501', 'not accessible');
    }
    final Map<String, Object?> p =
        jsonDecode(jsonEncode(f['payload'])) as Map<String, Object?>;
    return <String, Object?>{
      'fact': <String, Object?>{
        'author_id': f['author'],
        'version': f['version'],
        'city_id': p['city_id'],
        'category_id': p['category_id'],
        'quality_score': p['quality_score'],
        'location': <String, Object?>{
          'type': 'Point',
          'coordinates': <Object?>[p['longitude'], p['latitude']],
        },
      },
      'texts': p['texts'],
      'sources': p['sources'],
    };
  }

  Object? _savePuzzle(Map<String, Object?> args) {
    final String id = args['p_id'] as String? ?? 'raetsel-${++_next}';
    final Map<String, Object?> p = puzzles.putIfAbsent(
      id,
      () => <String, Object?>{'version': 0, 'fact': args['p_fact_id']},
    );
    if (p['version'] != args['p_expected_version']) {
      throw const RpcError('40001', 'conflict');
    }
    p['version'] = (p['version']! as int) + 1;
    p['payload'] = args['p_payload'];
    return <String, Object?>{
      'entity_version': p['version'],
      'data': <String, Object?>{'puzzle_id': id, 'puzzle_version_id': 'v-$id'},
    };
  }

  Object? _getPuzzle(String id) {
    final Map<String, Object?> p = puzzles[id]!;
    if (p['published'] == true) {
      throw const RpcError('42501', 'not accessible');
    }
    final Map<String, Object?> payload =
        jsonDecode(jsonEncode(p['payload'])) as Map<String, Object?>;
    return <String, Object?>{
      'puzzle': <String, Object?>{'version': p['version']},
      'version': <String, Object?>{'id': 'v-$id', ...payload},
      'texts': payload['texts'],
    };
  }

  Object? _publishFact(Map<String, Object?> args) {
    final Map<String, Object?> f = facts[args['p_id']]!;
    if (f['version'] != args['p_expected_version']) {
      throw const RpcError('40001', 'conflict');
    }
    f['status'] = 'published';
    f['reason'] = args['p_reason'];
    return <String, Object?>{'entity_version': 9};
  }

  Object? _publishPuzzle(Map<String, Object?> args) {
    puzzles[args['p_id']]!['published'] = true;
    return <String, Object?>{'entity_version': 9};
  }

  String statusOf(int id) {
    final Map<String, Object?> p =
        facts[id]!['payload']! as Map<String, Object?>;
    return <Object?>{
      for (final Object? t in p['texts']! as List<Object?>)
        (t! as Map<String, Object?>)['translation_status'],
    }.join(',');
  }
}

String _token(Map<String, Object?> claims) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', '')}.y';

void main() {
  group('Fakt', () {
    test('jedes Feld landet im Entwurfsvertrag', () {
      final PipelineFact fact = _read(_full);
      expect(fact.problems, isEmpty);
      expect(fact.citySlug, 'muenchen');
      expect(fact.payload('stadt-id'), <String, Object?>{
        'payload_version': 1,
        'city_id': 'stadt-id',
        'category_id': 'dark',
        'latitude': 48.13603,
        'longitude': 11.57396,
        'quality_score': 2,
        'texts': <Object?>[
          <String, Object?>{
            'language_code': 'de',
            'title': 'Der Brunnen ohne Wasser',
            'hook': 'Warum blieb er trocken?',
            'body': 'Der Brunnen blieb trocken. Niemand weiß, warum.',
            'place': 'Probebrunnen',
            'source_display':
                'Probearchiv (example.org); Müllers Heft (example.com)',
            'translation_status': 'draft',
          },
          <String, Object?>{
            'language_code': 'en',
            'title': 'The Well Without Water',
            'hook': 'Why did it stay dry?',
            'body': 'The well stayed dry. Nobody knows why.',
            'place': 'Probebrunnen',
            'source_display':
                "Sample archive (example.org); Müller's notebook (example.com)",
            'translation_status': 'draft',
          },
        ],
        'sources': <Object?>[
          <String, Object?>{
            'position': 1,
            'citation': 'Der Brunnen (example.org)',
            'url': 'https://example.org/brunnen_(Stadt)',
            'accessed_on': '2026-10-23',
          },
          <String, Object?>{
            'position': 2,
            'citation': 'example.com',
            'url': 'https://example.com/m%C3%BCller',
          },
        ],
        'external_ref': <String, Object?>{
          'source_system': 'fact_pipeline',
          'external_id': 'muenchen/probebrunnen',
        },
      });
    });

    test('jede Kategorie der Pipeline hat ein Zuhause', () {
      // Die zwölf aus agent_pipeline/kategorien.json.
      const Set<String> pipeline = <String>{
        'Geschichte',
        'Dunkle Seiten',
        'Legenden & Mythen',
        'Menschen',
        'Kurioses',
        'Essen & Trinken',
        'Bauwerke & Stadtbild',
        'Kunst, Musik & Literatur',
        'Glaube & Kirchen',
        'Natur & Wasser',
        'Wissen & Erfindungen',
        'Stadt heute',
      };
      expect(pipelineCategories.keys.toSet(), pipeline);
      expect(pipelineCategories['Stadt heute'], 'heute');
      expect(pipelineCategories['Wissen & Erfindungen'], 'hist');
    });

    test('eine Kategorie ohne Zuhause wird nicht geraten', () {
      final PipelineFact fact = _read(
        _full.replaceFirst('KATEGORIE: Dunkle Seiten', 'KATEGORIE: Sport'),
      );
      expect(fact.problems.single, contains('Sport'));
    });

    test('Hook: 1 bis 60 Zeichen und in beiden Sprachen', () {
      PipelineFact withHook(String german) => _read(
        _full.replaceFirst('HOOK: Warum blieb er trocken?', 'HOOK: $german'),
      );
      // Gezählt wird wie im Vertrag: Zeichen, nicht UTF-16-Einheiten.
      for (final String fine in <String>['x', 'ü' * 60, '😀' * 60]) {
        expect(withHook(fine).problems, isEmpty, reason: fine);
      }
      expect(withHook('x' * 61).problems.single, contains('HOOK'));
      expect(withHook('   ').problems.single, contains('HOOK'));
      expect(
        _read(
          _full.replaceFirst('Why did it stay dry?', 'y' * 61),
        ).problems.single,
        contains('HOOK_EN'),
      );
      expect(
        _read(
          _full.replaceFirst('HOOK_EN: Why did it stay dry?\n', ''),
        ).problems.single,
        contains('nur in einer Sprache'),
      );
      expect(
        _read(
          _full.replaceFirst('HOOK_EN:', 'HOOK: Zwei\nHOOK_EN:'),
        ).problems.single,
        contains('zweimal'),
      );
    });

    test('ohne Hook ist es eine Warnung, kein Hindernis', () {
      expect(_read(_full).warnings, isEmpty);
      final PipelineFact fact = _read(_noHook);
      expect(fact.problems, isEmpty);
      expect(fact.warnings.single, contains('HOOK'));
      expect(jsonEncode(fact.payload('stadt')), isNot(contains('hook')));
    });

    test('fehlende und doppelte Felder halten den Fakt an', () {
      for (final String key in <String>[
        'TITEL_EN',
        'FAKT',
        'ORT',
        'QUELLE_EN',
        'KOORDINATEN',
        'QUALITY',
      ]) {
        final PipelineFact fact = _read(
          _full.replaceFirst(RegExp('^$key: .*\n', multiLine: true), ''),
        );
        expect(fact.problems.join(), contains(key), reason: key);
      }
      expect(
        _read(_full.replaceFirst('ORT:', 'TITEL: Zwei\nORT:')).problems.single,
        contains('TITEL'),
      );
      expect(
        _read(_full.replaceFirst('QUALITY: 2', 'QUALITY: 5')).problems.single,
        contains('QUALITY'),
      );
      expect(
        _read(_full.split('BELEGE:').first).problems.single,
        contains('BELEGE'),
      );
    });
  });

  group('Rätsel', () {
    test('Auswahl: gemischt, in beiden Sprachen gleich, Kennung verrät '
        'nichts', () {
      final PipelinePuzzle puzzle = _read(_full).puzzles.first;
      final Map<String, Object?> payload = puzzle.payload;
      expect(payload['presentation_type'], 'mcq');
      expect(payload['evaluation_type'], 'choice');
      expect(payload['difficulty'], 'leicht');
      expect(payload['quality'], 3);
      final List<Map<String, Object?>> texts =
          (payload['texts']! as List<Object?>).cast<Map<String, Object?>>();
      final List<String> correct = <String>[];
      for (final Map<String, Object?> text in texts) {
        final List<Map<String, Object?>> choices =
            (text['choices']! as List<Object?>).cast<Map<String, Object?>>();
        expect(choices.map((Map<String, Object?> c) => c['id']), <String>[
          'a',
          'b',
          'c',
        ]);
        expect(choices.map((Map<String, Object?> c) => c['position']), <int>[
          1,
          2,
          3,
        ]);
        final Map<String, Object?> solution =
            text['solution']! as Map<String, Object?>;
        correct.add(solution['correct_choice_id']! as String);
        expect(
          choices.singleWhere(
            (Map<String, Object?> c) => c['id'] == correct.last,
          )['label'],
          text['language_code'] == 'de' ? 'Wasser' : 'Water',
        );
        expect(text['hints'], hasLength(2));
      }
      expect(correct.toSet(), hasLength(1));
      expect(jsonEncode(payload), isNot(contains('✓')));
      expect(
        jsonEncode(_read(_full).puzzles.first.payload),
        jsonEncode(payload),
      );
    });

    test('die richtige Antwort steht nicht immer an derselben Stelle', () {
      final Map<Object?, int> places = <Object?, int>{};
      for (int i = 0; i < 90; i++) {
        final Map<String, Object?> payload = _read(
          _full,
          slug: 'fakt-$i',
        ).puzzles.first.payload;
        final Map<String, Object?> text =
            (payload['texts']! as List<Object?>).first! as Map<String, Object?>;
        final Object? id =
            (text['solution']! as Map<String, Object?>)['correct_choice_id'];
        places[id] = (places[id] ?? 0) + 1;
      }
      expect(places.keys.toSet(), <String>{'a', 'b', 'c'});
      expect(places.values.every((int n) => n > 15), isTrue, reason: '$places');
    });

    test('Zahl: Tausenderpunkt, Prozent wird zur festen Spanne', () {
      final Map<String, Object?> payload = _read(_full).puzzles[1].payload;
      expect(payload['evaluation_type'], 'number');
      expect(payload['difficulty'], 'mittel');
      for (final Object? text in payload['texts']! as List<Object?>) {
        final Map<String, Object?> solution =
            (text! as Map<String, Object?>)['solution']!
                as Map<String, Object?>;
        expect(solution['expected_number'], 41000);
        expect(solution['tolerance'], 6150);
      }
    });

    test('gezählt wird mit ganzen Zahlen', () {
      final Map<String, Object?> payload = _read(
        _full
            .replaceFirst('FORMAT: F8', 'FORMAT: F9')
            .replaceFirst('TOLERANZ: 15 %', 'TOLERANZ: 1'),
      ).puzzles[1].payload;
      expect(payload['presentation_type'], 'zaehlen');
      expect(payload['evaluation_type'], 'count');
      expect(jsonEncode(payload), contains('"tolerance":1'));
    });

    test('Wort: alle Schreibweisen je Sprache, ohne Doppelte', () {
      final List<Object?> texts =
          _read(_full).puzzles[2].payload['texts']! as List<Object?>;
      Object? accepted(int i) =>
          ((texts[i]! as Map<String, Object?>)['solution']!
              as Map<String, Object?>)['accepted_texts'];
      expect(accepted(0), <String>['Meister Müller', 'Müller']);
      expect(accepted(1), <String>['Master Müller', 'Muller', 'Müller']);
    });

    test('was kein Zuhause hat, wird genannt und nicht verschluckt', () {
      final PipelineFact fact = _read(
        '$_head'
        '${_easy.replaceFirst('QUALITAET', 'FOTO_URL: https://example.org/x.jpg\nQUALITAET')}'
        '${_standard.replaceFirst('TYP: zahl', 'TYP: hotspot')}'
        '${_standard.replaceFirst('STUFE STANDARD', 'STUFE STANDARD_B')}'
        '\nSTUFE KENNER: null (entfällt)\n'
        '$_evidence',
      );
      expect(fact.problems, isEmpty);
      expect(fact.puzzles, isEmpty);
      expect(fact.skipped, hasLength(3));
      expect(fact.skipped.join('\n'), contains('LEICHT: braucht ein Foto'));
      expect(fact.skipped.join('\n'), contains('STANDARD: Typ hotspot'));
      expect(fact.skipped.join('\n'), contains('STANDARD_B'));
    });

    test('ungleiche Sprachen halten das Rätsel auf', () {
      for (final (String from, String to) in <(String, String)>[
        ('Water ✓ | Bucket', 'Water | Bucket ✓'),
        ('Water ✓ | Bucket | Roof', 'Water ✓ | Bucket'),
        ('FRAGE_EN: What is the well missing?\n', ''),
        ('TIPP_2_EN: It is wet.\n', ''),
        ('AUFLOESUNG_EN: It was always dry.\n', ''),
      ]) {
        final PipelineFact fact = _read(_full.replaceFirst(from, to));
        expect(fact.puzzles, hasLength(2), reason: from);
        expect(fact.skipped.single, startsWith('LEICHT'), reason: from);
      }
    });
  });

  group('Ziel und Sitzung', () {
    test('ohne Angabe eines Projekts nur dieser Rechner', () {
      for (final String local in <String>[
        'http://127.0.0.1:54321',
        'http://localhost:54321/',
        'http://[::1]:54321',
      ]) {
        expect(requireTarget(local, null).port, 54321);
      }
      for (final String? other in <String?>[
        null,
        '',
        'https://$_ref.supabase.co',
        'http://127.0.0.1.example.org',
        'http://localhost.example.org',
        'http://127.0.0.1@example.org',
        'http://nutzer@127.0.0.1:54321',
        'ftp://localhost',
      ]) {
        expect(
          () => requireTarget(other, null),
          throwsA(isA<ImportRefused>()),
          reason: '$other',
        );
      }
    });

    test('ein genanntes Projekt muss genau das Ziel sein', () {
      expect(
        requireTarget('https://$_ref.supabase.co', _ref).host,
        contains(_ref),
      );
      for (final (String url, String project) in <(String, String)>[
        ('https://$_ref.supabase.co', 'zzzzzzzzzzzzzzzzzzzz'),
        ('http://$_ref.supabase.co', _ref),
        ('https://$_ref.supabase.co.example.org', _ref),
        ('https://example.org', _ref),
        ('https://$_ref.supabase.co:8443', _ref),
        ('http://127.0.0.1:54321', _ref),
        ('https://.supabase.co', ''),
      ]) {
        expect(
          () => requireTarget(url, project),
          throwsA(isA<ImportRefused>()),
          reason: url,
        );
      }
    });

    test('nur die Sitzung eines angemeldeten Kontos, nie service_role', () {
      const String key = 'sb_publishable_probe';
      expect(
        requireSession(
          _token(<String, Object?>{'role': 'authenticated', 'sub': 'konto-a'}),
          key,
        ),
        'konto-a',
      );
      final String good = _token(<String, Object?>{
        'role': 'authenticated',
        'sub': 'k',
      });
      for (final (String? token, String? apiKey) in <(String?, String?)>[
        (null, key),
        (good, null),
        ('kein-token', key),
        (_token(<String, Object?>{'role': 'service_role', 'sub': 'k'}), key),
        (_token(<String, Object?>{'role': 'anon'}), key),
        (
          _token(<String, Object?>{
            'role': 'authenticated',
            'sub': 'k',
            'is_anonymous': true,
          }),
          key,
        ),
        (good, 'sb_secret_probe'),
        (good, _token(<String, Object?>{'role': 'service_role'})),
      ]) {
        expect(
          () => requireSession(token, apiKey),
          throwsA(
            isA<ImportRefused>().having(
              (ImportRefused e) => e.message,
              'ohne den Wert',
              isNot(contains(token ?? '#')),
            ),
          ),
        );
      }
    });
  });

  group('Anlegen', () {
    test('ein zweiter Lauf ändert nichts', () async {
      final _Server server = _Server();
      final PipelineFact fact = _read(_full);
      final FactImporter importer = FactImporter(server.call, 'konto-a');
      await importer.saveDrafts(fact, 'stadt');
      expect(server.facts, hasLength(1));
      expect(server.puzzles, hasLength(3));
      expect(server.statusOf(server.facts.keys.single), 'draft');
      final int writes = server.writes.length;

      await importer.saveDrafts(fact, 'stadt');
      expect(server.facts, hasLength(1));
      expect(server.puzzles, hasLength(3));
      expect(server.writes, hasLength(writes));
    });

    test(
      'ein geänderter Fakt wird derselbe Entwurf in neuer Fassung',
      () async {
        final _Server server = _Server();
        final FactImporter importer = FactImporter(server.call, 'konto-a');
        await importer.saveDrafts(_read(_full), 'stadt');
        final int writes = server.writes.length;
        await importer.saveDrafts(
          _read(
            _full
                .replaceFirst('Niemand weiß, warum.', 'Bis heute.')
                .replaceFirst('TIPP_1: Schaut hinein.', 'TIPP_1: Schaut tief.'),
          ),
          'stadt',
        );
        expect(server.facts, hasLength(1));
        expect(server.puzzles, hasLength(3));
        expect(server.writes.skip(writes), <String>[
          'save_editor_fact_draft',
          'save_editor_puzzle_draft',
        ]);
        expect(
          jsonEncode(server.facts.values.single['payload']),
          contains('Bis heute.'),
        );
      },
    );

    test('ein Abbruch nach dem leeren Rätsel wird beim nächsten Lauf '
        'geheilt', () async {
      final _Server server = _Server();
      int puzzleWrites = 0;
      Future<Object?> broken(String name, Map<String, Object?> args) {
        if (name == 'save_editor_puzzle_draft' && ++puzzleWrites == 2) {
          throw const SocketException('weg');
        }
        return server.call(name, args);
      }

      await expectLater(
        FactImporter(broken, 'konto-a').saveDrafts(_read(_full), 'stadt'),
        throwsA(isA<SocketException>()),
      );
      await FactImporter(
        server.call,
        'konto-a',
      ).saveDrafts(_read(_full), 'stadt');
      expect(server.puzzles, hasLength(3));
      expect(
        server.puzzles.values.every(
          (Map<String, Object?> p) =>
              ((p['payload']! as Map<String, Object?>)['texts']!
                      as List<Object?>)
                  .length ==
              2,
        ),
        isTrue,
      );
    });

    test('den Entwurf eines anderen Kontos fasst es nicht an', () async {
      final _Server server = _Server();
      await FactImporter(
        server.call,
        'konto-a',
      ).saveDrafts(_read(_full), 'stadt');
      server.actor = 'konto-b';
      await expectLater(
        FactImporter(server.call, 'konto-b').saveDrafts(_read(_full), 'stadt'),
        throwsA(isA<ImportRefused>()),
      );
      expect(server.puzzles, hasLength(3));
    });
  });

  group('Freigeben', () {
    Future<_Server> imported(PipelineFact fact) async {
      final _Server server = _Server();
      await FactImporter(server.call, 'konto-a').saveDrafts(fact, 'stadt');
      return server;
    }

    test('ohne FREIGABE.md im Batch geht nichts', () async {
      final PipelineFact fact = _read(_full);
      final _Server server = await imported(fact);
      await expectLater(
        FactImporter(server.call, 'konto-a').approve(fact, 'stadt', 'Grund'),
        throwsA(isA<ImportRefused>()),
      );
      expect(server.facts.values.single['status'], 'draft');
    });

    test(
      'der Fakt wird sichtbar, sein Rätsel wartet auf die Begehung',
      () async {
        final PipelineFact fact = _read(_full, approved: true);
        final _Server server = await imported(fact);
        final FactImporter importer = FactImporter(server.call, 'konto-a');
        await importer.approve(fact, 'stadt', 'Abnahme');
        expect(server.facts.values.single['status'], 'published');
        expect(server.facts.values.single['reason'], 'Abnahme');
        expect(server.statusOf(server.facts.keys.single), 'approved');
        expect(server.writes, isNot(contains('publish_puzzle')));

        // Nach der Begehung derselbe Aufruf mit der neuen Datei.
        final PipelineFact checked = _read(
          _full.replaceFirst(
            'GEPRUEFT: offen',
            'GEPRUEFT: 2026-12-30 GPS 6 m Probe',
          ),
          approved: true,
        );
        await importer.approve(checked, 'stadt', 'Begehung');
        expect(
          server.writes.where((String w) => w == 'publish_puzzle'),
          hasLength(3),
        );
        final int writes = server.writes.length;
        await importer.approve(checked, 'stadt', 'Begehung');
        expect(server.writes, hasLength(writes));
      },
    );

    test('ohne Hook nur mit ausdrücklichem Schalter', () async {
      final PipelineFact fact = _read(_noHook, approved: true);
      final _Server server = await imported(fact);
      final FactImporter importer = FactImporter(server.call, 'konto-a');
      await expectLater(
        importer.approve(fact, 'stadt', 'Abnahme'),
        throwsA(
          isA<ImportRefused>().having(
            (ImportRefused e) => e.message,
            'nennt den Schalter',
            contains('--ohne-hook'),
          ),
        ),
      );
      expect(server.facts.values.single['status'], 'draft');
      await importer.approve(fact, 'stadt', 'Abnahme', withoutHook: true);
      expect(server.facts.values.single['status'], 'published');
      // Ist der Fakt erschienen, hält der fehlende Hook seine Rätsel nicht auf.
      await importer.approve(fact, 'stadt', 'Begehung', withoutSiteCheck: true);
      expect(server.writes, contains('publish_puzzle'));
    });

    test('ein nachgereichter Hook zieht den Entwurf nach', () async {
      final _Server server = await imported(_read(_noHook));
      final List<String> log = await FactImporter(
        server.call,
        'konto-a',
      ).saveDrafts(_read(_full), 'stadt');
      expect(log.first, contains('nachgezogen'));
      expect(
        jsonEncode(server.facts.values.single['payload']),
        contains('Why did it stay dry?'),
      );
    });

    test('ohne Begehung nur mit ausdrücklichem Schalter', () async {
      final PipelineFact fact = _read(_full, approved: true);
      final _Server server = await imported(fact);
      await FactImporter(
        server.call,
        'konto-a',
      ).approve(fact, 'stadt', 'Abnahme', withoutSiteCheck: true);
      expect(
        server.writes.where((String w) => w == 'publish_puzzle'),
        hasLength(3),
      );
    });

    test(
      'was nicht der Datei gleicht oder fehlt, wird nicht freigegeben',
      () async {
        final PipelineFact fact = _read(_full, approved: true);
        final _Server server = await imported(fact);
        final FactImporter importer = FactImporter(server.call, 'konto-a');
        for (final PipelineFact other in <PipelineFact>[
          _read(_full.replaceFirst('blieb', 'war'), approved: true),
          _read(_full.replaceFirst('Look inside.', 'Look.'), approved: true),
          _read(_full, slug: 'nie-angelegt', approved: true),
        ]) {
          await expectLater(
            importer.approve(other, 'stadt', 'Grund', withoutSiteCheck: true),
            throwsA(isA<ImportRefused>()),
          );
        }
        expect(server.facts, hasLength(1));
        expect(server.facts.values.single['status'], 'draft');
      },
    );
  });

  group('Befehl', () {
    late Directory run;
    setUp(() {
      run = Directory.systemTemp.createTempSync('fact_import');
      final Directory batch = Directory('${run.path}/batch1/probebrunnen')
        ..createSync(recursive: true);
      File('${batch.path}/14_final.md').writeAsStringSync(_full);
      File('${run.path}/batch1/00_batch.json').writeAsStringSync(
        '{"stadt":"München","fakten":[{"slug":"probebrunnen"},{"slug":"noch-nicht-fertig"}]}',
      );
      Directory('${run.path}/batch1/verworfen').createSync();
      File('${run.path}/batch1/verworfen/14_final.md').writeAsStringSync(_full);
    });
    tearDown(() => run.deleteSync(recursive: true));

    test('fertig ist, was im Batch steht und eine Endfassung hat', () {
      expect(readRun(run.path).map((PipelineFact f) => f.slug), <String>[
        'probebrunnen',
      ]);
      expect(readRun('${run.path}/batch1'), hasLength(1));
      expect(
        () => readRun('${run.path}/batch1/verworfen'),
        throwsA(isA<ImportRefused>()),
      );
    });

    test('ohne --schreiben fragt niemand nach Ziel oder Sitzung', () async {
      final StringBuffer out = StringBuffer();
      expect(
        await runImport(<String>[run.path], const <String, String>{}, out),
        0,
      );
      expect(out.toString(), contains('probebrunnen'));
      expect(out.toString(), contains('Trockenlauf'));
      expect(out.toString(), isNot(contains('WARNUNG')));

      File(
        '${run.path}/batch1/probebrunnen/14_final.md',
      ).writeAsStringSync(_noHook);
      final StringBuffer warned = StringBuffer();
      expect(
        await runImport(<String>[run.path], const <String, String>{}, warned),
        0,
      );
      expect(warned.toString(), contains('WARNUNG: HOOK'));
      expect(warned.toString(), contains('1 ohne Hook'));
    });

    test('ein falsches Ziel endet vor der ersten Anfrage, ohne Geheimnis im '
        'Text', () async {
      final StringBuffer out = StringBuffer();
      final String token = _token(<String, Object?>{
        'role': 'authenticated',
        'sub': 'k',
      });
      expect(
        await runImport(
          <String>[run.path, '--schreiben'],
          <String, String>{
            'FACT_SUPABASE_URL': 'https://$_ref.supabase.co',
            'FACT_SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_probe',
            'FACT_EDITOR_TOKEN': token,
          },
          out,
        ),
        1,
      );
      expect(out.toString(), contains('--projekt'));
      expect(out.toString(), isNot(contains(token)));
    });

    test('Freigeben braucht Namen und einen Grund', () async {
      for (final List<String> arguments in <List<String>>[
        <String>[run.path, '--freigeben'],
        <String>[run.path, '--freigeben', '--nur', 'probebrunnen'],
        <String>[run.path, '--freigeben', '--grund', 'x'],
        <String>[run.path, '--nur', 'gibt-es-nicht'],
        <String>[run.path, '--unbekannt'],
        <String>[],
      ]) {
        final StringBuffer out = StringBuffer();
        expect(
          await runImport(arguments, const <String, String>{}, out),
          1,
          reason: '$arguments',
        );
        expect(out.toString(), contains('Abbruch'));
      }
    });
  });

  test('der Punkt kommt auch als EWKB an', () {
    // SRID=4326;POINT(11.5755 48.1374), little endian.
    expect(pointOf('0101000020E61000002DB29DEFA7262740363CBD5296114840'), (
      48.1374,
      11.5755,
    ));
  });
}
