/// Die Kapitel eines Reiseführer-Bands.
///
/// ## Quelle
///
/// `02_Frontend/app/wallet-colors.jsx:75-100`. Dort sind es sechs Kapitel, und
/// alles andere fällt auf Geschichte. **Der Eigentümer hat am 03.09.2026
/// entschieden, dass Kulinarik, Persönlichkeiten, Kultur, Dunkles und Kirche
/// eigene Kapitel bekommen** (E-78), damit sind es elf.
///
/// Seit P48 entscheidet die feste Kennung aus der Datenbank und nicht mehr der
/// Anfang des deutschen Namens. Dazu kommt ein zwölftes Kapitel „Weitere“, aber
/// nur in einer Stadt, die Fakten einer unbekannten Kategorie hat.
library;

import 'package:fact_app/features/collection/application/generated/wallet_categories.g.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';

/// Die fünf Kapitel, die es in der Quelle nicht gibt.
///
/// **Entscheidung des Eigentümers vom 03.09.2026**, siehe E-78: „ne, das soll
/// nicht alles unter historisch. die bekommen ihr eigenes akapitel, wäre am
/// cleansten oder?"
///
/// Die Reihenfolge ist die der Kartentabelle (`screen-map.jsx:195-208`), und
/// sie stehen **hinten**, nicht zwischen den sechs. Der Grund ist sichtbar:
/// die Kapitelliste nummeriert römisch nach der Position in dieser Folge. Wer
/// die fünf einsortiert, verschiebt jedem bestehenden Nutzer die Nummern
/// seiner Kapitel; wer sie anhängt, lässt I bis VI stehen und ergänzt VII bis
/// XI.
const List<String> libraryExtraCategories = <String>[
  'kul',
  'pers',
  'kult',
  'dark',
  'kirche',
];

/// Die elf Kapitelschlüssel, erst die sechs der Quelle, dann die fünf neuen.
///
/// **Die sechs sind erzeugt und nicht abgeschrieben:** [walletCategoryOrder]
/// kommt aus `wallet-colors.jsx` durch `tool/generate_curated_data.dart`.
/// Stand hier vorher als Liste von Hand und wäre bei einer siebten Kategorie
/// der Quelle stumm veraltet.
///
/// **`nat` fehlt in beiden Teilen, und das ist Absicht.** `walletKatToKey` hat
/// für Natur eine eigene Zeile auf `geo` (`if (k.startsWith('natur')) return
/// 'geo'`). Das ist eine redaktionelle Entscheidung der Quelle und kein
/// Rückfall wie bei den fünf anderen, deshalb elf Kapitel und nicht zwölf.
final List<String> libraryCategoryOrder = <String>[
  ...walletCategoryOrder,
  ...libraryExtraCategories,
];

/// In welchem Kapitel ein Fakt der Kategorie [categoryId] steht.
///
/// Das Kapitel heißt wie die Kategorie. Nur `nat` steht unter `geo`: die Quelle
/// hat dafür eine eigene Zeile (`wallet-colors.jsx:94`). Eine fremde Kennung
/// landet in `unknown` und nicht wie in der Quelle unter Geschichte.
String libraryCategoryKeyOf(String? categoryId) {
  final FactCategory category = FactCategory.ofId(categoryId);
  return category == FactCategory.nat ? FactCategory.geo.id : category.id;
}

/// Ein Kapitel eines Bands: wie viele Fakten es hat und wie viele davon
/// gesammelt sind.
final class LibraryChapter {
  /// Erzeugt ein Kapitel.
  const LibraryChapter({
    required this.categoryKey,
    required this.collected,
    required this.total,
  });

  /// Der Kapitelschlüssel, einer aus [libraryCategoryOrder] oder `unknown`.
  final String categoryKey;

  /// Wie viele Fakten dieses Kapitels gesammelt sind.
  final int collected;

  /// Wie viele Fakten das Kapitel hat.
  final int total;

