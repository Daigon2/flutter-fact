// Übersetzt die Fakten aus dem Backup der alten PWA-Datenbank in Dairens
// Schema und schreibt daraus einen Seed für die lokale Datenbank.
//
// Aufruf:
//   dart run tool/import_legacy_facts.dart --backup <datei.sql|.gz>
//       [--out supabase/seed.local.sql] [--cities MUC,GOE] [--limit 10]
//       [--puzzles-en tool/seed_puzzles_en.json]
//
// Gelesen wird nur der COPY-Block von `public.facts`. Nutzerkonten, Sitzungen
// und alles andere im Backup bleiben unberührt. Der volle Seed ist
// gitignored; ins Repository kommt nur `supabase/seed.sql`, ein kleiner
// Ausschnitt (zwei Städte, je zehn Fakten).
//
// Was bewusst wegfällt, weil Dairens Schema es noch nicht hergibt:
// Foto-Rätsel (keine Medien-Finalisierung), Kombi-Rätsel (Auswertung nicht
// aktiviert), Bilder und Stationshinweise. Englisch wird nur freigegeben, wenn
// es Titel und Text hat und der deutsche Text keinen Zusatzabsatz hat; sonst
// bliebe ein Feld leer, und `validate_fact` lehnt die Veröffentlichung ab.
//
// Deutsch und Englisch sind Grundsprachen (E8, Migration 018): was es nicht in
// beiden gibt, kommt als Entwurf in die Datenbank. Im Altbestand ist kein
// einziges Rätsel übersetzt. Damit lokal trotzdem welche spielbar sind, liegt
// für den kleinen Seed eine Testübersetzung in `seed_puzzles_en.json`. Die
// Redaktion hat sie nicht freigegeben.
import 'dart:convert';
import 'dart:io';

/// Eine Stadt aus dem Kürzel der alten Fakt-Nummer (`MUC_033`).
class LegacyCity {
  const LegacyCity(
    this.slug,
    this.nameDe,
    this.nameEn,
    this.countryCode,
    this.timezone,
  );

  final String slug;
  final String nameDe;
  final String nameEn;
  final String countryCode;
  final String timezone;
}

/// Die Städte, die im Backup vom 10.11.2026 vorkommen.
const Map<String, LegacyCity> legacyCities = <String, LegacyCity>{
  'MUC': LegacyCity('muenchen', 'München', 'Munich', 'DE', 'Europe/Berlin'),
  'REG': LegacyCity(
    'regensburg',
    'Regensburg',
    'Regensburg',
    'DE',
    'Europe/Berlin',
  ),
  'WEI': LegacyCity('weimar', 'Weimar', 'Weimar', 'DE', 'Europe/Berlin'),
  'BOL': LegacyCity('bologna', 'Bologna', 'Bologna', 'IT', 'Europe/Rome'),
  'ROM': LegacyCity('rom', 'Rom', 'Rome', 'IT', 'Europe/Rome'),
  'GOE': LegacyCity(
    'goettingen',
    'Göttingen',
    'Göttingen',
    'DE',
    'Europe/Berlin',
  ),
  'PIR': LegacyCity('piran', 'Piran', 'Piran', 'SI', 'Europe/Ljubljana'),
  'PAU': LegacyCity('passau', 'Passau', 'Passau', 'DE', 'Europe/Berlin'),
  'NBG': LegacyCity(
    'nuernberg',
    'Nürnberg',
    'Nuremberg',
    'DE',
    'Europe/Berlin',
  ),
};

/// Eine Kategorie in Dairens Schema. Die IDs sind die Kapitelschlüssel der
/// App (`FactCategory`). Die Labels liest die App nur noch als Rückfall für
/// eine Kategorie, die sie nicht kennt.
class LegacyCategory {
  const LegacyCategory(this.sortOrder, this.labelDe, this.labelEn);

  final int sortOrder;
  final String labelDe;
  final String labelEn;
}

