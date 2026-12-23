/// Welche Seite der Lesemodus zeigt und was links und rechts davon liegt,
/// `02_Frontend/app/screen-wallet.jsx:15-38` (`wltBookOrder`).
///
/// ## Eine Folge für das ganze Buch (P123, E-364)
///
/// 1. **Nur Gesammeltes.** Das Buch enthält, was man gelesen hat.
/// 2. **Kapitel nach Kapitel**, in der Reihenfolge des Inhaltsverzeichnisses.
/// 3. **Im Kapitel nach dem Sammeln**, das zuerst Gesammelte vorn.
///
/// Dieselbe Folge gilt, egal ob das Buch über ein Kapitel, „Weiterlesen“ oder
/// „Gemerkt“ aufgeht. Deshalb ist „S. 7“ im Inhaltsverzeichnis
/// (`libraryChapterStartPages`) dieselbe Seite wie „S. 7 / 12“ im Lesemodus.
///
/// Die Quelle sortiert nach einem Zeitstempel je Fakt und bei Gleichstand nach
/// der Kennung. Hier trägt die Liste der gesammelten Fakten die Reihenfolge
/// schon in sich (`CollectedFactsStore`, vom Server nach `first_recorded_at`),
/// einen Gleichstand gibt es nicht.
library;

import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';

/// Eine Seite des Lesemodus mit ihren Nachbarn.
final class LibraryReaderPage {
  /// Erzeugt die Seite zu [fact].
  const LibraryReaderPage({
    required this.fact,
    required this.number,
    required this.count,
    this.previous,
    this.next,
  });

  /// Der Fakt, der auf der Seite steht.
  final Fact fact;

  /// Die Seite davor, oder `null` am Anfang des Buchs.
  final Fact? previous;

  /// Die Seite danach, oder `null` am Ende.
  final Fact? next;

  /// Die Nummer dieser Seite im Buch, beginnend bei eins.
  final int number;

  /// Wie viele Seiten das Buch hat.
  final int count;

  /// Ob es eine Seite davor gibt.
  bool get hasPrevious => previous != null;

  /// Ob es eine Seite danach gibt.
  bool get hasNext => next != null;

  @override
  String toString() => 'LibraryReaderPage(${fact.id.value}, $number/$count)';
}

/// Die Seiten des Buchs der Stadt [cityKey].
///
/// [collected] sind die gesammelten Fakten in der Folge des Sammelns.
List<Fact> libraryReaderOrder({
  required Iterable<Fact> facts,
  required String cityKey,
  required List<int> collected,
}) {
  final Map<int, int> collectedAt = <int, int>{
    for (final (int index, int id) in collected.indexed) id: index,
  };
  int chapterOf(Fact fact) {
    final int index = libraryCategoryOrder.indexOf(
      libraryCategoryKeyOf(fact.categoryId),
    );
    // „Weitere“ steht hinten, wie in `libraryChaptersOf`.
    return index < 0 ? libraryCategoryOrder.length : index;
  }

  return <Fact>[
    for (final Fact fact in facts)
      if (collectedAt.containsKey(fact.id.value) &&
          libraryCityKeyOf(fact) == cityKey)
        fact,
  ]..sort((Fact a, Fact b) {
    final int byChapter = chapterOf(a).compareTo(chapterOf(b));
    return byChapter != 0
        ? byChapter
        : collectedAt[a.id.value]!.compareTo(collectedAt[b.id.value]!);
  });
}

/// Die erste Seite des Kapitels [categoryKey] in [order], oder `null`, wenn
/// darin nichts gesammelt ist.
Fact? libraryChapterStartOf(List<Fact> order, String categoryKey) {
  for (final Fact fact in order) {
    if (libraryCategoryKeyOf(fact.categoryId) == categoryKey) {
      return fact;
    }
  }
  return null;
}

/// Die Seite zu [factId] in [order], oder `null`, wenn der Fakt nicht in der
/// Folge steht.
///
/// ## Warum `null` und keine Ausnahme
///
/// Der Fakt kann aus der Folge fallen, während er offen ist. Der Sammelzustand
/// ist ein Notifier, und die Folge enthält nur Gesammeltes; ein Zurücknehmen
/// leert die Seite unter dem Leser weg. `null` führt zurück auf die
/// Kapitelliste, weil eine leere Buchseite kein Zustand ist, den ein Nutzer
/// deuten kann.
LibraryReaderPage? libraryReaderPageOf({
  required List<Fact> order,
  required int factId,
}) {
  final int index = order.indexWhere((Fact fact) => fact.id.value == factId);
  if (index < 0) {
    return null;
  }
  return LibraryReaderPage(
    fact: order[index],
    previous: index > 0 ? order[index - 1] : null,
    next: index < order.length - 1 ? order[index + 1] : null,
    number: index + 1,
    count: order.length,
  );
}
