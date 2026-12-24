// Erzeugt Dart-Konstanten aus den **kuratierten Datendateien** der PWA.
//
// Aufruf:
//   dart run tool/generate_curated_data.dart
//   dart run tool/generate_curated_data.dart --source "<Pfad zu 02_Frontend/app>"
//   dart run tool/generate_curated_data.dart --check
//   dart run tool/generate_curated_data.dart --only city-intros.jsx [--check]
//
// `--only` nimmt eine einzelne Quelldatei. Ändert die PWA die Form einer
// anderen, ist der volle Lauf rot, und zwar zu Recht; die übrigen Quellen
// bleiben damit trotzdem erzeugbar. Das Gate ist der Lauf **ohne** `--only`.
//
// `--check` schreibt nichts und endet mit Exit-Code 1, sobald eine erzeugte
// Datei im Repository von der Quelle abweicht. Ohne Zugang zum Lese-Repository
// endet das Skript mit Exit-Code 2 und einer Anleitung, genau wie
// `tool/generate_i18n.dart`.
//
// ── Was eine kuratierte Datendatei ist ──────────────────────────────────────
//
// Die PWA hat neben den Faktdaten eine Handvoll Dateien, die redaktionell
// gepflegt sind und **kein** Gegenstück in Supabase haben. Sie sind zu klein
// für eine Tabelle, zu gross für einen Literalblock im Widget, und der Neubau
// braucht sie alle:
//
//   hunt-hotspots.js    45 Zeilen   Startpunkt-Picker, Schritt 35
//   damals-heute.jsx   112 Zeilen   Schritt 24
//   wallet-colors.jsx  155 Zeilen   Schritte 45, 46, 49
//   hunt-routes.jsx    229 Zeilen   Tourplaner, und Schritt 34 hat sie deshalb
//                                   ausgelassen
//   city-intros.jsx   1405 Zeilen   Stadt-Intros, P43
//   tour-starts.jsx     73 Zeilen   Startpunkte des Rundgangs, P125
//
// Eine Quelle liegt nicht in der PWA, sondern hier: `tool/highlights.js`, die
// Highlights des Rundgangs (P133). Den Begriff gibt es nur in dieser App.
//
// Dieses Skript ist der Weg für alle. Eine neue Quelle kostet einen Eintrag
// in [_curatedSources] plus eine Render-Funktion, keinen zweiten Aufruf im Gate-Block und kein zweites
// Werkzeug. Das ist der Grund für die Registrierung: fünf Werkzeuge mit fünf
// `--check`-Aufrufen vergisst nach dem dritten Mal jemand.
//
// ── Wo die erzeugten Daten liegen, und warum dort ───────────────────────────
//
// In der `application/`-Schicht des Features, dem die Daten gehören, unter
// `generated/`. Drei Regeln lassen keinen anderen Ort zu:
//
//   * Regel 17: `presentation` darf kein `data`-Verzeichnis lesen, auch nicht
//     das eigene. Eine kuratierte Datei unter `features/x/data/` wäre für den
//     Bildschirm unerreichbar, der sie braucht.
//   * Regel 11: unterhalb von `core/` darf kein Geschäftsbegriff stehen. Ein
//     gemeinsames `lib/core/curated/` ist damit maschinell verboten, sobald es
//     Hotspots, Routen oder Wallet-Farben trägt.
//   * Regel 10: über die Feature-Grenze geht nur ein öffentlicher Domänen-
//     oder Application-Vertrag. `hunt-routes.jsx` braucht später `tours`, und
//     `application/` ist der Ort, an dem das legal ist. `domain/` wäre es
//     nicht: Gate 6 lässt eine Feature-Domäne nur das Dart-SDK und die eigene
//     Domäne importieren, und `MapPosition` fällt schon darunter.
//
// Vorbild ist `lib/core/localization/generated/`: erzeugte Dateien sind
// **eingecheckt**, damit `flutter test` ohne Zugang zum Lese-Repository läuft.
// Das Werkzeug ist nur nötig, wenn sich die PWA ändert.
//
// ── Wie Drift bemerkt wird ─────────────────────────────────────────────────
//
// Durch `--check` gegen die **PWA selbst**, nicht gegen eine Kopie unter
// `tool/`. Das ist der Unterschied zu `tool/bake_map_style.dart`, und er hat
// einen Grund: dessen Ausgangsstil kommt aus dem **Netz**, und ein Werkzeug,
// das lädt, erzeugt still bei jedem Lauf etwas anderes. Die PWA liegt lokal
// und ist versioniert; eine zweite Kopie hier würde genau die Änderung
// verstecken, die zu sehen wäre.
//
// Das ist bei `hunt-hotspots.js` keine graue Theorie. Ihr eigener Kopf sagt:
// „MANUAL fallback — wird später von `04_Datenpipeline/scripts/
// compute_hotspots.py` automatisch generiert/überschrieben." Wenn dieses
// Skript dort einmal läuft, soll `--check` es melden und nicht eine Kopie im
// Neubau die alten Zahlen konservieren.
//
// Eine entschiedene Abweichung vom Wortlaut der PWA steht als Eintrag in
// [_introCorrections], nie als Handänderung in `generated/`. Findet der Lauf
// den alten Satz nicht mehr, ist er rot: dann hat die PWA ihn geändert, und
// der Eintrag gehört geprüft oder gelöscht.
//
// ── Was das Werkzeug ausdrücklich nicht entscheidet ────────────────────────
//
// **Die Stadt-Identität (E-11).** Die Datendateien der PWA sind nicht
// einheitlich verschlüsselt: `hunt-hotspots.js` und `hunt-routes.jsx` benutzen
// den deutschen Anzeigenamen (`"München"`), `wallet-colors.jsx` benutzt
// Kleinschreibung mit Umlauten (`münchen`, Kommentar dort: „keys = lowercase,
// mit Umlauten, wie `detectCity()` sie liefert"), und `facts.city` in der
// Datenbank trägt eine dritte Schreibweise. Drei Formen derselben Stadt.
//
// Dieses Skript schreibt den Schlüssel deshalb **wörtlich ab** und normalisiert
// nichts. Wer normalisiert, entscheidet E-11 im Werkzeug, wo es niemand sucht.
// Die Normalisierung passiert an genau einer Stelle in Dart, siehe
// `lib/features/challenges/application/hunt_hotspot.dart`.

import 'dart:io';
import 'dart:math' as math;

/// Standardpfad des PWA-Verzeichnisses, siehe CLAUDE.md, Abschnitt
/// "Reference repository (read-only)". Nur Lesezugriff.
const _defaultSourceDir =
    r'C:\Users\Janek Postpischil\OneDrive\DokumenteClaudeSortierung\Documents'
    r'\01_Persönliches\12_Claude\Claude Code\Fact\02_Frontend\app';

/// Eine kuratierte Datendatei und das, was aus ihr wird.
class _CuratedSource {
  const _CuratedSource({
    required this.sourceFile,
    required this.outputPath,
    required this.render,
    this.checkedAgainst,
    this.isOwn = false,
  });

  /// Dateiname in `02_Frontend/app/`, bei [isOwn] in `tool/`.
  final String sourceFile;

  /// Ob die Quelle diesem Repository gehört und nicht der PWA.
  final bool isOwn;

  /// Zieldatei, relativ zur Projektwurzel.
  final String outputPath;

  /// Baut den Dart-Quelltext aus dem Inhalt der Quelldatei.
  final String Function(String source, _Report report) render;

  /// Eine zweite Quelldatei, an der [render] die erste prüft. Ihr Inhalt
  /// hängt hinter dem der ersten; [_JsLiteral.read] findet beide am Namen.
  final String? checkedAgainst;
}