const Map<String, LegacyCategory> legacyCategories = <String, LegacyCategory>{
  'hist': LegacyCategory(1, 'Geschichte', 'History'),
  'arch': LegacyCategory(2, 'Architektur', 'Architecture'),
  'pers': LegacyCategory(3, 'Persönlichkeiten', 'Historical Figures'),
  'kult': LegacyCategory(4, 'Kultur', 'Culture'),
  'myth': LegacyCategory(5, 'Mythen & Legenden', 'Myths & Legends'),
  'fun': LegacyCategory(6, 'Fun-Fact', 'Fun Fact'),
  'geo': LegacyCategory(7, 'Geografie & Natur', 'Geography & Nature'),
  'kirche': LegacyCategory(8, 'Kirche & Glaube', 'Church & Faith'),
  'dark': LegacyCategory(9, 'Dunkel & Kriminell', 'Dark & Criminal'),
  'kul': LegacyCategory(10, 'Kulinarisch', 'Food & Drink'),
};

/// Liest einen `COPY <table> (...) FROM stdin;`-Block aus einem pg_dump.
List<Map<String, String?>> parseCopyBlock(String dump, String table) {
  final String marker = 'COPY $table (';
  final int start = dump.indexOf(marker);
  if (start < 0) {
    throw FormatException('Kein COPY-Block für $table gefunden.');
  }
  final int headerEnd = dump.indexOf('\n', start);
  final List<String> columns = dump
      .substring(start + marker.length, dump.indexOf(')', start))
      .split(',')
      .map((String c) => c.trim())
      .toList();
  final List<Map<String, String?>> rows = <Map<String, String?>>[];
  for (final String line in dump.substring(headerEnd + 1).split('\n')) {
    if (line == r'\.') {
      break;
    }
    final List<String> cells = line.split('\t');
    rows.add(<String, String?>{
      for (int i = 0; i < columns.length; i++)
        columns[i]: i < cells.length ? _unescapeCopy(cells[i]) : null,
    });
  }
  return rows;
}

String? _unescapeCopy(String value) {
  if (value == r'\N') {
    return null;
  }
  return value.replaceAllMapped(RegExp(r'\\(.)'), (Match m) {
    switch (m[1]) {
      case 'n':
        return '\n';
      case 't':
        return '\t';
      case 'r':
        return '\r';
      default:
        return m[1]!;
    }
  });
}

String? _cityCodeOf(String? nr) =>
    nr == null ? null : RegExp(r'^([A-Z]+)').firstMatch(nr)?.group(1);

LegacyCity? cityOfNr(String? nr) => legacyCities[_cityCodeOf(nr)];

/// Ordnet ein Altlabel einer Kategorie zu. Die Reihenfolge zählt, weil nach
/// dem Wortanfang gesucht wird. Unbekanntes wird Geschichte.
String categoryIdOf(String? label) {
  final String key = (label ?? '').toLowerCase();
  const List<(String, String)> prefixes = <(String, String)>[
    ('historical figures', 'pers'),
    ('hist', 'hist'),
    ('gesch', 'hist'),
    ('arch', 'arch'),
    ('myth', 'myth'),
    ('fun', 'fun'),
    ('geo', 'geo'),
    ('natur', 'geo'),
    ('kulinar', 'kul'),
    ('kultur', 'kult'),
    ('kunst', 'kult'),
    ('persön', 'pers'),
    ('dunkel', 'dark'),
    ('kirche', 'kirche'),
  ];
  for (final (String prefix, String id) in prefixes) {
    if (key.startsWith(prefix)) {
      return id;
    }
  }
  return 'hist';
}

List<String> splitSources(String? quelle) => (quelle ?? '')
    .split(';')
    .map((String s) => s.trim())
    .where((String s) => s.isNotEmpty)
    .toList();

List<String> parseHeroColors(String? hero) {
  if (hero == null) {
    return const <String>[];
  }
  final String inner = hero.replaceAll(RegExp(r'^\{|\}$'), '').trim();
  if (inner.isEmpty) {
    return const <String>[];
  }
  return inner.split(',').map((String s) => s.trim()).take(8).toList();
}

/// Ein Rätsel, wie es in `app.puzzle_versions` und die Kindtabellen geht.
class PuzzlePlan {
  const PuzzlePlan({
    required this.presentationType,
    required this.evaluationType,
    required this.difficulty,
    required this.question,
    this.gpsRadius,
    this.choices = const <String>[],
    this.correctChoiceIndex,
    this.acceptedTexts = const <String>[],
    this.expectedNumber,
    this.hints = const <String>[],
    this.explanation,
  });

