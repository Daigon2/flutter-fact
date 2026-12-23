import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Blätterfolge des Lesemodus und die Seite darin.
///
/// Die Zahlen in den Erwartungen sind **ausgeschrieben** und lesen keine
/// Konstante der Produktion. Ein Test, der dieselbe Konstante liest, die er
/// prüft, hält jede Änderung für richtig; das ist Muster 18 des
/// Blindheitskatalogs und hat in Schritt 46 eine Mutation überlebt.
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

  group('libraryReaderOrder', () {
    test('nimmt nur gesammelte Fakten', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[factWith(id: 1), factWith(id: 2), factWith(id: 3)],
        cityKey: 'muenchen',
        collected: <int>[1, 3],
      );

      expect(
        order.map((Fact f) => f.id.value),
        <int>[1, 3],
        reason: 'Das Buch enthält, was man gelesen hat.',
      );
    });

    test('nimmt nur Fakten der Stadt', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[
          factWith(id: 1),
          factWith(id: 2, city: 'Rom'),
          factWith(id: 3),
        ],
        cityKey: 'muenchen',
        collected: <int>[1, 2, 3],
      );

      expect(order.map((Fact f) => f.id.value), <int>[1, 3]);
    });

    test('im Kapitel gilt die Folge des Sammelns, nicht die Nummer', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[factWith(id: 412), factWith(id: 7), factWith(id: 99)],
        cityKey: 'muenchen',
        collected: <int>[99, 412, 7],
      );

      expect(order.map((Fact f) => f.id.value), <int>[99, 412, 7]);
    });

    test('J130: die ganze Stadt, Kapitel nach Kapitel', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[
          factWith(id: 1, category: 'kirche'),
          factWith(id: 2, category: 'myth'),
          factWith(id: 3),
          factWith(id: 4, category: 'myth'),
          factWith(id: 5),
          factWith(id: 6, category: 'gibt-es-nicht'),
        ],
        cityKey: 'muenchen',
        // Zuerst gesammelt ist nicht vorn: das Kapitel geht vor.
        collected: <int>[6, 4, 1, 5, 2, 3],
      );

      expect(
        order.map((Fact f) => f.id.value),
        <int>[5, 3, 4, 2, 1, 6],
        reason: 'Geschichte, Mythos, Kirche, dann Weitere.',
      );
    });

    test('Natur steht im Kapitel Geografie', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[
          factWith(id: 1, category: 'nat'),
          factWith(id: 2, category: 'geo'),
          factWith(id: 3, category: 'heute'),
        ],
        cityKey: 'muenchen',
        collected: <int>[3, 1, 2],
      );

      expect(order.map((Fact f) => f.id.value), <int>[1, 2, 3]);
    });

    test('E-364: jedes Kapitel beginnt auf der Seite, die das '
        'Inhaltsverzeichnis nennt', () {
      final List<Fact> facts = <Fact>[
        for (final (int index, String category) in <String>[
          'kirche', 'hist', 'nat', 'fun', 'gibt-es-nicht', 'geo', //
          'hist', 'arch', 'dark', 'fun', 'hist', 'heute',
        ].indexed)
          factWith(id: index + 1, category: category),
      ];
      final List<int> collected = <int>[12, 3, 9, 1, 11, 6, 5, 2, 10];
      final List<Fact> order = libraryReaderOrder(
        facts: facts,
        cityKey: 'muenchen',
        collected: collected,
      );
      final List<LibraryChapter> chapters = libraryChaptersOf(
        facts: facts,
        cityKey: 'muenchen',
        collected: collected.toSet(),
      );
      final List<int> pages = libraryChapterStartPages(chapters);

      expect(order, hasLength(9));
      for (final (int i, LibraryChapter chapter) in chapters.indexed) {
        final Fact? first = libraryChapterStartOf(order, chapter.categoryKey);
        if (!chapter.isStarted) {
          expect(first, isNull, reason: chapter.categoryKey);
          continue;
        }
        expect(
          libraryReaderPageOf(order: order, factId: first!.id.value)!.number,
          pages[i],
          reason: chapter.categoryKey,
        );
      }
    });

    test('eine Stadt ohne Gesammeltes hat eine leere Folge', () {
      final List<Fact> order = libraryReaderOrder(
        facts: <Fact>[factWith(id: 1)],
        cityKey: 'muenchen',
        collected: <int>[],
      );

      expect(order, isEmpty);
    });
  });

  group('libraryReaderPageOf', () {
    List<Fact> order() => <Fact>[
      factWith(id: 10),
      factWith(id: 20),
      factWith(id: 30),
    ];

    test('die erste Seite hat keinen Vorgänger', () {
      final LibraryReaderPage page = libraryReaderPageOf(
        order: order(),
        factId: 10,
      )!;

      expect(page.previous, isNull);
      expect(page.hasPrevious, isFalse);
      expect(page.next?.id.value, 20);
      expect(page.number, 1);
      expect(page.count, 3);
    });

    test('die letzte Seite hat keinen Nachfolger', () {
      final LibraryReaderPage page = libraryReaderPageOf(
        order: order(),
        factId: 30,
      )!;

      expect(page.previous?.id.value, 20);
      expect(page.next, isNull);
      expect(page.hasNext, isFalse);
      expect(page.number, 3);
      expect(page.count, 3);
    });

    test('eine Seite in der Mitte hat beide Nachbarn', () {
      final LibraryReaderPage page = libraryReaderPageOf(
        order: order(),
        factId: 20,
      )!;

      expect(page.previous?.id.value, 10);
      expect(page.next?.id.value, 30);
      expect(page.number, 2);
    });

    test('eine einzelne Seite hat keine Nachbarn und heißt 1 von 1', () {
      final LibraryReaderPage page = libraryReaderPageOf(
        order: <Fact>[factWith(id: 5)],
        factId: 5,
      )!;

      expect(page.hasPrevious, isFalse);
      expect(page.hasNext, isFalse);
      expect(page.number, 1);
      expect(page.count, 1);
    });

    test('ein Fakt, der nicht in der Folge steht, gibt null', () {
      // Der Fall entsteht, wenn ein Fakt zurückgenommen wird, während seine
      // Seite offen ist.
      expect(libraryReaderPageOf(order: order(), factId: 999), isNull);
    });

    test('eine leere Folge gibt null', () {
      expect(libraryReaderPageOf(order: <Fact>[], factId: 10), isNull);
    });

    test('die Nummer zählt ab eins und nicht ab null', () {
      // Getrennt vom Nachbarn-Test, damit eine Mutation an `index + 1` nicht
      // von einer Erwartung an `previous` mitgedeckt wird.
      expect(libraryReaderPageOf(order: order(), factId: 10)!.number, 1);
      expect(libraryReaderPageOf(order: order(), factId: 20)!.number, 2);
      expect(libraryReaderPageOf(order: order(), factId: 30)!.number, 3);
    });

    test('toString nennt Kennung und Stand', () {
      expect(
        libraryReaderPageOf(order: order(), factId: 20)!.toString(),
        'LibraryReaderPage(20, 2/3)',
      );
    });
  });

  group('libraryChapterStartOf', () {
    test('nennt die erste Seite des Kapitels', () {
      final List<Fact> order = <Fact>[
        factWith(id: 9),
        factWith(id: 4, category: 'nat'),
        factWith(id: 2, category: 'geo'),
      ];

      expect(libraryChapterStartOf(order, 'geo')?.id.value, 4);
      expect(libraryChapterStartOf(order, 'hist')?.id.value, 9);
    });

    test('ein Kapitel ohne Gesammeltes hat keine Seite', () {
      expect(libraryChapterStartOf(<Fact>[factWith(id: 9)], 'myth'), isNull);
    });
  });
}