/// Alle kuratierten Quellen. Eine neue kostet einen Eintrag und eine
/// Render-Funktion.
const _curatedSources = <_CuratedSource>[
  _CuratedSource(
    sourceFile: 'hunt-hotspots.js',
    outputPath:
        'lib/features/challenges/application/generated/hunt_hotspots.g.dart',
    render: _renderHuntHotspots,
  ),
  _CuratedSource(
    sourceFile: 'wallet-colors.jsx',
    outputPath:
        'lib/features/progression/application/generated/wallet_trophies.g.dart',
    render: _renderWalletTrophies,
  ),
  // Zweiter Eintrag auf derselben Quelldatei, und das ist kein Versehen: die
  // Trophäen gehören `progression`, die Bände des Reiseführers gehören
  // `collection`. Ein gemeinsamer Ausgabepfad hätte ein Feature das Datum des
  // anderen importieren lassen. Die Datei wird deshalb zweimal gelesen, was
  // ein Dateizugriff kostet und dafür die Eigentümerschaft klarhält.
  _CuratedSource(
    sourceFile: 'wallet-colors.jsx',
    outputPath:
        'lib/features/collection/application/generated/wallet_cities.g.dart',
    render: _renderWalletCities,
  ),
  // Dritter Eintrag auf `wallet-colors.jsx`, und der zweite für `collection`.
  // Getrennt von den Städten, weil es zwei unabhängige Tabellen der Quelle
  // sind: `WalletCities` beschreibt Bände, `WalletCats` beschreibt Kapitel.
  // Eine Datei mit beiden hätte den Bezug zur Quelle verwischt.
  _CuratedSource(
    sourceFile: 'wallet-colors.jsx',
    outputPath:
        'lib/features/collection/application/generated/'
        'wallet_categories.g.dart',
    render: _renderWalletCategories,
  ),
  _CuratedSource(
    sourceFile: 'city-intros.jsx',
    outputPath: 'lib/features/city/application/generated/city_intros.g.dart',
    render: _renderCityIntros,
  ),
  _CuratedSource(
    sourceFile: 'tour-starts.jsx',
    outputPath: 'lib/features/tours/application/generated/tour_starts.g.dart',
    render: _renderTourStarts,
    // Welche Städte es gibt.
    checkedAgainst: 'wallet-colors.jsx',
  ),
  _CuratedSource(
    sourceFile: 'highlights.js',
    isOwn: true,
    outputPath: 'lib/features/tours/application/generated/highlights.g.dart',
    render: _renderTourHighlights,
    checkedAgainst: 'wallet-colors.jsx',
  ),
];

void main(List<String> args) {
  final options = _Options.parse(args);
  if (options == null) {
    exit(2);
  }

  final sources = <_CuratedSource>[
    for (final source in _curatedSources)
      if (options.only == null || source.sourceFile == options.only) source,
  ];
  if (sources.isEmpty) {
    stderr.writeln('--only kennt diese Quelle nicht: ${options.only}');
    exit(2);
  }

  final sourceDir = Directory(options.sourceDir);
  if (!sourceDir.existsSync()) {
    stderr
      ..writeln('PWA-Quelle nicht gefunden: ${options.sourceDir}')
      ..writeln(
        'Pfad über --source oder FACT_PWA_APP_DIR setzen. '
        'Das Lese-Repository liegt außerhalb dieses Projekts.',
      );
    exit(2);
  }

  final report = _Report();
  final files = <String, String>{};
  String read(String name, {bool isOwn = false}) {
    final directory = isOwn ? 'tool' : sourceDir.path;
    final file = File('$directory${Platform.pathSeparator}$name');
    if (!file.existsSync()) {
      stderr.writeln('Quelldatei nicht gefunden: ${file.path}');
      exit(2);
    }
    return file.readAsStringSync();
  }

  for (final source in sources) {
    final content = read(source.sourceFile, isOwn: source.isOwn);
    final companion = source.checkedAgainst;
    files[source.outputPath] = source.render(
      companion == null ? content : '$content\n${read(companion)}',
      report,
    );
  }

  if (options.checkOnly) {
    final drifted = _findDrift(files);
    report.print();
    if (drifted.isEmpty) {
      stdout.writeln(
        'Kuratierte Daten: ${files.length} Datei bzw. Dateien stimmen mit '
        'der Quelle.',
      );
      return;
    }
    stderr.writeln(
      'Kuratierte Daten: ${drifted.length} Datei bzw. Dateien weichen von '
      'der Quelle ab:',
    );
    for (final path in drifted) {
      stderr.writeln('  $path');
    }
    stderr.writeln('Erneut erzeugen: dart run tool/generate_curated_data.dart');
    exit(1);
  }

  _writeAndFormat(files);
  report.print();
  for (final path in files.keys) {
    stdout.writeln('geschrieben: $path');
  }
}

// ── Optionen ─────────────────────────────────────────────────────────────────

class _Options {
  const _Options({
    required this.sourceDir,
    required this.checkOnly,
    required this.only,
  });

  static _Options? parse(List<String> args) {
    var sourceDir =
        Platform.environment['FACT_PWA_APP_DIR'] ?? _defaultSourceDir;
    var checkOnly = false;
    String? only;

    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--check') {
        checkOnly = true;
      } else if (arg == '--only') {
        if (i + 1 >= args.length) {
          stderr.writeln('--only erwartet den Namen einer Quelldatei.');
          return null;
        }
        only = args[++i];
      } else if (arg == '--source') {
        if (i + 1 >= args.length) {
          stderr.writeln('--source erwartet einen Pfad.');
          return null;
        }
        sourceDir = args[++i];
      } else if (arg.startsWith('--source=')) {
        sourceDir = arg.substring('--source='.length);
      } else {
        stderr.writeln('Unbekanntes Argument: $arg');
        return null;
      }
    }

    return _Options(sourceDir: sourceDir, checkOnly: checkOnly, only: only);
  }

  final String sourceDir;
  final bool checkOnly;

  /// Nur diese Quelldatei, oder `null` für alle.
  final String? only;
}

// ── Befunde ──────────────────────────────────────────────────────────────────

/// Sammelt alles, was an der Quelle auffällt. Wie bei `generate_i18n.dart`
/// repariert das Skript nichts still, es berichtet.
class _Report {
  final List<String> _notes = <String>[];

  void note(String message) => _notes.add(message);

  void print() {
    if (_notes.isEmpty) {
      stdout.writeln('Quellprüfung: keine Auffälligkeiten.');
      return;
    }
    stdout.writeln('Quellprüfung: ${_notes.length} Befund bzw. Befunde.');
    for (final note in _notes) {
      stdout.writeln('  - $note');
    }
  }
}

// ── hunt-hotspots.js ─────────────────────────────────────────────────────────