  final String presentationType;
  final String evaluationType;
  final String difficulty;
  final String question;
  final int? gpsRadius;
  final List<String> choices;
  final int? correctChoiceIndex;
  final List<String> acceptedTexts;
  final int? expectedNumber;
  final List<String> hints;
  final String? explanation;
}

/// Die englische Fassung eines Rätsels. Nummern und richtige Antwort kommen
/// aus dem deutschen Plan, sie sind in jeder Sprache gleich.
class PuzzleEnglish {
  const PuzzleEnglish({
    required this.question,
    this.choices = const <String>[],
    this.acceptedTexts = const <String>[],
    this.hints = const <String>[],
    this.explanation,
  });

  factory PuzzleEnglish.fromJson(Map<String, Object?> json) {
    List<String> list(String key) =>
        ((json[key] as List<Object?>?) ?? const <Object?>[]).cast<String>();
    return PuzzleEnglish(
      question: json['question']! as String,
      choices: list('choices'),
      acceptedTexts: list('accepted'),
      hints: list('hints'),
      explanation: json['explanation'] as String?,
    );
  }

  final String question;
  final List<String> choices;
  final List<String> acceptedTexts;
  final List<String> hints;
  final String? explanation;
}

/// Unter welchem Schlüssel die Übersetzung steht: die erste Zeile der Frage.
String puzzleKeyOf(String question) => question.split('\n').first.trim();

/// Ob [en] alles hat, was [plan] auf Deutsch hat. Sonst bliebe das Rätsel auf
/// Englisch unlösbar oder ein Hinweis einsprachig.
bool englishFits(PuzzlePlan plan, PuzzleEnglish? en) =>
    en != null &&
    en.choices.length == plan.choices.length &&
    en.hints.length == plan.hints.length &&
    (plan.acceptedTexts.isEmpty || en.acceptedTexts.isNotEmpty) &&
    (plan.explanation == null || en.explanation != null);

const Set<String> _countTypes = <String>{
  'zaehlen',
  'detektiv-zaehlen',
  'tap-counter',
};

/// Der Lösungsanhang des Altbestands, „→ ANTWORT_KURZ: 4“, bis zum Ende.
/// Dieselbe Form schneidet die PWA ab (`hunt-generator.jsx:93-104`), und
/// `validate_puzzle` lehnt sie ab (P76, E-101).
final RegExp _solutionTail = RegExp(
  r'\s*(?:→|->)?\s*ANTWORT[_ ]KURZ\s*:.*$',
  caseSensitive: false,
  dotAll: true,
);

/// Plant ein Rätsel aus `puzzle_fit`, oder null, wenn Dairens Schema es
/// noch nicht abbilden kann oder die Altdaten unbrauchbar sind.
PuzzlePlan? planPuzzle(Map<String, Object?> p) {
  final String type = (p['type'] as String?)?.trim() ?? '';
  final String question = ((p['question'] as String?) ?? '')
      .replaceFirst(_solutionTail, '')
      .trim();
  final String expected = '${p['expected'] ?? ''}'.trim();
  if (type.isEmpty || question.isEmpty) {
    return null;
  }
  if (type == 'foto-beweis' || type == 'kombi') {
    return null;
  }
  const Set<String> difficulties = <String>{'leicht', 'mittel', 'schwer'};
  final String difficulty = difficulties.contains(p['difficulty'])
      ? p['difficulty']! as String
      : 'mittel';
  final Object? radius = p['gpsRadius'];
  final int? gpsRadius = radius is num && radius > 0 ? radius.round() : null;
  final List<String> hints = <String>[
    for (final Object? h in (p['hints'] as List<Object?>?) ?? <Object?>[])
      if (h is String && h.trim().isNotEmpty) h.trim(),
  ];
  if (hints.isEmpty &&
      p['hint'] is String &&
      (p['hint']! as String).isNotEmpty) {
    hints.add((p['hint']! as String).trim());
  }
  final String? explanation = switch (p['explanation'] ?? p['why']) {
    final String e when e.trim().isNotEmpty => e.trim(),
    _ => null,
  };

  if (type == 'mcq') {
    final List<String> choices = <String>[
      for (final Object? c in (p['choices'] as List<Object?>?) ?? <Object?>[])
        if (c is String && c.trim().isNotEmpty) c.trim(),
    ];
    final int correct = choices.indexOf(expected);
    if (choices.length < 2 || correct < 0) {
      return null;
    }
    return PuzzlePlan(
      presentationType: type,
      evaluationType: 'choice',
      difficulty: difficulty,
      question: question,
      gpsRadius: gpsRadius,
      choices: choices,
      correctChoiceIndex: correct,
      hints: hints,
      explanation: explanation,
    );
  }

  if (_countTypes.contains(type)) {
    final RegExpMatch? number = RegExp(r'\d+').firstMatch(expected);
    if (number == null) {
      return null;
    }
    return PuzzlePlan(
      presentationType: type,
      evaluationType: 'count',
      difficulty: difficulty,
      question: question,
      gpsRadius: gpsRadius,
      expectedNumber: int.parse(number[0]!),
      hints: hints,
      explanation: explanation,
    );
  }

  final List<String> accepted = expected
      .split('/')
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();
  if (accepted.isEmpty) {
    return null;
  }
  return PuzzlePlan(
    presentationType: type,
    evaluationType: 'text',
    difficulty: difficulty,
    question: question,
    gpsRadius: gpsRadius,
    acceptedTexts: accepted,
    hints: hints,
    explanation: explanation,
  );
}

