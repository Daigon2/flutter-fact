import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_type_look.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Typtabelle der Kopfzeile, `02_Frontend/app/puzzle-sheet.jsx:36-48` und
/// `:67-68`.
void main() {
  AppStrings stringsOf([AppLanguage language = AppLanguage.de]) =>
      AppStrings.of(language);

  group('Die Tabelle', () {
    test('trägt genau die Einträge der Quelle, in ihrer Reihenfolge', () {
      expect(puzzleTypeLooks.map((PuzzleTypeLook look) => look.type), <String>[
        'detektiv-zaehlen',
        'inschrift-decoder',
        'foto-beweis',
        'local-fragen',
        'perspektiven',
        'kombi',
        'kompass',
        'verstecktes-detail',
        'klang-sinnes-check',
        'tap-counter',
        'zeitreise',
        'vor-ort',
        'mcq',
        'zaehlen',
        'inschrift',
        'perspektive',
        'sinne',
        'symbologie-check',
        // F5, nicht aus der Quelle.
        'hotspot',
      ]);
    });

    test('Symbol und Schlüssel stehen paarweise zusammen', () {
      // Einzeln festgenagelt und nicht über eine Schleife: ein vertauschtes
      // Paar wäre sonst unsichtbar, und die Kopfzeile zeigte zum Kompass ein
      // Ohr.
      expect(
        <String, (AppSymbol, String)>{
          for (final PuzzleTypeLook look in puzzleTypeLooks)
            look.type: (look.symbol, look.labelKey),
        },
        <String, (AppSymbol, String)>{
          'detektiv-zaehlen': (PlaySymbols.tally, 'puzzle.type.detektiv'),
          'inschrift-decoder': (PlaySymbols.plaque, 'puzzle.type.inschrift'),
          'foto-beweis': (AppSymbols.camera, 'puzzle.type.foto'),
          'local-fragen': (AppSymbols.speechBubble, 'puzzle.type.local'),
          'perspektiven': (AppSymbols.eye, 'puzzle.type.perspektive'),
          'kombi': (PlaySymbols.abacus, 'puzzle.type.kombi'),
          'kompass': (AppSymbols.compass, 'puzzle.type.kompass'),
          'verstecktes-detail': (BookSymbols.magnifier, 'puzzle.type.detail'),
          'klang-sinnes-check': (PlaySymbols.ear, 'puzzle.type.sinnes'),
          'tap-counter': (PlaySymbols.tapFinger, 'puzzle.type.tap'),
          'zeitreise': (PlaySymbols.clockBack, 'puzzle.type.zeitreise'),
          'vor-ort': (AppSymbols.pin, 'puzzle.type.vorort'),
          'mcq': (AppSymbols.questionMark, 'puzzle.type.quiz'),
          'zaehlen': (PlaySymbols.tally, 'puzzle.type.detektiv'),
          'inschrift': (PlaySymbols.plaque, 'puzzle.type.inschrift'),
          'perspektive': (AppSymbols.eye, 'puzzle.type.perspektive'),
          'sinne': (PlaySymbols.ear, 'puzzle.type.sinnes'),
          'symbologie-check': (BookSymbols.magnifier, 'puzzle.type.detail'),
          'hotspot': (PlaySymbols.spot, 'puzzle.type.spot'),
        },
      );
    });

    test('jeder Schlüssel steht in beiden erzeugten Sprachtabellen', () {
      // Ohne diese Zusicherung landet ein umbenannter Schlüssel als nackter
      // Schlüsseltext in der Kopfzeile, derselbe Fehler wie bei
      // `audio.dialog.volumeHint` (E-28). `hasText` und nicht `text()`, weil
      // `text()` im Debug-Lauf mit einem `assert` abbricht und die Meldung
      // dann nicht sagt, welcher Schlüssel fehlt.
      for (final AppLanguage language in AppLanguage.values) {
        for (final PuzzleTypeLook look in puzzleTypeLooks) {
          expect(
            AppStrings.of(language).hasText(look.labelKey),
            isTrue,
            reason: '${look.labelKey} fehlt in ${language.code}',
          );
        }
      }
    });
  });

  test('kein Rätsel nimmt das Zeichen einer Kategorie (P140)', () {
    // Sonst sieht ein Rätsel in der Liste aus wie ein Ballon der Karte.
    expect(
      <AppSymbol>{
        for (final PuzzleTypeLook look in puzzleTypeLooks) look.symbol,
      }.intersection(<AppSymbol>{
        for (final FactCategory category in FactCategory.values)
          category.symbol,
      }),
      isEmpty,
    );
  });

  test('verschiedene Beschriftungen haben verschiedene Zeichen', () {
    final Map<AppSymbol, String> labels = <AppSymbol, String>{};
    for (final PuzzleTypeLook look in puzzleTypeLooks) {
      expect(
        labels.putIfAbsent(look.symbol, () => look.labelKey),
        look.labelKey,
      );
    }
  });

  group('Wertgleichheit eines Eintrags', () {
    // Ohne diese Gruppe überlebt `==` auf `identical` reduziert die ganze
    // Rätsel-Suite (gemessen): die Tabellentests oben
    // vergleichen Tupel und nie zwei `PuzzleTypeLook`
    // gegeneinander.

    test('gleicher Inhalt, verschiedene Instanzen, gleich', () {
      // Absichtlich **nicht** `const`: Dart kanonisiert konstante Objekte,
      // und `expect(const X(…), const X(…))` prüft dann nichts, weil beide
      // Seiten dasselbe Objekt sind. Muster 7 aus „Wie Tests hier blind
      // werden", Vorbild `auth_session_test.dart`.
      final PuzzleTypeLook left = PuzzleTypeLook(
        type: 'kompass',
        symbol: AppSymbols.compass,
        labelKey: 'puzzle.type.kompass',
      );
      final PuzzleTypeLook right = PuzzleTypeLook(
        type: String.fromCharCodes('kompass'.codeUnits),
        symbol: AppSymbols.compass,
        labelKey: String.fromCharCodes('puzzle.type.kompass'.codeUnits),
      );

      expect(identical(left, right), isFalse);
      expect(left, right);
      expect(left.hashCode, right.hashCode);
    });

    test('jedes der drei Felder zählt', () {
      const PuzzleTypeLook base = PuzzleTypeLook(
        type: 'kompass',
        symbol: AppSymbols.compass,
        labelKey: 'puzzle.type.kompass',
      );

      expect(
        base,
        isNot(
          const PuzzleTypeLook(
            type: 'kombi',
            symbol: AppSymbols.compass,
            labelKey: 'puzzle.type.kompass',
          ),
        ),
      );
      expect(
        base,
        isNot(
          const PuzzleTypeLook(
            type: 'kompass',
            symbol: PlaySymbols.abacus,
            labelKey: 'puzzle.type.kompass',
          ),
        ),
      );
      expect(
        base,
        isNot(
          const PuzzleTypeLook(
            type: 'kompass',
            symbol: AppSymbols.compass,
            labelKey: 'puzzle.type.kombi',
          ),
        ),
      );
    });
  });

  group('Auflösung mit Rückfall', () {
    test('ein bekannter Typ bekommt Symbol und übersetzte Beschriftung', () {
      final ({AppSymbol symbol, String label}) meta = puzzleTypeMetaOf(
        'kompass',
        stringsOf(),
      );

      expect(meta.symbol, AppSymbols.compass);
      expect(meta.label, stringsOf().text('puzzle.type.kompass'));
      // Gegenprobe zu einer Abschrift, die den Schlüssel statt des Textes
      // zurückgibt.
      expect(meta.label, isNot('puzzle.type.kompass'));
    });

    test('die Beschriftung folgt der Sprache', () {
      expect(
        puzzleTypeMetaOf('zeitreise', stringsOf(AppLanguage.de)).label,
        'Zeitreise',
      );
      expect(
        puzzleTypeMetaOf('zeitreise', stringsOf(AppLanguage.en)).label,
        'Time travel',
      );
    });

    test('ein unbekannter oder fehlender Typ heißt Quizfrage', () {
      // Ein roher Datenwert wie „neuer-typ“ ist kein Lesetext.
      for (final String? type in <String?>['neuer-typ', null]) {
        expect(puzzleTypeMetaOf(type, stringsOf()), (
          symbol: AppSymbols.questionMark,
          label: 'Quizfrage',
        ));
      }
    });

    test('der Vergleich ist genau und nicht geglättet', () {
      expect(
        puzzleTypeMetaOf('Kompass', stringsOf()).symbol,
        AppSymbols.questionMark,
      );
      expect(
        puzzleTypeMetaOf(' kompass', stringsOf()).symbol,
        AppSymbols.questionMark,
      );
    });
  });
}