/// Baut `hunt_hotspots.g.dart` aus `window.HUNT_HOTSPOTS`.
///
/// Übernommen werden `name`, `lat`, `lng` und `density`, jedes wörtlich. Die
/// Abbildung von `density` auf eine Beschriftung passiert **nicht** hier: sie
/// steht in `hunt_start_options.dart` und ist dort mit Tests festgenagelt.
/// Ein Werkzeug, das sie vornähme, würde die einzige interessante Rechnung
/// dieser Datei in einen ungetesteten Zweig verschieben.
String _renderHuntHotspots(String source, _Report report) {
  final value = _JsLiteral.read(source, 'window.HUNT_HOTSPOTS');
  if (value is! Map<String, Object?>) {
    _fail('hunt-hotspots.js: `window.HUNT_HOTSPOTS` ist kein Objekt.');
  }

  final rows = StringBuffer();
  final densities = <String, int>{};
  var cities = 0;
  var hotspots = 0;

  for (final entry in value.entries) {
    final list = entry.value;
    if (list is! List<Object?>) {
      _fail('hunt-hotspots.js: "${entry.key}" trägt keine Liste.');
    }
    cities++;
    rows.writeln('  ${_dartString(entry.key)}: <HuntHotspotRecord>[');
    for (final raw in list) {
      if (raw is! Map<String, Object?>) {
        _fail('hunt-hotspots.js: "${entry.key}" enthält einen Nicht-Eintrag.');
      }
      final name = raw['name'];
      final lat = raw['lat'];
      final lng = raw['lng'];
      final density = raw['density'];
      if (name is! String || lat is! num || lng is! num || density is! String) {
        _fail(
          'hunt-hotspots.js: unvollständiger Eintrag in "${entry.key}": $raw',
        );
      }
      hotspots++;
      densities[density] = (densities[density] ?? 0) + 1;
      rows.writeln(
        '    (name: ${_dartString(name)}, '
        'latitude: ${_dartDouble(lat)}, '
        'longitude: ${_dartDouble(lng)}, '
        'density: ${_dartString(density)}),',
      );
    }
    rows.writeln('  ],');
  }

  report
    ..note('hunt-hotspots.js: $cities Städte, $hotspots Hotspots übernommen.')
    ..note(
      'hunt-hotspots.js: Dichtestufen '
      '${densities.entries.map((e) => '${e.key}=${e.value}').join(', ')}.',
    );

  return '''
${_fileHeaderComment('hunt-hotspots.js')}
/// Ein Hotspot, wörtlich wie in der Quelle.
///
/// `density` bleibt die rohe Zeichenkette (`sehr hoch`, `hoch`, `mittel`).
/// Ihre Abbildung auf eine Beschriftung steht in `hunt_start_options.dart`
/// und ist dort mit Tests festgenagelt.
typedef HuntHotspotRecord = ({
  String name,
  double latitude,
  double longitude,
  String density,
});

/// Die Hotspots je Stadt. Der Schlüssel ist **wörtlich der aus der Quelle**,
/// also der deutsche Anzeigename. Nicht normalisiert: das passiert an genau
/// einer Stelle in `hunt_hotspot.dart`, siehe E-11.
const Map<String, List<HuntHotspotRecord>> huntHotspotRecordsByCityName =
    <String, List<HuntHotspotRecord>>{
$rows};
''';
}

// ── tour-starts.jsx ──────────────────────────────────────────────────────────

/// Näher dürfen zwei Startpunkte einer Stadt nicht liegen. Die Regel steht im
/// Kopf der Quelle („nicht zwei Punkte 150 m auseinander“).
const double _minTourStartGapInMeters = 150;

/// Baut `tour_starts.g.dart` aus `window.TOUR_STARTS` (P125, RG3).
///
/// Bricht ab statt zu raten: bei doppelter Kennung, fehlendem deutschem oder
/// englischem Namen, zwei zu nahen Orten und einer Stadt, die
/// `window.WalletCities` nicht kennt. Ein Tippfehler im Stadtnamen fiele in der
/// App sonst nie auf, die Liste wäre dort einfach leer.
String _renderTourStarts(String source, _Report report) {
  final value = _JsLiteral.read(source, 'window.TOUR_STARTS');
  final cities = _JsLiteral.read(source, 'window.WalletCities');
  if (value is! Map<String, Object?> || cities is! Map<String, Object?>) {
    _fail('tour-starts.jsx: Startpunkte oder Städte sind kein Objekt.');
  }
  final known = _cityNames(cities);

  final rows = StringBuffer();
  final ids = <String>{};
  for (final MapEntry(key: city, value: list) in value.entries) {
    if (!known.contains(city)) {
      _fail('tour-starts.jsx: unbekannte Stadt "$city".');
    }
    if (list is! List<Object?>) {
      _fail('tour-starts.jsx: "$city" trägt keine Liste.');
    }
    rows.writeln('  ${_dartString(city)}: <TourStartRecord>[');
    final placed = <(String, num, num)>[];
    for (final raw in list) {
      if (raw case {
        'id': final String id,
        'emoji': final String emoji,
        'lat': final num lat,
        'lng': final num lng,
        'name': final Map<String, Object?> names,
      }) {
        if (!ids.add(id)) {
          _fail('tour-starts.jsx: Kennung "$id" kommt doppelt vor.');
        }
        String name(String language, String label) {
          final text = names[language];
          if (text is! String || text.trim().isEmpty) {
            _fail('tour-starts.jsx: "$id" fehlt ein $label Name.');
          }
          return text;
        }

        for (final (otherId, otherLat, otherLng) in placed) {
          final meters = _metersBetween(lat, lng, otherLat, otherLng);
          if (meters < _minTourStartGapInMeters) {
            _fail(
              'tour-starts.jsx: "$id" und "$otherId" liegen nur '
              '${meters.round()} m auseinander.',
            );
          }
        }
        placed.add((id, lat, lng));
        rows.writeln(
          '    (id: ${_dartString(id)}, emoji: ${_dartString(emoji)}, '
          'nameDe: ${_dartString(name('de', 'deutscher'))}, '
          'nameEn: ${_dartString(name('en', 'englischer'))}, '
          'latitude: ${_dartDouble(lat)}, longitude: ${_dartDouble(lng)}),',
        );
      } else {
        _fail('tour-starts.jsx: unvollständiger Eintrag in "$city": $raw');
      }
    }
    rows.writeln('  ],');
  }
  report.note(
    'tour-starts.jsx: ${value.length} Städte, ${ids.length} Startpunkte.',
  );

  return '''
${_fileHeaderComment('tour-starts.jsx')}
/// Ein bekannter Startpunkt, wörtlich wie in der Quelle.
typedef TourStartRecord = ({
  String id,
  String emoji,
  String nameDe,
  String nameEn,
  double latitude,
  double longitude,
});

/// Die Startpunkte je Stadt, Schlüssel ist der deutsche Anzeigename der
/// Quelle. Verglichen wird in `tour_start_spots.dart`.
const Map<String, List<TourStartRecord>> tourStartRecordsByCityName =
    <String, List<TourStartRecord>>{
$rows};
''';
}

/// Die deutschen Namen aus `window.WalletCities`.
Set<String> _cityNames(Map<String, Object?> cities) => <String>{
  for (final city in cities.values)
    if (city case {'name': {'de': final String name}}) name,
};

// ── tool/highlights.js ───────────────────────────────────────────────────────

/// So viele Orte je Stadt stehen höchstens zur Wahl.
const int _maxHighlightsPerCity = 20;

/// In so vielen Sprachen gibt es mindestens einen Wikipedia-Artikel.
const int _minHighlightLanguages = 8;

final RegExp _wikidataId = RegExp(r'^Q[1-9]\d*$');