/// Englisch darf nur freigegeben werden, wenn es jedes Feld füllt, das der
/// deutsche Text füllt (`validate_fact`). Ort, Bildzeile und Quelle sind
/// Eigennamen und Zitate und werden übernommen; ein deutscher Zusatzabsatz
/// ohne englisches Gegenstück verhindert die Freigabe.
bool englishApprovable({
  required Map<String, Object?> en,
  required bool hasGermanExtra,
}) {
  bool filled(Object? v) => v is String && v.trim().isNotEmpty;
  return filled(en['titel']) && filled(en['text']) && !hasGermanExtra;
}

String sqlLiteral(String? value) =>
    value == null ? 'null' : "'${value.replaceAll("'", "''")}'";

String _sqlArray(List<String> values) =>
    'array[${values.map(sqlLiteral).join(', ')}]::text[]';

const String _editorId = '00000000-0000-4000-8000-00000000f4c7';

/// Rendert den Seed für die freigegebenen Fakten aus [rows].
String renderSeed(
  List<Map<String, String?>> rows, {
  Set<String>? cities,
  int? limitPerCity,
  Map<String, PuzzleEnglish> puzzleEnglish = const <String, PuzzleEnglish>{},
}) {
  final Map<String, List<Map<String, String?>>> byCity =
      <String, List<Map<String, String?>>>{};
  for (final Map<String, String?> row in rows) {
    final String? code = _cityCodeOf(row['nr']);
    if (row['is_approved'] != 't' || !legacyCities.containsKey(code)) {
      continue;
    }
    if (cities != null && !cities.contains(code)) {
      continue;
    }
    final List<Map<String, String?>> list = byCity.putIfAbsent(
      code!,
      () => <Map<String, String?>>[],
    );
    list.add(row);
  }
  if (limitPerCity != null) {
    // Zweisprachige Fakten zuerst: Deutsch und Englisch sind beide
    // Grundsprachen (Entscheidung E8), der kleine Seed soll beides zeigen.
    bool hasEnglish(Map<String, String?> r) =>
        (r['_i18n'] ?? '').contains('"en"');
    byCity.updateAll((String _, List<Map<String, String?>> list) {
      final List<Map<String, String?>> sorted = <Map<String, String?>>[
        ...list.where(hasEnglish),
        ...list.where((Map<String, String?> r) => !hasEnglish(r)),
      ];
      return sorted.take(limitPerCity).toList();
    });
  }

  final StringBuffer out = StringBuffer()
    ..writeln('-- Erzeugt von tool/import_legacy_facts.dart aus dem Altbackup.')
    ..writeln('-- Nicht von Hand bearbeiten. Nur für lokale Datenbanken und')
    ..writeln('-- Testprojekte, nie für die Produktion.')
    ..writeln('begin;')
    ..writeln()
    ..writeln('-- Redaktionskonto als Herausgeber, ohne Passwort, kein Login.')
    ..writeln(
      'insert into auth.users (instance_id, id, aud, role, email, '
      'raw_app_meta_data, raw_user_meta_data, created_at, updated_at, '
      'is_anonymous)',
    )
    ..writeln(
      "values ('00000000-0000-0000-0000-000000000000', '$_editorId', "
      "'authenticated', 'authenticated', 'redaktion@fact.local', "
      "'{}'::jsonb, '{}'::jsonb, now(), now(), false)",
    )
    ..writeln('on conflict (id) do nothing;')
    ..writeln(
      // „redaktion“ ist seit P121 gesperrt (E-695).
      "update app.profiles set username = 'herausgeber' "
      "where id = '$_editorId' and username is null;",
    )
    ..writeln(
      'insert into private.user_roles (user_id, role) '
      "values ('$_editorId', 'editor') on conflict do nothing;",
    )
    ..writeln();

  out.writeln('-- Kategorien');
  legacyCategories.forEach((String id, LegacyCategory c) {
    out
      ..writeln(
        'insert into app.categories (id, sort_order) values '
        '(${sqlLiteral(id)}, ${c.sortOrder}) on conflict do nothing;',
      )
      ..writeln(
        'insert into app.category_texts (category_id, language_code, '
        'label) values (${sqlLiteral(id)}, '
        "'de', ${sqlLiteral(c.labelDe)}), (${sqlLiteral(id)}, 'en', "
        '${sqlLiteral(c.labelEn)}) on conflict do nothing;',
      );
  });
  out.writeln();

  for (final MapEntry<String, List<Map<String, String?>>> entry
      in byCity.entries) {
    final LegacyCity city = legacyCities[entry.key]!;
    final List<Map<String, String?>> facts = entry.value;
    double lat = 0;
    double lng = 0;
    for (final Map<String, String?> f in facts) {
      lat += double.parse(f['lat']!);
      lng += double.parse(f['lng']!);
    }
    lat /= facts.length;
    lng /= facts.length;
    final String cityRef =
        '(select id from app.cities where slug = ${sqlLiteral(city.slug)})';
    out
      ..writeln('-- ${city.nameDe}: ${facts.length} Fakten')
      ..writeln(
        'insert into app.cities (slug, country_code, timezone, center, '
        'status) values (${sqlLiteral(city.slug)}, '
        '${sqlLiteral(city.countryCode)}, ${sqlLiteral(city.timezone)}, '
        "'SRID=4326;POINT(${lng.toStringAsFixed(6)} "
        "${lat.toStringAsFixed(6)})'::extensions.geography, 'live') "
        'on conflict (slug) do nothing;',
      )
      ..writeln(
        'insert into app.city_texts (city_id, language_code, name) '
        "values ($cityRef, 'de', ${sqlLiteral(city.nameDe)}), "
        "($cityRef, 'en', ${sqlLiteral(city.nameEn)}) on conflict do nothing;",
      );
    final Set<int> zones = <int>{
      for (final Map<String, String?> f in facts)
        if (int.tryParse(f['zone'] ?? '') != null) int.parse(f['zone']!),
    };
    for (final int code in zones.toList()..sort()) {
      out.writeln(
        'insert into app.city_zones (city_id, code) values '
        '($cityRef, $code) on conflict do nothing;',
      );
    }
    for (final Map<String, String?> f in facts) {
      _renderFact(out, f, cityRef, puzzleEnglish);
    }
    out.writeln();
  }
  out.writeln('commit;');
  return out.toString();
}

