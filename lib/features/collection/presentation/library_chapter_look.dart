/// Was die Kapitelliste zum Zeichnen braucht und was keine Daten sind:
/// die Farben eines Kapitels und seine römische Zahl.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/painting.dart';

/// Die Farben eines Kapitels.
class LibraryChapterLook {
  /// Erzeugt eine Kapitelfassung.
  const LibraryChapterLook({
    required this.key,
    required this.symbol,
    required this.color,
    required this.darkColor,
  });

  /// Der Kapitelschlüssel, etwa `hist`.
  final String key;

  /// Das Zeichen der Kategorie, dasselbe wie auf der Karte.
  final AppSymbol symbol;

  /// Die Kategoriefarbe, `color` in der Quelle.
  final Color color;

  /// Die dunkle Schwester, `dk` in der Quelle.
  final Color darkColor;

  @override
  bool operator ==(Object other) =>
      other is LibraryChapterLook &&
      other.key == key &&
      other.symbol == symbol &&
      other.color == color &&
      other.darkColor == darkColor;

  @override
  int get hashCode => Object.hash(key, symbol, color, darkColor);
}

/// Die Fassungen aller Kapitel, nach Schlüssel. Zeichen und Farben sind überall
/// die aus [FactCategory].
final Map<String, LibraryChapterLook> libraryChapterLooks =
    <String, LibraryChapterLook>{
      for (final String key in <String>[
        ...libraryCategoryOrder,
        FactCategory.unknown.id,
      ])
        key: _look(FactCategory.ofId(key)),
    };

LibraryChapterLook _look(FactCategory category) => LibraryChapterLook(
  key: category.id,
  symbol: category.symbol,
  color: Color(category.colorArgb),
  darkColor: Color(category.darkColorArgb),
);

/// Die Fassung von [key].
///
/// Wirft nicht und gibt nichts Nullfähiges zurück: [key] kommt immer aus
/// `libraryCategoryKeyOf`, und das liefert ausschließlich Schlüssel dieser Tabelle. Ein
/// `assert` statt einer stillen Vorgabe, damit ein neuer Schlüssel im Test
/// auffällt und nicht als graue Karte durchrutscht.
LibraryChapterLook libraryChapterLookOf(String key) {
  final LibraryChapterLook? look = libraryChapterLooks[key];
  assert(look != null, 'Kein Kapitel mit dem Schlüssel "$key".');
  return look ?? libraryChapterLooks.values.first;
}

/// Die römische Zahl zu [number], `wltToRoman`
/// (`02_Frontend/app/screen-wallet.jsx:176-182`).
///
/// Wörtlich dieselbe Tabelle und dasselbe Verfahren. Sechs Kapitel brauchen
/// nur `I` bis `VI`, die vollständige Tabelle ist trotzdem übernommen: sie
/// steht so in der Quelle, und eine gekürzte Fassung wäre eine stille
/// Entscheidung darüber, dass es nie mehr Kapitel gibt.
///
/// Bei `number <= 0` kommt eine leere Zeichenkette heraus, genau wie in der
/// Quelle. Der Fall tritt nicht auf, weil die Zählung bei eins beginnt.
String libraryRomanNumeral(int number) {
  const List<(int, String)> table = <(int, String)>[
    (1000, 'M'),
    (900, 'CM'),
    (500, 'D'),
    (400, 'CD'),
    (100, 'C'),
    (90, 'XC'),
    (50, 'L'),
    (40, 'XL'),
    (10, 'X'),
    (9, 'IX'),
    (5, 'V'),
    (4, 'IV'),
    (1, 'I'),
  ];
  final StringBuffer result = StringBuffer();
  var rest = number;
  for (final (int value, String symbol) entry in table) {
    while (rest >= entry.$1) {
      result.write(entry.$2);
      rest -= entry.$1;
    }
  }
  return result.toString();
}