/// Baut `highlights.g.dart` aus `window.TOUR_HIGHLIGHTS` (P133, Abschnitt 5).
///
/// `confirmed` ist Janeks Antwort: `true`, `false` oder `null`, solange er
/// nicht geantwortet hat. Alle drei kommen in die erzeugte Datei, die App
/// nimmt nur `true`. Ein fehlendes Feld bricht ab, sonst sähe ein Tippfehler
/// aus wie eine offene Frage.
String _renderTourHighlights(String source, _Report report) {
  final value = _JsLiteral.read(source, 'window.TOUR_HIGHLIGHTS');
  final cities = _JsLiteral.read(source, 'window.WalletCities');
  if (value is! Map<String, Object?> || cities is! Map<String, Object?>) {
    _fail('highlights.js: Highlights oder Städte sind kein Objekt.');
  }
  final known = _cityNames(cities);

  final rows = StringBuffer();
  final ids = <String>{};
  final answers = <bool?, int>{};
  for (final MapEntry(key: city, value: list) in value.entries) {
    if (!known.contains(city)) {
      _fail('highlights.js: unbekannte Stadt "$city".');
    }
    if (list is! List<Object?>) {
      _fail('highlights.js: "$city" trägt keine Liste.');
    }
    if (list.length > _maxHighlightsPerCity) {
      _fail(
        'highlights.js: "$city" hat ${list.length} Orte, erlaubt sind '
        '$_maxHighlightsPerCity.',
      );
    }
    rows.writeln('  ${_dartString(city)}: <TourHighlightRecord>[');
    for (final raw in list) {
      if (raw case {
        'name': final String name,
        'wikidata': final String id,
        'lat': final num lat,
        'lng': final num lng,
        'languages': final int languages,
        'confirmed': final bool? isConfirmed,
      }) {
        if (!_wikidataId.hasMatch(id)) {
          _fail('highlights.js: "$name" hat keine Wikidata-Kennung: "$id".');
        }
        if (!ids.add(id)) {
          _fail('highlights.js: Kennung "$id" kommt doppelt vor.');
        }
        if (languages < _minHighlightLanguages) {
          _fail(
            'highlights.js: "$name" hat nur $languages Sprachen, nötig sind '
            '$_minHighlightLanguages.',
          );
        }
        answers[isConfirmed] = (answers[isConfirmed] ?? 0) + 1;
        rows.writeln(
          '    (name: ${_dartString(name)}, wikidataId: ${_dartString(id)}, '
          'latitude: ${_dartDouble(lat)}, longitude: ${_dartDouble(lng)}, '
          'languages: $languages, isConfirmed: $isConfirmed),',
        );
      } else {
        _fail('highlights.js: unvollständiger Eintrag in "$city": $raw');
      }
    }
    rows.writeln('  ],');
  }
  report.note(
    'highlights.js: ${value.length} Städte, ${ids.length} Orte, davon '
    '${answers[true] ?? 0} bestätigt, ${answers[false] ?? 0} abgelehnt, '
    '${answers[null] ?? 0} offen.',
  );

  return '''
${_fileHeaderComment('highlights.js', directory: 'tool')}
/// Ein Ort, den man in der Stadt gesehen haben muss, oder ein Vorschlag dafür.
///
/// `languages` ist die Zahl der Wikipedia-Sprachen, aus der der Vorschlag
/// entstand. `isConfirmed` ist die Antwort der Redaktion, `null` solange sie
/// fehlt. Die App nimmt nur `true`, siehe `tour_highlights.dart`.
typedef TourHighlightRecord = ({
  String name,
  String wikidataId,
  double latitude,
  double longitude,
  int languages,
  bool? isConfirmed,
});

/// Die Orte je Stadt, Schlüssel ist der deutsche Anzeigename.
const Map<String, List<TourHighlightRecord>> tourHighlightRecordsByCityName =
    <String, List<TourHighlightRecord>>{
$rows};
''';
}

double _metersBetween(num latA, num lngA, num latB, num lngB) {
  double radians(num degrees) => degrees * math.pi / 180;
  final dLat = math.sin(radians(latB - latA) / 2);
  final dLng = math.sin(radians(lngB - lngA) / 2);
  final a =
      dLat * dLat +
      math.cos(radians(latA)) * math.cos(radians(latB)) * dLng * dLng;
  return 2 * 6371000 * math.asin(math.sqrt(a));
}

// ── wallet-colors.jsx ────────────────────────────────────────────────────────

/// Baut `wallet_trophies.g.dart` aus `window.WalletTrophies`, Schritt 49.
///
/// Anders als `window.HUNT_HOTSPOTS` ist die Quelle hier eine **Liste**, keine
/// Abbildung, und ihre Einträge tragen **unterschiedliche Felder**:
/// `threshold` steht nur bei den acht Kategorie-Trophäen, alle anderen
/// (Stadt, Meilenstein, Zeit, Creator, Rang, Koop, Geheim) haben das Feld gar
/// nicht. Übernommen werden `key`, `cat`, `threshold` (nullbar), `glyph`,
/// `label_de`, `label_en`, `desc_de` und `desc_en`, jedes wörtlich.
///
/// **Nicht übernommen: `color`.** Jeder der 36 Einträge trägt es, und trotzdem
/// hat es hier keine Spalte. Grund, gemessen und nicht vermutet:
/// `screen-profil.jsx:208-215` baut das angezeigte Trophäenobjekt aus `key`,
/// `label_de`/`label_en`, `desc_de`/`desc_en`, `glyph` und der aus `cat`,
/// `key` und `threshold` **abgeleiteten** Stufe (`:184-203`); `def.color` wird
/// dort an keiner Stelle gelesen. Die drei Stufenfarben (`:218`, `tierC`)
/// entscheiden jede Einfärbung, nicht die per-Trophäe-Farbe der Quelle. Eine
/// Spalte ohne einen einzigen Leser wäre ungetestet und spekulativ; wer sie
/// später braucht (etwa für eine Freischalt-Animation), liest sie erneut aus
/// der Quelle und fügt sie hier hinzu.
String _renderWalletTrophies(String source, _Report report) {
  final value = _JsLiteral.read(source, 'window.WalletTrophies');
  if (value is! List<Object?>) {
    _fail('wallet-colors.jsx: `window.WalletTrophies` ist keine Liste.');
  }

  final rows = StringBuffer();
  final categories = <String, int>{};
  var withThreshold = 0;

  for (final raw in value) {
    if (raw is! Map<String, Object?>) {
      _fail('wallet-colors.jsx: WalletTrophies enthält einen Nicht-Eintrag.');
    }
    final key = raw['key'];
    final cat = raw['cat'];
    final glyph = raw['glyph'];
    final labelDe = raw['label_de'];
    final labelEn = raw['label_en'];
    final descDe = raw['desc_de'];
    final descEn = raw['desc_en'];
    if (key is! String ||
        cat is! String ||
        glyph is! String ||
        labelDe is! String ||
        labelEn is! String ||
        descDe is! String ||
        descEn is! String) {
      _fail('wallet-colors.jsx: unvollständiger Eintrag: $raw');
    }
    final thresholdRaw = raw['threshold'];
    if (thresholdRaw != null && thresholdRaw is! num) {
      _fail('wallet-colors.jsx: "threshold" ist keine Zahl bei "$key".');
    }
    final threshold = (thresholdRaw as num?)?.toInt();

    categories[cat] = (categories[cat] ?? 0) + 1;
    if (threshold != null) {
      withThreshold++;
    }

    rows.writeln(
      '  (key: ${_dartString(key)}, '
      'category: ${_dartString(cat)}, '
      'threshold: ${threshold ?? 'null'}, '
      'glyph: ${_dartString(glyph)}, '
      'labelDe: ${_dartString(labelDe)}, '
      'labelEn: ${_dartString(labelEn)}, '
      'descDe: ${_dartString(descDe)}, '
      'descEn: ${_dartString(descEn)}),',
    );
  }

  report
    ..note('wallet-colors.jsx: ${value.length} Trophäen übernommen.')
    ..note(
      'wallet-colors.jsx: Kategorien '
      '${categories.entries.map((e) => '${e.key}=${e.value}').join(', ')}.',
    )
    ..note('wallet-colors.jsx: $withThreshold mit Schwelle.');

  return '''
${_fileHeaderComment('wallet-colors.jsx')}
/// Eine Trophäendefinition, wörtlich wie in der Quelle.
///
/// `threshold` ist `null`, wo `wallet-colors.jsx` das Feld gar nicht schreibt
/// (Stadt-, Meilenstein-, Zeit-, Creator-, Rang-, Koop- und Geheimtrophäen).
/// Die Stufenherleitung dafür steht **nicht** hier, sondern in
/// `progression/domain/value_objects/trophy_tier.dart`: diese Datei liest nur
/// ab, sie entscheidet nichts.
typedef WalletTrophyRecord = ({
  String key,
  String category,
  int? threshold,
  String glyph,
  String labelDe,
  String labelEn,
  String descDe,
  String descEn,
});

/// Alle Trophäen, Reihenfolge wie in der Quelle.
const List<WalletTrophyRecord> walletTrophyRecords = <WalletTrophyRecord>[
$rows];
''';
}