void _renderFact(
  StringBuffer out,
  Map<String, String?> f,
  String cityRef,
  Map<String, PuzzleEnglish> puzzleEnglish,
) {
  final int? zone = int.tryParse(f['zone'] ?? '');
  final String zoneSql = zone == null
      ? 'null'
      : '(select id from app.city_zones where city_id = $cityRef '
            'and code = $zone)';
  final List<String> sources = splitSources(f['quelle']);
  if (sources.isEmpty) {
    sources.add('Altbestand FACT, ${f['nr']}');
  }
  final Map<String, Object?> i18n = f['_i18n'] == null
      ? <String, Object?>{}
      : (jsonDecode(f['_i18n']!) as Map<String, Object?>);
  final Map<String, Object?>? en = i18n['en'] as Map<String, Object?>?;
  final bool hasExtra = (f['text2'] ?? '').trim().isNotEmpty;
  final bool bilingual =
      en != null && englishApprovable(en: en, hasGermanExtra: hasExtra);
  final List<Object?> puzzles = f['puzzle_fit'] == null
      ? <Object?>[]
      : (jsonDecode(f['puzzle_fit']!) as List<Object?>);

  out
    ..writeln('-- ${f['nr']}${bilingual ? '' : ', Entwurf: Englisch fehlt'}')
    ..writeln('do \$seed\$')
    ..writeln('declare v_fact bigint; v_puzzle uuid; v_version uuid;')
    ..writeln('begin')
    ..writeln(
      '  insert into app.facts (city_id, category_id, zone_id, '
      'location, quality_score, origin, default_language, hero_colors)',
    )
    ..writeln(
      '  values ($cityRef, ${sqlLiteral(categoryIdOf(f['kategorie']))}, '
      "$zoneSql, 'SRID=4326;POINT(${f['lng']} ${f['lat']})'"
      '::extensions.geography, 2, '
      "${f['is_user_created'] == 't' ? "'community'" : "'editorial'"}, "
      "'de', ${_sqlArray(parseHeroColors(f['hero']))})",
    )
    ..writeln('  returning id into v_fact;')
    ..writeln(
      '  insert into app.fact_texts (fact_id, language_code, title, '
      'body, body_extra, place, caption, source_display, '
      'translation_status) values',
    )
    ..write(
      "    (v_fact, 'de', ${sqlLiteral(f['titel'])}, "
      '${sqlLiteral(f['text'])}, ${sqlLiteral(f['text2'])}, '
      '${sqlLiteral(f['ort'])}, ${sqlLiteral(f['caption'])}, '
      "${sqlLiteral(f['quelle'])}, 'approved')",
    );
  if (en != null) {
    final String status = bilingual ? 'approved' : 'draft';
    out.write(
      ",\n    (v_fact, 'en', ${sqlLiteral(en['titel'] as String?)}, "
      "${sqlLiteral(en['text'] as String?)}, null, ${sqlLiteral(f['ort'])}, "
      "${sqlLiteral(f['caption'])}, ${sqlLiteral(f['quelle'])}, '$status')",
    );
  }
  out
    ..writeln(';')
    ..writeln(
      '  insert into app.fact_sources (fact_id, position, citation) '
      'values',
    )
    ..writeln(
      <String>[
        for (int i = 0; i < sources.length; i++)
          '    (v_fact, ${i + 1}, ${sqlLiteral(sources[i])})',
      ].join(',\n'),
    )
    ..writeln('  ;');
  if (bilingual) {
    out
      ..writeln(
        '  insert into private.fact_revisions (fact_id, revision_no, '
        "published_by, snapshot) values (v_fact, 1, '$_editorId', "
        "jsonb_build_object('source', 'legacy', 'nr', ${sqlLiteral(f['nr'])}));",
      )
      ..writeln(
        "  update app.facts set status = 'published', "
        'published_revision = 1, published_at = now() where id = v_fact;',
      );
  }

  for (final Object? raw in puzzles) {
    if (raw is! Map<String, Object?>) {
      continue;
    }
    final PuzzlePlan? plan = planPuzzle(raw);
    if (plan != null) {
      final PuzzleEnglish? english = puzzleEnglish[puzzleKeyOf(plan.question)];
      _renderPuzzle(
        out,
        plan,
        englishFits(plan, english) ? english : null,
        publish: bilingual,
      );
    }
  }
  out
    ..writeln('end')
    ..writeln('\$seed\$;');
}

