import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/presentation/library_chapter_look.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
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

    test('Zeichen und Farben sind die der Karte (P140)', () {
      // Die Quelle hatte im Buch eigene Zeichen (`§`, `△`, `☾`). Eine Kategorie
      // sieht jetzt überall gleich aus.
      for (final LibraryChapterLook look in libraryChapterLooks.values) {
        final FactCategory category = FactCategory.ofId(look.key);
        expect(look.symbol, category.symbol, reason: look.key);
        expect(look.color, Color(category.colorArgb), reason: look.key);
        expect(look.darkColor, Color(category.darkColorArgb), reason: look.key);
      }
    });

    test('„Weitere“ ist grau und nicht rot', () {
      expect(libraryChapterLookOf('unknown').color, const Color(0xFF78716C));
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