String _renderWalletCities(String source, _Report report) {
  final cities = _JsLiteral.read(source, 'window.WalletCities');
  if (cities is! Map<String, Object?>) {
    _fail('wallet-colors.jsx: `window.WalletCities` ist keine Abbildung.');
  }
  final fallback = _JsLiteral.read(source, 'window.WalletCityDefault');
  if (fallback is! Map<String, Object?>) {
    _fail('wallet-colors.jsx: `window.WalletCityDefault` ist keine Abbildung.');
  }
  final order = _JsLiteral.read(source, 'window.WalletCityOrder');
  if (order is! List<Object?>) {
    _fail('wallet-colors.jsx: `window.WalletCityOrder` ist keine Liste.');
  }

  final rows = StringBuffer();
  for (final entry in cities.entries) {
    rows.writeln('  ${_walletCityRecord(entry.key, entry.value)},');
  }

  final orderKeys = <String>[];
  for (final raw in order) {
    if (raw is! String) {
      _fail('wallet-colors.jsx: WalletCityOrder enthält einen Nicht-Text.');
    }
    orderKeys.add(raw);
  }

  final withoutPalette = orderKeys
      .where((k) => !cities.containsKey(k))
      .toList();
  final withoutOrder = cities.keys
      .where((k) => !orderKeys.contains(k))
      .toList();

  report
    ..note('wallet-colors.jsx: ${cities.length} Städte übernommen.')
    ..note('wallet-colors.jsx: Regalreihenfolge ${orderKeys.join(', ')}.');
  if (withoutPalette.isNotEmpty) {
    report.note(
      'wallet-colors.jsx: in der Reihenfolge, aber ohne Palette: '
      '${withoutPalette.join(', ')}.',
    );
  }
  if (withoutOrder.isNotEmpty) {
    report.note(
      'wallet-colors.jsx: mit Palette, aber nicht in der Reihenfolge: '
      '${withoutOrder.join(', ')}.',
    );
  }

  return '''
${_fileHeaderComment('wallet-colors.jsx')}
/// Ein Text in beiden Grundsprachen.
typedef WalletCityText = ({String de, String en});

/// Die Ausstattung eines Bandes im Bücherregal, wörtlich wie in der Quelle.
///
/// `key` ist der Quellschlüssel, kleingeschrieben und **mit** Umlaut
/// (`münchen`). Er ist hier absichtlich nicht auf die Vergleichsform gebracht:
/// diese Datei schreibt ab, sie normalisiert nicht. Wer einen Fakt einem Band
/// zuordnet, geht über `collection/domain/library_city_key.dart`, und dort
/// steht auch, warum die Zuordnung nicht so läuft wie in der Quelle.
typedef WalletCityRecord = ({
  String key,
  WalletCityText name,
  String initial,
  int bandNo,
  WalletCityText region,
  String color,
  String colorDk,
  String colorLt,
  String accent,
});

/// Alle Städte mit eigener Palette, Reihenfolge wie im Quellobjekt.
///
/// Für das Regal gilt [walletCityOrder], auch wenn beide heute gleich sind.
const List<WalletCityRecord> walletCityRecords = <WalletCityRecord>[
$rows];

/// Die Ausstattung einer Stadt ohne eigenen Eintrag,
/// `window.WalletCityDefault`.
///
/// `bandNo` ist dort `0` und heißt „keine Nummer“. Der Name `?` ist ein
/// Platzhalter und gehört nie auf den Bildschirm, siehe `LibraryVolume.nameIn`.
const WalletCityRecord walletCityDefault = ${_walletCityRecord('', fallback, fallback: true)};

/// Die Reihenfolge der Bände im Regal, `window.WalletCityOrder`.
///
/// Städte, die hier fehlen, hängt die Quelle hinten an
/// (`walletCitiesWithFacts`). Die Nummer auf dem Buchrücken steht trotzdem als
/// `bandNo` an der Stadt und wird nicht aus dieser Liste gezählt.
const List<String> walletCityOrder = <String>[
${orderKeys.map((k) => '  ${_dartString(k)},\n').join()}];
''';
}

String _renderWalletCategories(String source, _Report report) {
  final cats = _JsLiteral.read(source, 'window.WalletCats');
  if (cats is! Map<String, Object?>) {
    _fail('wallet-colors.jsx: `window.WalletCats` ist keine Abbildung.');
  }
  final order = _JsLiteral.read(source, 'window.WalletCatOrder');
  if (order is! List<Object?>) {
    _fail('wallet-colors.jsx: `window.WalletCatOrder` ist keine Liste.');
  }

  final rows = StringBuffer();
  for (final MapEntry<String, Object?> entry in cats.entries) {
    final Object? raw = entry.value;
    if (raw is! Map<String, Object?>) {
      _fail(
        'wallet-colors.jsx: Kapitel-Eintrag "${entry.key}" ist kein Objekt.',
      );
    }
    final key = raw['key'];
    final short = raw['short'];
    final glyph = raw['glyph'];
    final color = raw['color'];
    final dark = raw['dk'];
    final category = raw['kategorie'];
    if (key is! String ||
        short is! String ||
        glyph is! String ||
        color is! String ||
        dark is! String ||
        category is! String) {
      _fail('wallet-colors.jsx: unvollständiger Kapitel-Eintrag: $raw');
    }
    // Der Schlüssel steht in der Quelle **zweimal**: als Kartenschlüssel und
    // als Feld `key` im Objekt. Laufen die auseinander, ist eine der beiden
    // Seiten falsch, und niemand könnte sagen welche.
    if (key != entry.key) {
      _fail(
        'wallet-colors.jsx: Kapitel "${entry.key}" trägt innen den Schlüssel '
        '"$key".',
      );
    }
    rows.writeln(
      '  (key: ${_dartString(key)}, '
      'short: ${_dartString(short)}, '
      'glyph: ${_dartString(glyph)}, '
      'color: ${_dartString(color)}, '
      'dark: ${_dartString(dark)}, '
      'category: ${_dartString(category)}),',
    );
  }

  final orderKeys = <String>[];
  for (final raw in order) {
    if (raw is! String) {
      _fail('wallet-colors.jsx: WalletCatOrder enthält einen Nicht-Text.');
    }
    if (!cats.containsKey(raw)) {
      _fail('wallet-colors.jsx: WalletCatOrder nennt "$raw" ohne Eintrag.');
    }
    orderKeys.add(raw);
  }
  if (orderKeys.length != cats.length) {
    _fail(
      'wallet-colors.jsx: ${cats.length} Kapitel, aber '
      '${orderKeys.length} in der Reihenfolge.',
    );
  }

  report.note(
    'wallet-colors.jsx: ${cats.length} Kapitel in der Folge '
    '${orderKeys.join(', ')}.',
  );

  return '''
${_fileHeaderComment('wallet-colors.jsx')}
/// Ein Kapitel eines Reiseführer-Bands, wörtlich wie in der Quelle.
///
/// `category` ist der **deutsche Anzeigename der Quelle** (`kategorie`) und
/// kein Oberflächentext: die Kapitelliste holt ihren Namen über
/// `t('cat.<key>')`. Das Feld steht hier, weil die Quelle es als Rückfall
/// hinschreibt, und `library_chapter_look.dart` sagt, warum dieser Rückfall
/// nicht erreichbar ist.
typedef WalletCategoryRecord = ({
  String key,
  String short,
  String glyph,
  String color,
  String dark,
  String category,
});

/// Alle Kapitel, Reihenfolge wie im Quellobjekt.
///
/// Für die Anzeige gilt [walletCategoryOrder]; beide sind hier gleich, und der
/// Prüflauf des Werkzeugs bricht ab, wenn eines der beiden Löcher bekommt.
const List<WalletCategoryRecord> walletCategoryRecords =
    <WalletCategoryRecord>[
$rows];

/// Die Reihenfolge der Kapitel, `window.WalletCatOrder`.
const List<String> walletCategoryOrder = <String>[
${orderKeys.map((k) => '  ${_dartString(k)},\n').join()}];
''';
}

