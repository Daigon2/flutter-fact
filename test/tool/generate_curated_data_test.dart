// Prüft tool/generate_curated_data.dart über eine eigene, winzige
// Ersatz-PWA in einem temporären Verzeichnis, nach dem Vorbild von
// `bake_map_style_test.dart`.
//
// **Warum keine echte PWA.** `HANDOFF.md` verlangt ausdrücklich, dass
// `flutter test` auch ohne Zugang zum Lese-Repository durchläuft: „Ohne
// Zugang dorthin bricht es mit einer Anleitung ab, und `flutter test` läuft
// trotzdem durch." Ein Test, der die echte `hunt-hotspots.js` braucht, würde
// genau das verletzen. Die Ersatzdatei hier ist frei erfunden und hat keine
// Verbindung zur echten Datenpflege.
//
// Die Registrierung trägt mehrere Quellen, und `main()` in
// `generate_curated_data.dart` verlangt **jede** registrierte Quelldatei,
// bevor es überhaupt zu rendern anfängt. Ein Test, der nur
// `hunt-hotspots.js` in die Ersatz-PWA schreibt, bricht deshalb mit
// Exit-Code 2 ab, auch wenn er mit den anderen nichts zu tun hat. `setUp`
// schreibt deshalb für **jede** Quelle einen minimalen gültigen
// Standardinhalt; ein Test überschreibt gezielt die eine Datei, deren
// Verhalten er prüft, und lässt die anderen auf dem Standard.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory pwa;
  late Directory project;

  const validSource = '''
window.HUNT_HOTSPOTS = {
  "Teststadt": [
    { name: "Marktplatz", lat: 48.1, lng: 11.5, density: "hoch" }
  ]
};
''';

  // „München“ steht im Städteblock unten, damit ist die Stadt bekannt.
  const validTourStarts = '''
window.TOUR_STARTS = {
  München: [
    { id: 'muc-eins', emoji: '🏰', lat: 48.1373, lng: 11.5755, name: { de: 'Marktplatz', en: "St Peter's Square" } },
  ],
};
''';

  // Die eigene Quelle dieses Repositorys, `tool/highlights.js` (P133).
  const validHighlights = '''
window.TOUR_HIGHLIGHTS = {
  München: [
    { name: 'Frauenkirche', wikidata: 'Q1', lat: 48.1386, lng: 11.5735, languages: 40, confirmed: false },
  ],
};
''';

  const validTrophyBlock = '''
window.WalletTrophies = [
  { key: 'chronist', cat: 'hist', threshold: 10, glyph: '§',
    label_de: 'Chronist', label_en: 'Chronicler',
    desc_de: '10 Fakten gesammelt', desc_en: '10 facts collected' },
];
''';

  // Der Städteblock der Ersatzdatei. **Der Schlüssel `münchen` steht hier mit
  // Absicht**: unquotierte Objektschlüssel mit Umlaut sind der Grund, warum
  // `_identifier()` mehr als `[A-Za-z0-9_$]` lesen muss.
  const validCityBlock = '''
window.WalletCities = {
  münchen: {
    name: { de: 'München', en: 'Munich' }, initial: 'M', bandNo: 1,
    region: { de: 'Bayern · Hauptstadt', en: 'Bavaria · Capital' },
    color: '#1E5FAD', colorDk: '#0D3A6B', colorLt: '#3B82F6', accent: '#3B82F6',
  },
};
window.WalletCityDefault = {
  name: { de: '?', en: '?' }, initial: '?', bandNo: 0, region: { de: '', en: '' },
  color: '#5C4A30', colorDk: '#3D3020', colorLt: '#A08860', accent: '#A08860',
};
window.WalletCityOrder = ['münchen'];
''';

  // Der Kapitelblock der Ersatzdatei. Dritter Block in derselben Quelle,
  // siehe den Kommentar an `writeWalletColors`.
  const validCategoryBlock = '''
window.WalletCats = {
  hist: { key: 'hist', short: 'Hist.', glyph: '§', color: '#E8380D', dk: '#A82508', kategorie: 'Historisch' },
};
window.WalletCatOrder = ['hist'];
''';

  // Die dritte Quelldatei, `city-intros.jsx`.
  const validIntros = '''
window.CITY_INTROS = {
  "Teststadt": {
    "slug": "teststadt",
    "cards": [
      { "isWelcome": true, "title": "Teststadt", "titleEn": "Test City",
        "gradient": ["#1a3a5c", "#4a7fa5"],
        "body": "Hallo", "bodyEn": "Hello",
        "image": { "source": "wikimedia", "url": "https://example.org/a.jpg",
          "credit": "Jemand · CC BY 2.0" } },
      { "chapter": "Anfang", "chapterEn": "Start", "num": "1 / 1",
        "isLast": true, "title": "Eins", "titleEn": "One",
        "gradient": ["#000000", "#ffffff"],
        "body": "Text", "bodyEn": "Copy",
        "image": { "source": "gradient", "url": null, "credit": "" } }
    ]
  }
};
''';

  // Jede Änderung landet in einem frischen Verzeichnis, statt eine Datei zu
  // überschreiben (F1). `setUp` hat sie eben erst angelegt, und ein
  // Virenscanner hält sie dann noch eingeblendet: Windows verweigert das
  // Überschreiben mit Fehler 1224, je nach Scanner auch das Löschen.
  final sources = <String, String>{};
  final sourceDirectories = <Directory>[];

  void writeSource(String name, String content) {
    sources[name] = content;
    pwa = Directory.systemTemp.createTempSync('fact_curated_pwa');
    sourceDirectories.add(pwa);
    for (final entry in sources.entries) {
      File(
        '${pwa.path}${Platform.pathSeparator}${entry.key}',
      ).writeAsStringSync(entry.value);
    }
  }

  void writeIntros(String content) => writeSource('city-intros.jsx', content);

  void writeTourStarts(String content) =>
      writeSource('tour-starts.jsx', content);

  // Liegt im Projekt und nicht in der PWA. Die alte Datei wird umbenannt
  // statt überschrieben, aus demselben Grund wie oben.
  void writeHighlights(String content) {
    final file = File('${project.path}/tool/highlights.js');
    file.parent.createSync(recursive: true);
    if (file.existsSync()) {
      final int aside = file.parent.listSync().length;
      file.renameSync('${file.path}.$aside');
    }
    File(file.path).writeAsStringSync(content);
  }

  void writeHotspots(String content) =>
      writeSource('hunt-hotspots.js', content);

  // Die Registrierung liest `wallet-colors.jsx` **zweimal**: einmal für die
  // Trophäen von `progression`, einmal für die Städte von `collection`.
  // Beide Blöcke müssen deshalb in der Ersatzdatei stehen, sonst scheitert
  // der Lauf an der fehlenden Zuweisung, auch wenn der Test mit dem
  // anderen Block nichts zu tun hat. Deshalb setzt diese Funktion den
  // jeweils **anderen** Block auf seinen Standard, und ein Test
  // überschreibt nur den, dessen Verhalten er prüft.
  void writeWalletColors(
    String trophies, {
    String cities = validCityBlock,
    String categories = validCategoryBlock,
  }) {
    writeSource('wallet-colors.jsx', '$trophies\n$cities\n$categories');
  }

  setUp(() {
    sources.clear();
    sourceDirectories.clear();
    project = Directory.systemTemp.createTempSync('fact_curated_project');
    // Standardinhalt für jede registrierte Quelle, siehe Kopf der Datei.
    writeHotspots(validSource);
    writeWalletColors(validTrophyBlock);
    writeIntros(validIntros);
    writeTourStarts(validTourStarts);
    writeHighlights(validHighlights);
  });

  tearDown(() {
    for (final directory in sourceDirectories) {
      directory.deleteSync(recursive: true);
    }
    if (project.existsSync()) {
      project.deleteSync(recursive: true);
    }
  });

  const outputRelativePath =
      'lib/features/challenges/application/generated/hunt_hotspots.g.dart';

  const outputRelativePathTrophies =
      'lib/features/progression/application/generated/wallet_trophies.g.dart';

  File output() => File('${project.path}/$outputRelativePath');

  const outputRelativePathCities =
      'lib/features/collection/application/generated/wallet_cities.g.dart';

  const outputRelativePathCategories =
      'lib/features/collection/application/generated/wallet_categories.g.dart';

  File outputTrophies() => File('${project.path}/$outputRelativePathTrophies');

  File outputCities() => File('${project.path}/$outputRelativePathCities');

  File outputCategories() =>
      File('${project.path}/$outputRelativePathCategories');

  _Run run(List<String> args) =>
      _runTool(project, <String>[...args, '--source', pwa.path]);

  test('erzeugt die Datei, und --check ist danach grün', () {
    writeHotspots(validSource);

    final generate = run(<String>[]);
    expect(
      generate.exitCode,
      0,
      reason: 'stdout: ${generate.stdout}\nstderr: ${generate.stderr}',
    );
    expect(output().existsSync(), isTrue);
    expect(output().readAsStringSync(), contains('Teststadt'));

    final check = run(<String>['--check']);
    expect(
      check.exitCode,
      0,
      reason: 'stdout: ${check.stdout}\nstderr: ${check.stderr}',
    );
  });

  test('--check ist rot, sobald sich die Quelle geändert hat', () {
    writeHotspots(validSource);
    expect(run(<String>[]).exitCode, 0);

    // Ein zweiter Hotspot kommt dazu: die eingecheckte Datei stimmt jetzt
    // nicht mehr mit der (neuen) Quelle überein.
    writeHotspots('''
window.HUNT_HOTSPOTS = {
  "Teststadt": [
    { name: "Marktplatz", lat: 48.1, lng: 11.5, density: "hoch" },
    { name: "Zweiter Platz", lat: 48.2, lng: 11.6, density: "mittel" }
  ]
};
''');

    final check = run(<String>['--check']);
    expect(check.exitCode, isNot(0));
    expect(check.stderr, contains('weichen von der Quelle ab'));
    expect(check.stderr, contains(outputRelativePath));
  });

  group('Startpunkte des Rundgangs (RG3)', () {
    const String starts =
        'lib/features/tours/application/generated/tour_starts.g.dart';

    String city(String entries, {String name = 'München'}) =>
        'window.TOUR_STARTS = {\n  $name: [\n$entries\n  ],\n};\n';

    String spot(
      String id, {
      double lat = 48.1373,
      String name = "{ de: 'Platz', en: 'Square' }",
    }) => "{ id: '$id', emoji: '🏰', lat: $lat, lng: 11.5755, name: $name },";

    void expectRejected(String source, String reason) {
      writeTourStarts(source);
      final result = run(<String>['--only', 'tour-starts.jsx']);
      expect(result.exitCode, isNot(0));
      expect(result.stderr, contains(reason));
      expect(File('${project.path}/$starts').existsSync(), isFalse);
    }

    test('S1: beide Namen kommen an, --check meldet eine Änderung', () {
      expect(run(<String>[]).exitCode, 0);
      expect(
        File('${project.path}/$starts').readAsStringSync(),
        allOf(
          contains('Marktplatz'),
          contains(r"St Peter\'s Square"),
          // P140: Das Emoji der Quelle kommt nicht mit.
          isNot(contains('emoji')),
        ),
      );
      expect(run(<String>['--check']).exitCode, 0);

      writeTourStarts(validTourStarts.replaceFirst('48.1373', '48.1374'));
      final check = run(<String>['--check']);
      expect(check.exitCode, isNot(0));
      expect(check.stderr, contains(starts));
    });

    test('S2: eine doppelte Kennung bricht ab', () {
      expectRejected(
        city('${spot('muc-a')}\n${spot('muc-a', lat: 48.15)}'),
        'muc-a',
      );
    });

    test('S3: ein fehlender Name bricht ab', () {
      expectRejected(
        city(spot('muc-a', name: "{ de: 'Platz' }")),
        'englischer Name',
      );
      expectRejected(
        city(spot('muc-a', name: "{ de: ' ', en: 'Square' }")),
        'deutscher Name',
      );
    });

    test('S4: unter 150 m Abstand bricht ab, 150 m sind genug', () {
      // Ein Grad Breite sind 111.195 m.
      String pair(double meters) => city(
        '${spot('muc-a')}\n${spot('muc-b', lat: 48.1373 + meters / 111195)}',
      );
      expectRejected(pair(149), '149 m');
      writeTourStarts(pair(150.1));
      expect(run(<String>['--only', 'tour-starts.jsx']).exitCode, 0);
    });

    test('S5: eine Stadt, die es nicht gibt, bricht ab', () {
      expectRejected(city(spot('x-a'), name: 'Muenchen'), 'Muenchen');
    });
  });

  group('Highlights des Rundgangs (P133)', () {
    const String highlights =
        'lib/features/tours/application/generated/highlights.g.dart';

    String place(
      int id, {
      String? wikidata,
      int languages = 8,
      String confirmed = 'true',
    }) =>
        "{ name: 'Ort $id', wikidata: '${wikidata ?? 'Q$id'}', lat: 48.13, "
        'lng: 11.57, languages: $languages, confirmed: $confirmed },';

    String city(Iterable<String> places, {String name = 'München'}) =>
        'window.TOUR_HIGHLIGHTS = {\n  $name: [\n${places.join('\n')}\n  ],\n};\n';

    void expectRejected(String source, String reason) {
      writeHighlights(source);
      final result = run(<String>['--only', 'highlights.js']);
      expect(result.exitCode, isNot(0));
      expect(result.stderr, contains(reason));
      expect(File('${project.path}/$highlights').existsSync(), isFalse);
    }

    test('jede Zeile kommt mit Ort, Kennung, Sprachen und Antwort an', () {
      writeHighlights(
        city(<String>[place(1, languages: 77), place(2, confirmed: 'false')]),
      );
      final result = run(<String>[]);
      expect(result.exitCode, 0, reason: result.stderr);
      expect(result.stdout, contains('1 bestätigt, 1 abgelehnt'));
      final String written = File(
        '${project.path}/$highlights',
      ).readAsStringSync();
      expect(
        written,
        allOf(<Matcher>[
          contains("'München': <TourHighlightRecord>["),
          contains("name: 'Ort 1'"),
          contains("wikidataId: 'Q1'"),
          contains('languages: 77'),
          contains('isConfirmed: true'),
          contains('isConfirmed: false'),
          contains('aus\n// tool/highlights.js'),
        ]),
      );
    });

    test('--check meldet Janeks Antwort, bis neu erzeugt ist', () {
      expect(run(<String>[]).exitCode, 0);
      expect(run(<String>['--check']).exitCode, 0);
      writeHighlights(validHighlights.replaceFirst('false', 'true'));
      final check = run(<String>['--check']);
      expect(check.exitCode, isNot(0));
      expect(check.stderr, contains(highlights));
    });

    test('eine Stadt darf keinen, zwei, drei oder sechzig Orte haben', () {
      for (final int count in <int>[0, 2, 3, 60]) {
        writeHighlights(
          city(<String>[for (int i = 1; i <= count; i++) place(i)]),
        );
        final result = run(<String>['--only', 'highlights.js']);
        expect(result.exitCode, 0, reason: '$count: ${result.stderr}');
        expect(result.stdout, contains('$count bestätigt'));
      }
    });

    test('auch ein Ort ohne Wikipedia-Artikel ist erlaubt', () {
      writeHighlights(city(<String>[place(1, languages: 0)]));
      expect(run(<String>['--only', 'highlights.js']).exitCode, 0);
    });

    test('ein unentschiedener Ort bricht ab', () {
      expectRejected(
        city(<String>[place(1, confirmed: 'null')]),
        'noch nicht entschieden',
      );
    });

    test('eine Kennung zweimal, eine krumme Kennung, eine fehlende Antwort und '
        'eine unbekannte Stadt brechen ab', () {
      expectRejected(city(<String>[place(1), place(1)]), 'Q1');
      expectRejected(city(<String>[place(1, wikidata: 'P31')]), 'P31');
      expectRejected(
        city(<String>[place(1).replaceFirst(', confirmed: true', '')]),
        'unvollständiger Eintrag',
      );
      expectRejected(city(<String>[place(1)], name: 'Muenchen'), 'Muenchen');
    });
  });

  group('Drei Funde der Review von Schritt 35', () {
    test(
      'ein doppelter Stadtschlüssel bricht ab, statt still zu überschreiben',
      () {
        // Ohne die Prüfung verschwände „Teststadt" mit dem Wert „A" lautlos,
        // und die erzeugte Tabelle hätte einen Hotspot weniger, als in der
        // Quelle wirklich steht.
        writeHotspots('''
window.HUNT_HOTSPOTS = {
  "Teststadt": [{ name: "A", lat: 1, lng: 1, density: "hoch" }],
  "Teststadt": [{ name: "B", lat: 2, lng: 2, density: "hoch" }]
};
''');

        final result = run(<String>[]);
        expect(result.exitCode, 1);
        expect(result.stderr, contains('Doppelter Schlüssel'));
        expect(output().existsSync(), isFalse);
      },
    );

    test('liest nicht aus einem Kommentar oberhalb der echten Zuweisung', () {
      // Eine Kommentarzeile, die zufällig denselben Zuweisungstext trägt wie
      // der echte Code darunter. Ohne Schutz fände `indexOf` die erste,
      // harmlose Stelle, läse dort ein leeres Objekt und meldete „0 Hotspots"
      // statt abzubrechen oder die echte Zuweisung zu lesen.
      writeHotspots('''
// Alte Fassung: window.HUNT_HOTSPOTS = {};
window.HUNT_HOTSPOTS = {
  "Teststadt": [{ name: "A", lat: 1, lng: 1, density: "hoch" }]
};
''');

      final result = run(<String>[]);
      expect(result.exitCode, 0, reason: result.stderr);
      expect(result.stdout, contains('1 Städte, 1 Hotspots'));
      expect(output().readAsStringSync(), contains("'A'"));
    });

    test('ein \\r im Namen wird escaped, statt eine kaputte Datei zu '
        'hinterlassen', () {
      // Ein rohes `\r` in der Quelle muss `_dartString` maskieren: sonst reicht
      // das Dart-Literal über eine Zeile hinaus, `dart format` scheitert, und
      // die kaputte Datei stünde im Projekt, obwohl das Werkzeug abbricht.
      writeHotspots(
        'window.HUNT_HOTSPOTS = {\n'
        '  "Teststadt": [\n'
        '    { name: "Zeile eins\rZeile zwei", lat: 1, lng: 1, '
        'density: "hoch" }\n'
        '  ]\n'
        '};\n',
      );

      final result = run(<String>[]);
      expect(result.exitCode, 0, reason: result.stderr);
      expect(output().readAsStringSync(), contains(r'Zeile eins\rZeile'));
    });
  });

  group('wallet-colors.jsx: die zweite Quelle der Registrierung', () {
    // Diese Gruppe ist der erste Beweis, ob das Registrierungsmuster aus dem
    // Kopfkommentar von `generate_curated_data.dart` beim zweiten Fall
    // trägt: eine Quelle mehr in `_curatedSources`, eine Render-Funktion,
    // kein zweites Werkzeug. Sie prüft zusätzlich drei Eigenheiten, die
    // `hunt-hotspots.js` nicht hat: eine **Liste** statt einer Abbildung als
    // Top-Level-Wert, ein **optionales** Feld (`threshold`) und Sonderzeichen
    // (`§`, `⌂`, „…"), die der JS-Leser noch nie sehen musste.

    test('erzeugt die Datei aus einer Liste, und --check ist danach grün', () {
      writeWalletColors(validTrophyBlock);

      final generate = run(<String>[]);
      expect(
        generate.exitCode,
        0,
        reason: 'stdout: ${generate.stdout}\nstderr: ${generate.stderr}',
      );
      expect(outputTrophies().existsSync(), isTrue);
      expect(outputTrophies().readAsStringSync(), contains("key: 'chronist'"));

      final check = run(<String>['--check']);
      expect(
        check.exitCode,
        0,
        reason: 'stdout: ${check.stdout}\nstderr: ${check.stderr}',
      );
    });

    test('--check ist rot, sobald sich die Quelle geändert hat', () {
      writeWalletColors(validTrophyBlock);
      expect(run(<String>[]).exitCode, 0);

      writeWalletColors('''
window.WalletTrophies = [
  { key: 'chronist', cat: 'hist', threshold: 10, glyph: '§',
    label_de: 'Chronist', label_en: 'Chronicler',
    desc_de: '10 Fakten gesammelt', desc_en: '10 facts collected' },
  { key: 'zweite', cat: 'hist', threshold: 25, glyph: '§§',
    label_de: 'Meister', label_en: 'Master',
    desc_de: '25 Fakten gesammelt', desc_en: '25 facts collected' },
];
''');

      final check = run(<String>['--check']);
      expect(check.exitCode, isNot(0));
      expect(check.stderr, contains('weichen von der Quelle ab'));
      expect(check.stderr, contains(outputRelativePathTrophies));
    });

    test(
      'Sonderzeichen und typografische Anführungszeichen kommen unverändert an',
      () {
        // Probe für genau die Zeichen, vor denen die Aufgabe warnt: `§`, `⌂`,
        // `☾`, `⚓` und die deutschen Anführungszeichen „…" innerhalb eines
        // einfach gequoteten JS-Strings. Ein Leser, der zeichenweise über
        // UTF-16-Code-Units kopiert, ohne eine Ebene zu unterscheiden, muss
        // damit nichts Besonderes tun; ein Leser, der stattdessen etwa nach
        // Bytes läse, könnte hier stolpern.
        writeWalletColors('''
window.WalletTrophies = [
  { key: 'a', cat: 'hist', threshold: 10, glyph: '§',
    label_de: 'Ein Test', label_en: 'A Test',
    desc_de: '10 „Stadt heute"-Fakten', desc_en: '10 facts' },
  { key: 'b', cat: 'arch', glyph: '⌂',
    label_de: 'Zwei', label_en: 'Two',
    desc_de: 'Zwei', desc_en: 'Two' },
  { key: 'c', cat: 'myth', glyph: '☾',
    label_de: 'Drei', label_en: 'Three',
    desc_de: 'Drei', desc_en: 'Three' },
  { key: 'd', cat: 'city', glyph: '⚓',
    label_de: 'Vier', label_en: 'Four',
    desc_de: 'Vier', desc_en: 'Four' },
];
''');

        final result = run(<String>[]);
        expect(result.exitCode, 0, reason: result.stderr);
        final String written = outputTrophies().readAsStringSync();
        expect(written, contains("glyph: '§'"));
        expect(written, contains("glyph: '⌂'"));
        expect(written, contains("glyph: '☾'"));
        expect(written, contains("glyph: '⚓'"));
        expect(written, contains('10 „Stadt heute"-Fakten'));
      },
    );

    test(
      'threshold fehlt bei Stadt- und Rangtrophäen und wird zu null, nicht 0',
      () {
        writeWalletColors('''
window.WalletTrophies = [
  { key: 'grand_tour', cat: 'city', glyph: '🌍',
    label_de: 'Grand Tour', label_en: 'Grand Tour',
    desc_de: 'Alle Städte', desc_en: 'All cities' },
];
''');

        final result = run(<String>[]);
        expect(result.exitCode, 0, reason: result.stderr);
        expect(
          outputTrophies().readAsStringSync(),
          contains('threshold: null'),
        );
      },
    );

    test('ein doppelter Schlüssel innerhalb eines Eintrags bricht ab', () {
      writeWalletColors('''
window.WalletTrophies = [
  { key: 'a', key: 'b', cat: 'hist', glyph: '§',
    label_de: 'x', label_en: 'x', desc_de: 'x', desc_en: 'x' },
];
''');

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('Doppelter Schlüssel'));
      expect(outputTrophies().existsSync(), isFalse);
    });
  });

  group('wallet-colors.jsx: die Städte, dritter Eintrag auf zweiter Datei', () {
    // Diese Gruppe prüft zwei Dinge: **zwei Einträge auf derselben
    // Quelldatei** und einen unquotierten Objektschlüssel mit Umlaut.

    test('erzeugt die Städte-Datei zusätzlich zu den Trophäen', () {
      final generate = run(<String>[]);
      expect(generate.exitCode, 0, reason: generate.stderr);

      // Dieselbe Quelldatei, zwei Ausgabedateien, zwei Features.
      expect(outputTrophies().existsSync(), isTrue);
      expect(outputCities().existsSync(), isTrue);

      final String written = outputCities().readAsStringSync();
      expect(written, contains("key: 'münchen'"));
      expect(written, contains("name: (de: 'München', en: 'Munich')"));
      expect(written, contains('bandNo: 1'));
      expect(
        written,
        contains(
          "region: (de: 'Bayern · Hauptstadt', en: 'Bavaria · Capital')",
        ),
      );
      // Als Muster und nicht als feste Zeichenkette: `dart format` schreibt
      // eine Liste mit einem Eintrag auf eine Zeile und eine mit fünf auf
      // fünf. In der echten Quelle stehen fünf Städte, in dieser Ersatzdatei
      // eine, und der Test soll von beidem unabhängig sein.
      expect(
        written,
        matches(RegExp(r"walletCityOrder = <String>\[\s*'münchen',?\s*\]")),
      );
      // Die Vorgabe kommt mit, und `bandNo` bleibt dort die 0 der Quelle.
      expect(written, matches(RegExp(r"walletCityDefault = \(\s*key: '',")));
      expect(written, contains('bandNo: 0'));

      expect(run(<String>['--check']).exitCode, 0);
    });

    test('ein Schlüssel mit Umlaut wird gelesen und nicht abgeschnitten', () {
      // Nähme `_identifier()` nur `[A-Za-z0-9_$]`, läse es bei `münchen:` das
      // `m`, bräche beim `ü` ab und meldete „Kein `:` nach dem Schlüssel". Der
      // Beweis, dass es trägt, ist der vollständige Schlüssel in der Ausgabe:
      // ein `key: 'm'` wäre der stille Fehler, den es zu verhindern gilt.
      expect(run(<String>[]).exitCode, 0);
      final String written = outputCities().readAsStringSync();

      expect(written, contains("key: 'münchen'"));
      expect(written, isNot(contains("key: 'm'")));
    });

    test('--check ist rot, sobald sich eine Stadtfarbe geändert hat', () {
      expect(run(<String>[]).exitCode, 0);

      writeWalletColors(
        validTrophyBlock,
        cities: validCityBlock.replaceAll('#1E5FAD', '#000000'),
      );

      final check = run(<String>['--check']);
      expect(check.exitCode, isNot(0));
      expect(check.stderr, contains(outputRelativePathCities));
      // Die Trophäen-Datei stimmt weiter, es darf nur eine abweichen.
      expect(check.stderr, isNot(contains(outputRelativePathTrophies)));
    });

    test('eine fehlende Bandnummer bricht ab, statt 0 zu erfinden', () {
      writeWalletColors(
        validTrophyBlock,
        cities: validCityBlock.replaceAll(' bandNo: 1,', ''),
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('"bandNo" ist keine Zahl'));
      expect(outputCities().existsSync(), isFalse);
    });

    // Jeder unvollständige Text bricht ab, mit Stadt, Feld und Sprache in der
    // Meldung. Die PWA fällt dort still auf Deutsch zurück (`v[lang] || v.de`),
    // und genau so läse ein englischer Nutzer wieder eine deutsche Region.
    for (final (String what, String from, String to, String field, String lang)
        in <(String, String, String, String, String)>[
          ('Name ohne Englisch', ", en: 'Munich'", '', 'name', 'en'),
          ('leerer englischer Name', "'Munich'", "' '", 'name', 'en'),
          ('Name ohne Deutsch', "de: 'München', ", '', 'name', 'de'),
          (
            'Region ohne Englisch',
            ", en: 'Bavaria · Capital'",
            '',
            'region',
            'en',
          ),
          (
            'leere englische Region',
            "'Bavaria · Capital'",
            "''",
            'region',
            'en',
          ),
        ]) {
      test('$what bricht ab und nennt die Stelle', () {
        expect(validCityBlock, contains(from));
        writeWalletColors(
          validTrophyBlock,
          cities: validCityBlock.replaceAll(from, to),
        );

        final result = run(<String>[]);
        expect(result.exitCode, 1);
        expect(result.stderr, contains('"münchen"'));
        expect(result.stderr, contains('"$field"'));
        expect(result.stderr, contains('"$lang"'));
        expect(outputCities().existsSync(), isFalse);
      });
    }

    test('ein Name nur als Text ist die alte Form und bricht ab', () {
      writeWalletColors(
        validTrophyBlock,
        cities: validCityBlock.replaceAll(
          "{ de: 'München', en: 'Munich' }",
          "'München'",
        ),
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('"name" ist nicht zweisprachig'));
      expect(outputCities().existsSync(), isFalse);
    });

    test('eine fehlende Farbe bricht ab', () {
      writeWalletColors(
        validTrophyBlock,
        cities: validCityBlock.replaceAll("accent: '#3B82F6',", ''),
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('unvollständiger Städte-Eintrag'));
    });

    test('eine Stadt in der Reihenfolge ohne Palette wird gemeldet', () {
      // Kein Abbruch: die Quelle filtert eine solche Stadt beim Aufbau des
      // Regals ohnehin heraus. Gemeldet wird es trotzdem, weil es sonst
      // niemandem auffällt.
      writeWalletColors(
        validTrophyBlock,
        cities: validCityBlock.replaceAll(
          "window.WalletCityOrder = ['münchen'];",
          "window.WalletCityOrder = ['münchen', 'gibtsnicht'];",
        ),
      );

      final result = run(<String>[]);
      expect(result.exitCode, 0, reason: result.stderr);
      expect(result.stdout, contains('ohne Palette: gibtsnicht'));
    });
  });
  group('wallet-colors.jsx: die Kapitel, dritter Block derselben Datei', () {
    test('erzeugt die Kapitel-Datei mit Glyph und Farbe', () {
      final generate = run(<String>[]);
      expect(generate.exitCode, 0, reason: generate.stderr);

      final String written = outputCategories().readAsStringSync();
      expect(written, contains("key: 'hist'"));
      expect(written, contains("glyph: '\u00a7'"));
      expect(written, contains("color: '#E8380D'"));
      expect(written, contains("dark: '#A82508'"));
      expect(written, contains("category: 'Historisch'"));

      expect(run(<String>['--check']).exitCode, 0);
    });

    test('ein Kapitel mit abweichendem inneren Schlüssel bricht ab', () {
      // Die Quelle schreibt den Schlüssel zweimal: als Kartenschluessel und
      // als Feld `key`. Laufen die auseinander, könnte niemand sagen, welche
      // Seite falsch ist.
      writeWalletColors(
        validTrophyBlock,
        categories: '''
window.WalletCats = {
  hist: { key: 'historisch', short: 'Hist.', glyph: 'x', color: '#000000', dk: '#000000', kategorie: 'Historisch' },
};
window.WalletCatOrder = ['hist'];
''',
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('trägt innen den Schlüssel'));
      expect(outputCategories().existsSync(), isFalse);
    });

    test('ein Kapitel ohne Eintrag in der Reihenfolge bricht ab', () {
      writeWalletColors(
        validTrophyBlock,
        categories: '''
window.WalletCats = {
  hist: { key: 'hist', short: 'H', glyph: 'x', color: '#000000', dk: '#000000', kategorie: 'Historisch' },
  arch: { key: 'arch', short: 'A', glyph: 'y', color: '#000000', dk: '#000000', kategorie: 'Architektur' },
};
window.WalletCatOrder = ['hist'];
''',
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('in der Reihenfolge'));
    });

    test('eine Reihenfolge mit unbekanntem Schlüssel bricht ab', () {
      writeWalletColors(
        validTrophyBlock,
        categories: validCategoryBlock.replaceAll(
          "window.WalletCatOrder = ['hist'];",
          "window.WalletCatOrder = ['hist', 'gibtsnicht'];",
        ),
      );

      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('ohne Eintrag'));
    });
  });

  group('city-intros.jsx: das Stadt-Intro (P43)', () {
    const outputRelativePathIntros =
        'lib/features/city/application/generated/city_intros.g.dart';
    File outputIntros() => File('${project.path}/$outputRelativePathIntros');

    test('erzeugt beide Sprachen unter dem Slug, --check ist grün', () {
      final generate = run(<String>[]);
      expect(generate.exitCode, 0, reason: generate.stderr);

      final String written = outputIntros().readAsStringSync();
      expect(written, contains("'teststadt': CityIntro("));
      expect(written, contains("de: 'Teststadt', en: 'Test City'"));
      expect(written, contains("number: '1 / 1'"));
      expect(written, contains('gradientStart: 0xFF1A3A5C'));
      // P95: nur die Kennung. Datei und Nachweis liegen in der App.
      expect(written, contains("pictureId: 'teststadt_1'"));
      expect(written, isNot(contains('example.org')));
      expect(written, isNot(contains('Jemand')));
      // Die zweite Karte hat nur einen Verlauf und damit kein Bild.
      expect('pictureId:'.allMatches(written), hasLength(1));

      expect(run(<String>['--check']).exitCode, 0);
    });

    void breaks(String name, String from, String to, String message) {
      test('bricht ab: $name', () {
        expect(validIntros, contains(from));
        writeIntros(validIntros.replaceFirst(from, to));
        final result = run(<String>[]);
        expect(result.exitCode, 1);
        expect(result.stderr, contains(message));
        expect(outputIntros().existsSync(), isFalse);
      });
    }

    breaks('englischer Titel fehlt', '"titleEn": "One",', '', 'titleEn');
    breaks(
      'englischer Text leer',
      '"bodyEn": "Copy"',
      '"bodyEn": " "',
      'bodyEn',
    );
    breaks('Kapitel nur deutsch', '"chapterEn": "Start", ', '', 'chapterEn');
    breaks(
      'Bild ohne Adresse',
      '"url": "https://example.org/a.jpg"',
      '"url": ""',
      'url',
    );
    breaks(
      'erste Karte ist keine Willkommenskarte',
      '"isWelcome": true, ',
      '',
      'Willkommenskarte',
    );
    breaks('Farbe unlesbar', '"#1a3a5c"', '"blau"', 'gradient');

    test('zwei Städte mit demselben Slug brechen ab', () {
      writeIntros(
        validIntros.replaceFirst('window.CITY_INTROS = {', '''
window.CITY_INTROS = {
  "Zweite": { "slug": "teststadt", "cards": [
    { "isWelcome": true, "title": "A", "titleEn": "A",
      "gradient": ["#000000", "#000000"], "body": "A", "bodyEn": "A" } ] },'''),
      );
      final result = run(<String>[]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('teststadt'));
    });

    group('entschiedene Korrektur an München, Karte 1 (P101, J92)', () {
      const oldDe =
          'Gegründet 1158 an der Isar, groß geworden unter 700 Jahren '
          'Wittelsbachern, heute Heimat von BMW und Siemens.';
      const oldEn =
          'Founded on the river Isar in 1158, it grew big under the '
          'Wittelsbach dynasty, which ruled for 700 years, and is home to '
          'BMW and Siemens today.';

      String munich({String de = oldDe, String en = oldEn}) => validIntros
          .replaceFirst('"slug": "teststadt"', '"slug": "muenchen"')
          .replaceFirst('"body": "Hallo"', '"body": "Davor. $de Danach."')
          .replaceFirst('"bodyEn": "Hello"', '"bodyEn": "Before. $en After."');

      test(
        'ersetzt nur den Satz, in beiden Sprachen, und --check ist grün',
        () {
          writeIntros(munich());
          final generate = run(<String>[]);
          expect(generate.exitCode, 0, reason: generate.stderr);

          final String written = outputIntros().readAsStringSync();
          expect(written, contains('Davor. 1158 zum ersten Mal erwähnt'));
          expect(written, contains('Danach.'));
          expect(written, contains('Before. First mentioned in 1158'));
          expect(written, contains('After.'));
          expect(written, isNot(contains('BMW')));
          // Der Lauf sagt, dass er von der Quelle abweicht.
          expect(generate.stdout, contains('muenchen, Karte 1'));
          expect(generate.stdout, contains('J92'));

          expect(run(<String>['--check']).exitCode, 0);
        },
      );

      test('ändert die PWA den Satz, ist der Lauf rot und nennt die '
          'Korrektur', () {
        for (final String source in <String>[
          munich(de: 'Ein ganz neuer Satz.'),
          munich(en: 'A brand new sentence.'),
        ]) {
          writeIntros(source);
          final result = run(<String>['--check']);
          expect(result.exitCode, 1);
          expect(result.stderr, contains('muenchen, Karte 1'));
          expect(result.stderr, contains('_introCorrections'));
        }
      });
    });
  });

  group('--only: eine einzelne Quelle', () {
    test('schreibt und prüft nur diese Quelle', () {
      // Die andere Quelle ist kaputt, und trotzdem läuft dieser Aufruf.
      writeWalletColors('window.WalletTrophies = 1;');
      expect(run(<String>[]).exitCode, 1);

      final generate = run(<String>['--only', 'city-intros.jsx']);
      expect(generate.exitCode, 0, reason: generate.stderr);
      expect(outputTrophies().existsSync(), isFalse);
      expect(run(<String>['--check', '--only', 'city-intros.jsx']).exitCode, 0);
      // Der volle Prüflauf bleibt rot.
      expect(run(<String>['--check']).exitCode, 1);
    });

    test('eine unbekannte Quelle ist ein Fehler und kein leerer Erfolg', () {
      final result = run(<String>['--check', '--only', 'gibtsnicht.jsx']);
      expect(result.exitCode, 2);
      expect(result.stderr, contains('gibtsnicht.jsx'));
    });
  });
}

class _Run {
  const _Run(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;
}

_Run _runTool(Directory project, List<String> args) {
  final result = Process.runSync(
    _dartPath(),
    <String>[
      '${Directory.current.path}/tool/generate_curated_data.dart',
      ...args,
    ],
    workingDirectory: project.path,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  return _Run(
    result.exitCode,
    result.stdout as String,
    result.stderr as String,
  );
}

/// Findet die Dart-Kommandozeile. Unter `flutter test` ist
/// `Platform.resolvedExecutable` der flutter_tester, nicht Dart. Dasselbe
/// Vorgehen wie in `bake_map_style_test.dart` und `check_architecture_test.dart`.
String _dartPath() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    final suffix = Platform.isWindows ? '.exe' : '';
    final candidate = File('$root/bin/cache/dart-sdk/bin/dart$suffix');
    if (candidate.existsSync()) {
      return candidate.path;
    }
  }
  if (Platform.resolvedExecutable.contains('dart-sdk')) {
    return Platform.resolvedExecutable;
  }
  return Platform.isWindows ? 'dart.exe' : 'dart';
}