void _renderPuzzle(
  StringBuffer out,
  PuzzlePlan p,
  PuzzleEnglish? en, {
  required bool publish,
}) {
  out
    ..writeln(
      '  insert into app.puzzles (fact_id) values (v_fact) '
      'returning id into v_puzzle;',
    )
    ..writeln(
      '  insert into app.puzzle_versions (puzzle_id, revision_no, '
      'presentation_type, evaluation_type, difficulty, gps_radius_m) '
      'values (v_puzzle, 1, ${sqlLiteral(p.presentationType)}, '
      '${sqlLiteral(p.evaluationType)}, ${sqlLiteral(p.difficulty)}, '
      '${p.gpsRadius ?? 'null'}) returning id into v_version;',
    );
  _renderPuzzleLanguage(
    out,
    p,
    'de',
    PuzzleEnglish(
      question: p.question,
      choices: p.choices,
      acceptedTexts: p.acceptedTexts,
      hints: p.hints,
      explanation: p.explanation,
    ),
  );
  if (en == null) {
    return;
  }
  _renderPuzzleLanguage(out, p, 'en', en);
  if (!publish) {
    return;
  }
  out
    ..writeln(
      "  update app.puzzle_versions set state = 'published' "
      'where id = v_version;',
    )
    ..writeln(
      '  update app.puzzles set current_version_id = v_version '
      'where id = v_puzzle;',
    );
}