/// Ein einzelner Städte-Datensatz als Dart-Ausdruck.
///
/// [fallback] ist `WalletCityDefault`: nur dort darf die Region leer sein, weil
/// niemand weiß, wo eine unbekannte Stadt liegt.
String _walletCityRecord(String key, Object? raw, {bool fallback = false}) {
  if (raw is! Map<String, Object?>) {
    _fail('wallet-colors.jsx: Städte-Eintrag "$key" ist kein Objekt.');
  }
  final name = _walletCityText(raw, 'name', key);
  final initial = raw['initial'];
  final region = _walletCityText(raw, 'region', key, mayBeEmpty: fallback);
  final color = raw['color'];
  final colorDk = raw['colorDk'];
  final colorLt = raw['colorLt'];
  final accent = raw['accent'];
  if (initial is! String ||
      color is! String ||
      colorDk is! String ||
      colorLt is! String ||
      accent is! String) {
    _fail('wallet-colors.jsx: unvollständiger Städte-Eintrag: $raw');
  }
  final bandNo = raw['bandNo'];
  if (bandNo is! num) {
    _fail('wallet-colors.jsx: "bandNo" ist keine Zahl bei "$key".');
  }
  return '(key: ${_dartString(key)}, '
      'name: $name, '
      'initial: ${_dartString(initial)}, '
      'bandNo: ${bandNo.toInt()}, '
      'region: $region, '
      'color: ${_dartString(color)}, '
      'colorDk: ${_dartString(colorDk)}, '
      'colorLt: ${_dartString(colorLt)}, '
      'accent: ${_dartString(accent)})';
}

/// `{ de: '…', en: '…' }` als Dart-Ausdruck, beide Sprachen Pflicht (E-94).
///
/// Streng, wo die Quelle still zurückfällt: `walletCity` liest `v[lang] ||
/// v.de`, ein fehlender englischer Text erschiene dort deutsch.
String _walletCityText(
  Map<String, Object?> city,
  String field,
  String key, {
  bool mayBeEmpty = false,
}) {
  final value = city[field];
  if (value is! Map<String, Object?>) {
    _fail('wallet-colors.jsx: "$key", "$field" ist nicht zweisprachig: $value');
  }
  String read(String language) {
    final text = value[language];
    if (text is! String || (!mayBeEmpty && text.trim().isEmpty)) {
      _fail('wallet-colors.jsx: "$key", "$field" fehlt auf "$language".');
    }
    return _dartString(text);
  }

  return '(de: ${read('de')}, en: ${read('en')})';
}

// ── city-intros.jsx ──────────────────────────────────────────────────────────

/// Ein Satz, der in der App anders lautet als in der PWA.
///
/// Wie die Ergänzung in `app_strings_supplement.dart` eine Notlösung mit
/// eingebautem Ende: das PWA-Repository wird von hier aus nie geändert
/// (CLAUDE.md), und ohne diesen Weg müsste ein entschiedener Text auf eine
/// Änderung dort warten.
class _IntroCorrection {
  const _IntroCorrection({
    required this.slug,
    required this.card,
    required this.field,
    required this.from,
    required this.to,
    required this.reason,
  });

  /// Der Slug der Stadt.
  final String slug;

  /// Die Karte, ab 1.
  final int card;

  /// Das Feld der Quelle, etwa `body` oder `bodyEn`.
  final String field;

  /// Der Wortlaut der PWA.
  final String from;

  /// Der entschiedene Wortlaut.
  final String to;

  /// Wer das wo entschieden hat.
  final String reason;
}

const _introCorrections = <_IntroCorrection>[
  _IntroCorrection(
    slug: 'muenchen',
    card: 1,
    field: 'body',
    from:
        'Gegründet 1158 an der Isar, groß geworden unter 700 Jahren '
        'Wittelsbachern, heute Heimat von BMW und Siemens.',
    to:
        '1158 zum ersten Mal erwähnt, groß geworden an der Isar unter '
        '700 Jahren Wittelsbachern.',
    reason: 'J92, Janek, 22.12.2026',
  ),
  _IntroCorrection(
    slug: 'muenchen',
    card: 1,
    field: 'bodyEn',
    from:
        'Founded on the river Isar in 1158, it grew big under the '
        'Wittelsbach dynasty, which ruled for 700 years, and is home to BMW '
        'and Siemens today.',
    to:
        'First mentioned in 1158, it grew big on the river Isar under the '
        'Wittelsbach dynasty, which ruled for 700 years.',
    reason: 'J92, Janek, 22.12.2026',
  ),
];

/// [card] mit den entschiedenen Sätzen aus [_introCorrections].
Map<String, Object?> _correctIntroCard(
  Map<String, Object?> card,
  String slug,
  int number,
  _Report report,
) {
  final corrected = Map<String, Object?>.of(card);
  for (final entry in _introCorrections) {
    if (entry.slug != slug || entry.card != number) {
      continue;
    }
    final where = '$slug, Karte $number, "${entry.field}"';
    final text = corrected[entry.field];
    if (text is! String || !text.contains(entry.from)) {
      _fail(
        'city-intros.jsx: $where trägt den Satz nicht mehr, den die App '
        'ersetzt (${entry.reason}). Den Eintrag in _introCorrections prüfen, '
        'und löschen, wenn die PWA den neuen Wortlaut hat.',
      );
    }
    corrected[entry.field] = text.replaceFirst(entry.from, entry.to);
    report.note('city-intros.jsx: $where weicht ab, ${entry.reason}.');
  }
  return corrected;
}

/// Baut `city_intros.g.dart` aus `window.CITY_INTROS`, P43.
///
/// Der Schlüssel ist der `slug` der Quelle, derselbe wie in `public.cities`.
/// Der deutsche Name, unter dem die Quelle die Stadt führt, entfällt.
///
/// **Streng, wo die Quelle still zurückfällt.** Dort liest `titleEn || title`
/// einen fehlenden englischen Text als deutschen. Hier bricht der Lauf ab, also
/// kann ein englischer Nutzer keinen deutschen Absatz sehen.
///
/// Vom Bild kommt nur, **ob** die Karte eines hat (P95): die Datei und der
/// ganze Nachweis liegen in der App, `lib/features/city/application/
/// city_pictures.dart`. Adresse und Kurznachweis der Quelle entfallen, weil
/// sie unvollständig sind und nicht mehr zu jedem Bild passen.
///
/// Nicht übernommen: `emoji` (die Quelle zeigt es nicht) und `meta`.
String _renderCityIntros(String source, _Report report) {
  final value = _JsLiteral.read(source, 'window.CITY_INTROS');
  if (value is! Map<String, Object?> || value.isEmpty) {
    _fail('city-intros.jsx: `window.CITY_INTROS` ist keine Abbildung.');
  }

  final rows = StringBuffer();
  final slugs = <String>{};
  var cards = 0;
  var images = 0;
  for (final entry in value.entries) {
    final city = entry.value;
    if (city is! Map<String, Object?>) {
      _fail('city-intros.jsx: "${entry.key}" ist kein Objekt.');
    }
    final slug = _introText(city, 'slug', entry.key);
    if (!slugs.add(slug)) {
      _fail('city-intros.jsx: der Slug "$slug" kommt zweimal vor.');
    }
    final list = city['cards'];
    if (list is! List<Object?> || list.isEmpty) {
      _fail('city-intros.jsx: "$slug" hat keine Karten.');
    }
    rows.writeln(
      '  ${_dartString(slug)}: CityIntro(slug: ${_dartString(slug)}, '
      'cards: <CityIntroCard>[',
    );
    for (var i = 0; i < list.length; i++) {
      final raw = list[i];
      final where = '$slug, Karte ${i + 1}';
      if (raw is! Map<String, Object?>) {
        _fail('city-intros.jsx: $where ist kein Objekt.');
      }
      final card = _correctIntroCard(raw, slug, i + 1, report);
      if ((card['isWelcome'] == true) != (i == 0)) {
        _fail(
          'city-intros.jsx: $where, genau die erste Karte muss die '
          'Willkommenskarte sein.',
        );
      }
      final hasPicture = _introHasPicture(card['image'], where);
      cards++;
      if (hasPicture) {
        images++;
      }
      final gradient = card['gradient'];
      if (gradient is! List<Object?> || gradient.length != 2) {
        _fail('city-intros.jsx: $where, "gradient" braucht zwei Farben.');
      }
      rows.writeln(
        'CityIntroCard('
        'title: ${_introPair(card, 'title', where)}, '
        'body: ${_introPair(card, 'body', where)}, '
        '${i == 0 ? '' : 'chapter: ${_introPair(card, 'chapter', where)}, '
                  'number: ${_dartString(_introText(card, 'num', where))}, '}'
        'gradientStart: ${_introColor(gradient[0], where)}, '
        'gradientEnd: ${_introColor(gradient[1], where)}, '
        '${hasPicture ? 'pictureId: ${_dartString('${slug}_${i + 1}')}, ' : ''}'
        '),',
      );
    }
    rows.writeln('],),');
  }

  report.note(
    'city-intros.jsx: ${slugs.length} Städte, $cards Karten, $images Bilder.',
  );

  return '''
${_fileHeaderComment('city-intros.jsx')}
import 'package:fact_app/features/city/domain/entities/city_intro.dart';

/// Das Stadt-Intro je Slug.
const Map<String, CityIntro> cityIntrosBySlug = <String, CityIntro>{
$rows};
''';
}

