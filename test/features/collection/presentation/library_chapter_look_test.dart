import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/presentation/library_chapter_look.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Farben eines Kapitels, seine römische Zahl und seine Seitenzahl.
void main() {
  group('Kapitelfassung', () {
    test('alle elf Kapitel und „Weitere“ haben eine Fassung', () {
      expect(libraryChapterLooks.keys.toSet(), <String>{
        ...libraryCategoryOrder,
        'unknown',
      });
      expect(libraryChapterLooks.length, 12);
    });

    test('die Farben der sechs kommen aus der Reiseführer-Tabelle', () {
      final LibraryChapterLook hist = libraryChapterLookOf('hist');

      expect(hist.glyph, '§');
      expect(hist.color, const Color(0xFFE8380D));
      expect(hist.darkColor, const Color(0xFFA82508));
    });

    test(
      'die Zeichen der sechs sind die des Reiseführers, nicht der Karte',
      () {
        // Der Kommentar der Quelle sagt, warum es die Tabelle gibt: „die
        // Reiseführer-Optik will andere Glyphen als das normale `window.CAT`".
        // Auf der Karte trägt ein Geo-Ballon ein Emoji, hier steht ein Dreieck.
        expect(libraryChapterLookOf('geo').glyph, '△');
        expect(libraryChapterLookOf('heute').glyph, '◉');
        expect(libraryChapterLookOf('myth').glyph, '☾');
      },
    );

    test('die fünf neuen tragen Farbe und Zeichen der Karte', () {
      // Aus `screen-map.jsx:195-208`, weil `WalletCats` sie nicht kennt: der
      // Reiseführer der Quelle hat nur sechs Kapitel, für die fünf neuen gibt
      // es dort keine Optik, die man abschreiben könnte.
      expect(libraryChapterLookOf('kul').color, const Color(0xFFF97316));
      expect(libraryChapterLookOf('pers').glyph, '👤');
      expect(libraryChapterLookOf('kult').color, const Color(0xFFF59E0B));
      expect(libraryChapterLookOf('dark').darkColor, const Color(0xFF1E293B));
      expect(libraryChapterLookOf('kirche').glyph, '⛪');
    });

    test('„Weitere“ ist grau und nicht rot', () {
      expect(libraryChapterLookOf('unknown').color, const Color(0xFF78716C));
      expect(libraryChapterLookOf('unknown').glyph, '📍');
    });

    test('Fassungen haben Wertgleichheit', () {
      expect(libraryChapterLookOf('hist'), libraryChapterLookOf('hist'));
      expect(
        libraryChapterLookOf('hist').hashCode,
        libraryChapterLookOf('hist').hashCode,
      );
      expect(libraryChapterLookOf('hist'), isNot(libraryChapterLookOf('arch')));
    });
  });

  group('Römische Zahlen', () {
    test('die elf, die der Reiseführer braucht', () {
      expect(
        List<int>.generate(
          11,
          (int i) => i + 1,
        ).map(libraryRomanNumeral).toList(),
        <String>[
          'I',
          'II',
          'III',
          'IV',
          'V',
          'VI',
          'VII',
          'VIII',
          'IX',
          'X',
          'XI',
        ],
      );
    });

    test('die Subtraktionsregeln der Tabelle', () {
      // Die vollständige Tabelle der Quelle ist übernommen, obwohl elf Kapitel
      // nur bis XI zählen. Diese Zusicherungen prüfen genau die Einträge, die
      // eine gekürzte Tabelle verlieren würde.
      expect(libraryRomanNumeral(4), 'IV');
      expect(libraryRomanNumeral(9), 'IX');
      expect(libraryRomanNumeral(40), 'XL');
      expect(libraryRomanNumeral(90), 'XC');
      expect(libraryRomanNumeral(400), 'CD');
      expect(libraryRomanNumeral(900), 'CM');
      expect(libraryRomanNumeral(1994), 'MCMXCIV');
      expect(libraryRomanNumeral(2026), 'MMXXVI');
    });

    test('null und darunter ergeben nichts, wie in der Quelle', () {
      expect(libraryRomanNumeral(0), '');
      expect(libraryRomanNumeral(-3), '');
    });
  });

  group('Seitenzahlen', () {
    List<LibraryChapter> chaptersWith(List<int> collected) => <LibraryChapter>[
      for (int i = 0; i < collected.length; i++)
        LibraryChapter(
          categoryKey: libraryCategoryOrder[i],
          collected: collected[i],
          total: collected[i] + 1,
        ),
    ];

    test('das erste Kapitel fängt auf Seite eins an', () {
      expect(libraryChapterStartPages(chaptersWith(<int>[3])), <int>[1]);
    });

    test('gezählt werden nur die gesammelten Fakten', () {
      // 3 gesammelte im ersten Kapitel, also fängt das zweite auf Seite 4 an,
      // obwohl das erste vier Fakten **hat**. Das Buch enthält nur, was
      // gelesen ist.
      expect(libraryChapterStartPages(chaptersWith(<int>[3, 2, 5])), <int>[
        1,
        4,
        6,
      ]);
    });

    test('ein Kapitel ohne gesammelten Fakt verbraucht keine Seite', () {
      expect(libraryChapterStartPages(chaptersWith(<int>[2, 0, 0, 3])), <int>[
        1,
        3,
        3,
        3,
      ]);
    });

    test('ohne alles bleibt jede Seite die erste', () {
      expect(libraryChapterStartPages(chaptersWith(<int>[0, 0, 0])), <int>[
        1,
        1,
        1,
      ]);
    });

    test('eine leere Liste ergibt keine Seiten', () {
      expect(libraryChapterStartPages(<LibraryChapter>[]), isEmpty);
    });

    test('über alle elf Kapitel läuft die Zählung durch', () {
      expect(
        libraryChapterStartPages(
          chaptersWith(<int>[1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]),
        ),
        <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
      );
    });
  });
}