void _renderPuzzleLanguage(
  StringBuffer out,
  PuzzlePlan p,
  String language,
  PuzzleEnglish text,
) {
  out.writeln(
    '  insert into app.puzzle_texts (puzzle_version_id, '
    "language_code, question) values (v_version, '$language', "
    '${sqlLiteral(text.question)});',
  );
  for (int i = 0; i < text.choices.length; i++) {
    out.writeln(
      '  insert into app.puzzle_choices (puzzle_version_id, '
      'language_code, choice_id, position, label) values (v_version, '
      "'$language', 'c${i + 1}', ${i + 1}, ${sqlLiteral(text.choices[i])});",
    );
  }
  final (String column, String value) = switch (p.evaluationType) {
    'choice' => ('correct_choice_id', "'c${p.correctChoiceIndex! + 1}'"),
    'count' => ('expected_number', '${p.expectedNumber}'),
    _ => ('accepted_texts', _sqlArray(text.acceptedTexts)),
  };
  out.writeln(
    '  insert into private.puzzle_solutions (puzzle_version_id, '
    "language_code, explanation, $column) values (v_version, '$language', "
    '${sqlLiteral(text.explanation)}, $value);',
  );
  for (int i = 0; i < text.hints.length; i++) {
    out.writeln(
      '  insert into private.puzzle_hints (puzzle_version_id, '
      "language_code, hint_index, text) values (v_version, '$language', "
      '${i + 1}, ${sqlLiteral(text.hints[i])});',
    );
  }
}

Future<void> main(List<String> args) async {
  String? backup;
  String out = 'supabase/seed.local.sql';
  Set<String>? cities;
  int? limit;
  String puzzlesEn = 'tool/seed_puzzles_en.json';
  for (int i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--backup':
        backup = args[++i];
      case '--out':
        out = args[++i];
      case '--cities':
        cities = args[++i].split(',').map((String s) => s.trim()).toSet();
      case '--limit':
        limit = int.parse(args[++i]);
      case '--puzzles-en':
        puzzlesEn = args[++i];
      default:
        stderr.writeln('Unbekanntes Argument: ${args[i]}');
        exit(64);
    }
  }
  if (backup == null) {
    stderr.writeln(
      'Aufruf: dart run tool/import_legacy_facts.dart '
      '--backup <datei.sql|.gz> [--out pfad] [--cities MUC,GOE] '
      '[--limit 10]',
    );
    exit(64);
  }
  final List<int> bytes = await File(backup).readAsBytes();
  final String dump = utf8.decode(
    backup.endsWith('.gz') ? gzip.decode(bytes) : bytes,
  );
  final List<Map<String, String?>> rows = parseCopyBlock(dump, 'public.facts');
  final Map<String, PuzzleEnglish> english =
      (jsonDecode(await File(puzzlesEn).readAsString()) as Map<String, Object?>)
          .map(
            (String key, Object? value) => MapEntry<String, PuzzleEnglish>(
              key,
              PuzzleEnglish.fromJson(value! as Map<String, Object?>),
            ),
          );
  await File(out).writeAsString(
    renderSeed(
      rows,
      cities: cities,
      limitPerCity: limit,
      puzzleEnglish: english,
    ),
  );
  stdout.writeln(
    '${rows.length} Altfakten gelesen, Seed nach $out geschrieben.',
  );
}