/// Ein Pflichttext aus [fields].
String _introText(Map<String, Object?> fields, String key, String where) {
  final value = fields[key];
  if (value is! String || value.trim().isEmpty) {
    _fail('city-intros.jsx: $where, "$key" fehlt oder ist leer.');
  }
  return value;
}

/// [key] auf Deutsch und `<key>En` auf Englisch, beide Pflicht.
String _introPair(Map<String, Object?> card, String key, String where) =>
    'CityIntroText('
    'de: ${_dartString(_introText(card, key, where))}, '
    'en: ${_dartString(_introText(card, '${key}En', where))})';

String _introColor(Object? value, String where) {
  if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
    _fail('city-intros.jsx: $where, "gradient" trägt keine Farbe: $value');
  }
  return '0xFF${value.substring(1).toUpperCase()}';
}

/// Ob die Karte ein eigenes Bild hat oder nur den Verlauf.
bool _introHasPicture(Object? value, String where) {
  if (value == null) {
    return false;
  }
  if (value is! Map<String, Object?>) {
    _fail('city-intros.jsx: $where, "image" ist kein Objekt.');
  }
  if (value['source'] == 'gradient') {
    return false;
  }
  _introText(value, 'url', where);
  return true;
}

// ── Gemeinsames ──────────────────────────────────────────────────────────────

String _fileHeaderComment(
  String sourceFile, {
  String directory = '02_Frontend/app',
}) =>
    '''
// ERZEUGT von tool/generate_curated_data.dart aus
// $directory/$sourceFile. Nicht von Hand bearbeiten.
//
// Drift prüfen: dart run tool/generate_curated_data.dart --check
// Neu erzeugen: dart run tool/generate_curated_data.dart
''';

String _dartString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      // Ohne diese Zeile lässt ein rohes `\r` in der Quelle ein Dart-Literal
      // entstehen, das über eine Zeile hinausreicht: kein gültiges
      // einzeiliges Dart und ein Fall für `_formatFiles`, der erst nach
      // `_writeFiles` läuft, siehe dort.
      .replaceAll('\r', r'\r')
      .replaceAll('\n', r'\n')
      .replaceAll(r'$', r'\$');
  return "'$escaped'";
}

/// Zahlen kommen als `double` heraus, damit `latitude` und `longitude` nicht
/// je nach Schreibweise in der Quelle einmal `int` und einmal `double` sind.
String _dartDouble(num value) {
  final text = value.toString();
  return text.contains('.') || text.contains('e') ? text : '$text.0';
}

void _writeFiles(Map<String, String> files) {
  for (final entry in files.entries) {
    final file = File(entry.key);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(entry.value);
  }
}

/// Formatiert [files] in einer temporären Kopie und schreibt sie erst danach
/// an ihren echten Ort in `lib/`.
///
/// **Die Reihenfolge ist die Behebung, nicht nur eine Randnotiz.** Vorher
/// schrieb `_writeFiles` zuerst nach `lib/`, und `_formatFiles` lief erst
/// danach darüber. Scheiterte das Format, etwa weil `_dartString` ein
/// Steuerzeichen durchgelassen hat, stand die kaputte Datei bereits im
/// Arbeitsverzeichnis, obwohl das Werkzeug mit Exit-Code 1 abbrach. Jetzt
/// scheitert das Formatieren, solange nur die temporäre Kopie existiert, und
/// `lib/` bleibt unangetastet.
void _writeAndFormat(Map<String, String> files) {
  final temp = Directory.systemTemp.createTempSync('fact_curated_write');
  try {
    final tempFiles = <String, File>{};
    for (final entry in files.entries) {
      final name = entry.key.split('/').last;
      tempFiles[entry.key] = File('${temp.path}${Platform.pathSeparator}$name')
        ..writeAsStringSync(entry.value);
    }

    _formatFiles(tempFiles.values.map((file) => file.path).toList());

    _writeFiles(<String, String>{
      for (final entry in tempFiles.entries)
        entry.key: entry.value.readAsStringSync(),
    });
  } finally {
    temp.deleteSync(recursive: true);
  }
}

/// Lässt `dart format` über die erzeugten Dateien laufen, wie
/// `generate_i18n.dart`: das Gate formatiert auch erzeugten Code.
void _formatFiles(List<String> paths) {
  final result = Process.runSync(Platform.resolvedExecutable, [
    'format',
    ...paths,
  ]);
  if (result.exitCode != 0) {
    stderr
      ..writeln('dart format ist auf den erzeugten Dateien gescheitert:')
      ..writeln(result.stdout)
      ..writeln(result.stderr);
    exit(1);
  }
}

/// Vergleicht die Dateien im Repository mit dem, was die Quelle gerade ergibt.
///
/// Über eine formatierte Kopie im Temp-Verzeichnis, aus demselben Grund wie in
/// `generate_i18n.dart`: `dart format` ändert mehr als Leerraum.
List<String> _findDrift(Map<String, String> files) {
  final temp = Directory.systemTemp.createTempSync('fact_curated_check');
  try {
    final candidates = <String, File>{};
    for (final entry in files.entries) {
      final name = entry.key.split('/').last;
      final candidate = File('${temp.path}${Platform.pathSeparator}$name')
        ..writeAsStringSync(entry.value);
      candidates[entry.key] = candidate;
    }
    _formatFiles(candidates.values.map((f) => f.path).toList());

    final drifted = <String>[];
    for (final entry in candidates.entries) {
      final current = File(entry.key);
      if (!current.existsSync()) {
        drifted.add(entry.key);
        continue;
      }
      if (_lineEndings(current.readAsStringSync()) !=
          _lineEndings(entry.value.readAsStringSync())) {
        drifted.add(entry.key);
      }
    }
    return drifted;
  } finally {
    temp.deleteSync(recursive: true);
  }
}

/// `core.autocrlf` steht in diesem Repository auf `true`; verglichen wird auf
/// LF normalisiert.
String _lineEndings(String value) => value.replaceAll('\r\n', '\n');

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}

