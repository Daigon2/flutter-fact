import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die elf Kapitel eines Bands und das zwölfte für Unbekanntes.
void main() {
  Fact factWith({
    required int id,
    String city = 'München',
    String category = 'hist',
  }) => Fact(
    id: FactId(id),
    categoryId: category,
    content: FactText(title: 'Titel $id'),
    city: FactCity(city),
  );

  group('Abbildung', () {
    test('jede Kennung hat ihr Kapitel, nur Natur steht unter Geografie', () {
      // Ausgeschrieben, damit keine Zeile still wegfällt: vor E-78 landeten
      // fünf Kategorien unter Geschichte.
      const Map<String, String> chapters = <String, String>{
        'hist': 'hist',
        'arch': 'arch',
        'myth': 'myth',
        'fun': 'fun',
        'geo': 'geo',
        'nat': 'geo',
        'kul': 'kul',
        'pers': 'pers',
        'kult': 'kult',
        'dark': 'dark',
        'kirche': 'kirche',
        'heute': 'heute',
        'unknown': 'unknown',
      };
      expect(chapters.keys, <String>{
        for (final FactCategory category in FactCategory.values) category.id,
      });
      chapters.forEach((String id, String chapter) {
        expect(libraryCategoryKeyOf(id), chapter, reason: id);
      });
    });

    test('eine fremde oder fehlende Kennung fällt nicht auf Geschichte', () {
      expect(libraryCategoryKeyOf('raumfahrt'), 'unknown');
      expect(libraryCategoryKeyOf(null), 'unknown');
    });
  });

  group('Kapitel eines Bands', () {
    test('immer alle elf, immer in derselben Reihenfolge', () {
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[factWith(id: 1)],
        cityKey: 'muenchen',
        collected: const <int>{},
      );

      expect(
        chapters.map((LibraryChapter c) => c.categoryKey),
        libraryCategoryOrder,
      );
      expect(chapters.length, 11);
    });

    test('„Weitere“ kommt nur dazu, wenn die Stadt so einen Fakt hat', () {
      List<String> keysFor(List<Fact> facts) => <String>[
        for (final LibraryChapter chapter in libraryChaptersOf(
          facts: facts,
          cityKey: 'muenchen',
          collected: const <int>{2},
        ))
          chapter.categoryKey,
      ];

      expect(
        keysFor(<Fact>[
          factWith(id: 1),
          factWith(id: 2, category: 'raumfahrt'),
        ]),
        <String>[...libraryCategoryOrder, 'unknown'],
      );
      expect(
        keysFor(<Fact>[
          factWith(id: 1),
          factWith(id: 2, category: 'raumfahrt', city: 'Rom'),
        ]),
        libraryCategoryOrder,
      );
    });

    test('kein Fakt geht verloren: die Kapitel zählen alle', () {
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[
          for (final (int i, String id) in <String>[
            for (final FactCategory category in FactCategory.values)
              category.id,
            'raumfahrt',
          ].indexed)
            factWith(id: i + 1, category: id),
        ],
        cityKey: 'muenchen',
        collected: const <int>{},
      );

      expect(
        chapters.fold(0, (int sum, LibraryChapter c) => sum + c.total),
        FactCategory.values.length + 1,
      );
    });

    test('gezählt werden Fakten der eigenen Stadt', () {
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[
          factWith(id: 1, category: 'arch'),
          factWith(id: 2, category: 'arch', city: 'Rom'),
        ],
        cityKey: 'muenchen',
        collected: const <int>{1, 2},
      );

      final LibraryChapter arch = chapters.firstWhere(
        (LibraryChapter c) => c.categoryKey == 'arch',
      );
      expect(arch.total, 1);
      expect(arch.collected, 1);
    });

    test('ein leeres Kapitel bleibt in der Liste', () {
      // Die Kapitelliste aus Schritt 47 zeichnet „0 von 12" anders als ein
      // Kapitel, das es nicht gibt.
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[factWith(id: 1, category: 'myth')],
        cityKey: 'muenchen',
        collected: const <int>{},
      );

      final LibraryChapter fun = chapters.firstWhere(
        (LibraryChapter c) => c.categoryKey == 'fun',
      );
      expect(fun.total, 0);
      expect(fun.collected, 0);
      expect(fun.isStarted, isFalse);
    });

    test('angefangen heißt mindestens ein gesammelter Fakt', () {
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[
          factWith(id: 1, category: 'myth'),
          factWith(id: 2, category: 'fun'),
          factWith(id: 3, category: 'fun'),
        ],
        cityKey: 'muenchen',
        collected: const <int>{2},
      );

      expect(chapters.where((LibraryChapter c) => c.isStarted).length, 1);
      // Und das ist der Kern der Kapitelzahl auf dem Cover: gezählt wird, was
      // angefangen ist, nicht was existiert.
      expect(chapters.where((LibraryChapter c) => c.total > 0).length, 2);
    });

    test('ein Fakt ohne Stadt zählt in keinem Kapitel', () {
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: <Fact>[
          Fact(
            id: FactId(1),
            categoryId: 'myth',
            content: const FactText(title: 'Ohne Stadt'),
          ),
        ],
        cityKey: 'muenchen',
        collected: const <int>{1},
      );

      expect(chapters.every((LibraryChapter c) => c.total == 0), isTrue);
    });

    test('Kapitel haben Wertgleichheit', () {
      const LibraryChapter a = LibraryChapter(
        categoryKey: 'hist',
        collected: 1,
        total: 2,
      );
      const LibraryChapter b = LibraryChapter(
        categoryKey: 'hist',
        collected: 1,
        total: 2,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });
}