  /// Ob das Kapitel auf dem Cover mitgezählt wird.
  ///
  /// `chaptersCount = cats.filter(c => c.collected > 0).length`
  /// (`screen-wallet.jsx:467`): gezählt wird, was **angefangen** ist, nicht
  /// was existiert. Ein Band mit 200 Fakten und einem gesammelten zeigt
  /// deshalb „1 Kapitel" und nicht „6".
  bool get isStarted => collected > 0;

  @override
  bool operator ==(Object other) =>
      other is LibraryChapter &&
      other.categoryKey == categoryKey &&
      other.collected == collected &&
      other.total == total;

  @override
  int get hashCode => Object.hash(categoryKey, collected, total);

  @override
  String toString() => 'LibraryChapter($categoryKey, $collected/$total)';
}

/// Die Kapitel der Stadt [cityKey], immer alle elf und immer in der
/// Reihenfolge von [libraryCategoryOrder].
///
/// Dahinter „Weitere“, falls die Stadt Fakten einer unbekannten Kategorie hat.
/// Hinten, damit sich keine römische Zahl verschiebt, und nur dann, weil ein
/// leeres „Weitere“ niemandem etwas sagt.
///
/// **Auch leere Kapitel kommen mit**, genau wie in der Quelle:
/// `wltCityCats` legt für jeden Schlüssel eine Zeile an und zählt danach hoch
/// (`screen-wallet.jsx:77-89`). Die Kapitelliste aus Schritt 47 braucht das,
/// weil sie ein Kapitel mit 0 von 12 anders zeichnet als eines, das es nicht
/// gibt.
List<LibraryChapter> libraryChaptersOf({
  required Iterable<Fact> facts,
  required String cityKey,
  required Set<int> collected,
}) {
  final Map<String, int> totals = <String, int>{};
  final Map<String, int> collectedCounts = <String, int>{};

  for (final Fact fact in facts) {
    if (libraryCityKeyOf(fact) != cityKey) {
      continue;
    }
    final String key = libraryCategoryKeyOf(fact.categoryId);
    totals[key] = (totals[key] ?? 0) + 1;
    if (collected.contains(fact.id.value)) {
      collectedCounts[key] = (collectedCounts[key] ?? 0) + 1;
    }
  }

  return <LibraryChapter>[
    for (final String key in <String>[
      ...libraryCategoryOrder,
      if (totals.containsKey(FactCategory.unknown.id)) FactCategory.unknown.id,
    ])
      LibraryChapter(
        categoryKey: key,
        collected: collectedCounts[key] ?? 0,
        total: totals[key] ?? 0,
      ),
  ];
}

/// Auf welcher Seite jedes Kapitel anfängt, `wltCatStartPages`
/// (`screen-wallet.jsx:184-196`).
///
/// Die Seitenzahl ist die laufende Summe der **gesammelten** Fakten der
/// vorherigen Kapitel, beginnend bei eins. Ein Kapitel, das nichts Gesammeltes
/// hat, verbraucht keine Seite; das nächste fängt auf derselben an.
///
/// Das ist die Buchmetapher zu Ende gedacht: das Buch enthält nur, was man
/// gelesen hat, und wächst mit dem Sammeln. Eine Seitenzahl über **alle**
/// Fakten wäre die andere plausible Lesart und ist nicht die der Quelle.
///
/// Gibt eine Liste in der Reihenfolge von [chapters] zurück und keine
/// Abbildung: die Kapitelliste läuft ohnehin mit Index darüber, und ein
/// Kartenschlüssel, der zufällig zweimal vorkommt, könnte hier eine Seite
/// verlieren.
List<int> libraryChapterStartPages(List<LibraryChapter> chapters) {
  final List<int> pages = <int>[];
  var page = 1;
  for (final LibraryChapter chapter in chapters) {
    pages.add(page);
    page += chapter.collected;
  }
  return pages;
}