// ── Ein winziger Leser für JS-Objektliterale ─────────────────────────────────
//
// Die kuratierten Dateien sind JSON-nah, aber kein JSON: Schlüssel stehen
// teils ohne Anführungszeichen, Zeichenketten teils in einfachen, es gibt
// Zeilen- und Blockkommentare und abschließende Kommata. `jsonDecode` scheitert
// an jedem dieser Punkte. Dieser Leser deckt genau das ab, was in
// `hunt-hotspots.js`, `hunt-routes.jsx`, `wallet-colors.jsx` und
// `damals-heute.jsx` vorkommt, und **wirft** bei allem anderen, statt zu raten.

/// Liest das Objektliteral hinter einer Zuweisung wie `window.HUNT_HOTSPOTS =`.
class _JsLiteral {
  _JsLiteral(this._source, this._index);

  final String _source;
  int _index;

  /// Findet [assignment] und liest den Wert dahinter.
  ///
  /// **Übergeht Fundstellen in Kommentaren.** Steht `window.HUNT_HOTSPOTS`
  /// in einer `//`-Zeile oder einem `/* */`-Block oberhalb der echten
  /// Zuweisung, fände ein bloßes `indexOf` den Kommentar zuerst, das `=`
  /// dahinter gehörte oft noch zu einer anderen Zeile, und das Ergebnis wäre
  /// ein stilles „0 Hotspots" statt eines Abbruchs.
  static Object? read(String source, String assignment) {
    var at = source.indexOf(assignment);
    while (at >= 0 && _isInsideComment(source, at)) {
      at = source.indexOf(assignment, at + assignment.length);
    }
    if (at < 0) {
      _fail('Zuweisung nicht gefunden (nur in Kommentaren?): $assignment');
    }
    final equals = source.indexOf('=', at + assignment.length);
    if (equals < 0) {
      _fail('Kein `=` hinter $assignment.');
    }
    return _JsLiteral(source, equals + 1)._value();
  }

  /// Grobe, aber für die kuratierten Dateien ausreichende Prüfung: steht
  /// [index] in einem `//`-Rest der Zeile oder in einem offenen `/* */`?
  static bool _isInsideComment(String source, int index) {
    final lineStart = source.lastIndexOf('\n', index) + 1;
    final lineComment = source.indexOf('//', lineStart);
    if (lineComment >= 0 && lineComment < index) {
      return true;
    }
    final blockStart = source.lastIndexOf('/*', index);
    if (blockStart < 0) {
      return false;
    }
    final blockEnd = source.indexOf('*/', blockStart);
    return blockEnd < 0 || blockEnd > index;
  }

  Object? _value() {
    _skipIrrelevant();
    if (_index >= _source.length) {
      _fail('Unerwartetes Ende der Datei.');
    }
    final c = _source[_index];
    if (c == '{') {
      return _object();
    }
    if (c == '[') {
      return _array();
    }
    if (c == '"' || c == "'" || c == '`') {
      return _string();
    }
    if (_source.startsWith('true', _index)) {
      _index += 4;
      return true;
    }
    if (_source.startsWith('false', _index)) {
      _index += 5;
      return false;
    }
    if (_source.startsWith('null', _index)) {
      _index += 4;
      return null;
    }
    return _number();
  }

  Map<String, Object?> _object() {
    final result = <String, Object?>{};
    _index++; // {
    while (true) {
      _skipIrrelevant();
      if (_index >= _source.length) {
        _fail('Objekt nicht geschlossen.');
      }
      if (_source[_index] == '}') {
        _index++;
        return result;
      }
      final key = _source[_index] == '"' || _source[_index] == "'"
          ? _string()
          : _identifier();
      _skipIrrelevant();
      if (_index >= _source.length || _source[_index] != ':') {
        _fail('Kein `:` nach dem Schlüssel "$key".');
      }
      _index++;
      // Ein doppelter Schlüssel überschriebe sonst still den ersten Eintrag,
      // und die erzeugte Tabelle hätte lautlos eine Stadt bzw. einen Hotspot
      // weniger, als die Quelle wirklich trägt.
      if (result.containsKey(key)) {
        _fail('Doppelter Schlüssel "$key".');
      }
      result[key] = _value();
      _skipIrrelevant();
      if (_index < _source.length && _source[_index] == ',') {
        _index++;
      }
    }
  }

  List<Object?> _array() {
    final result = <Object?>[];
    _index++; // [
    while (true) {
      _skipIrrelevant();
      if (_index >= _source.length) {
        _fail('Liste nicht geschlossen.');
      }
      if (_source[_index] == ']') {
        _index++;
        return result;
      }
      result.add(_value());
      _skipIrrelevant();
      if (_index < _source.length && _source[_index] == ',') {
        _index++;
      }
    }
  }

  String _string() {
    final quote = _source[_index];
    _index++;
    final buffer = StringBuffer();
    while (_index < _source.length) {
      final c = _source[_index];
      if (c == r'\') {
        _index++;
        if (_index >= _source.length) {
          break;
        }
        final escaped = _source[_index];
        buffer.write(switch (escaped) {
          'n' => '\n',
          't' => '\t',
          'r' => '\r',
          _ => escaped,
        });
        _index++;
        continue;
      }
      if (c == quote) {
        _index++;
        return buffer.toString();
      }
      buffer.write(c);
      _index++;
    }
    _fail('Zeichenkette nicht geschlossen.');
  }

  String _identifier() {
    final start = _index;
    while (_index < _source.length &&
        _identifierChar.hasMatch(_source[_index])) {
      _index++;
    }
    if (start == _index) {
      _fail('Schlüssel erwartet an Position $_index.');
    }
    return _source.substring(start, _index);
  }

  /// Was in einem unquotierten Objektschlüssel stehen darf.
  ///
  /// **Der Bereich hinter `_$` ist nötig, gemessen:** `window.WalletCities`
  /// beginnt mit dem Schlüssel `münchen:`. Mit nur `[A-Za-z0-9_$]` nimmt der
  /// Leser das `m`, bricht beim `ü` ab und meldet „Kein `:` nach dem Schlüssel
  /// "m"". Laut, nicht still: der Leser rät nicht.
  ///
  /// JavaScript erlaubt in einem Bezeichner beliebige Unicode-Buchstaben.
  /// Aufgenommen ist bewusst nur `U+00C0` bis `U+024F`, also Latin-1-Zusatz und
  /// Latin Extended-A/B: das deckt ä, ö, ü, ß und die Akzente der romanischen
  /// Sprachen ab, in denen die Städtedaten liegen. Alles darüber wirft weiter,
  /// weil ein Schlüssel in kyrillischer oder griechischer Schrift in diesen
  /// Dateien ein Fehler wäre und keine Erweiterung.
  static final RegExp _identifierChar = RegExp(r'[A-Za-z0-9_$À-ɏ]');

  num _number() {
    final start = _index;
    while (_index < _source.length &&
        RegExp('[-+0-9.eE]').hasMatch(_source[_index])) {
      _index++;
    }
    final text = _source.substring(start, _index);
    final parsed = num.tryParse(text);
    if (parsed == null) {
      _fail('Keine Zahl: "$text"');
    }
    return parsed;
  }

  /// Überspringt Leerraum, `//`-Zeilen und `/* */`-Blöcke.
  void _skipIrrelevant() {
    while (_index < _source.length) {
      final c = _source[_index];
      if (c == ' ' || c == '\n' || c == '\r' || c == '\t') {
        _index++;
        continue;
      }
      if (_source.startsWith('//', _index)) {
        final end = _source.indexOf('\n', _index);
        _index = end < 0 ? _source.length : end + 1;
        continue;
      }
      if (_source.startsWith('/*', _index)) {
        final end = _source.indexOf('*/', _index);
        _index = end < 0 ? _source.length : end + 2;
        continue;
      }
      return;
    }
  }
}
