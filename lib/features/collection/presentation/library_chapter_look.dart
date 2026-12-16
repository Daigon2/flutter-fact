/// Was die Kapitelliste zum Zeichnen braucht und was keine Daten sind:
/// die Farben eines Kapitels und seine römische Zahl.
library;

import 'package:fact_app/features/collection/application/generated/wallet_categories.g.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/painting.dart';

/// Die Farben eines Kapitels.
class LibraryChapterLook {
  /// Erzeugt eine Kapitelfassung.
  const LibraryChapterLook({
    required this.key,
    required this.glyph,
    required this.color,
    required this.darkColor,
  });

  /// Der Kapitelschlüssel, etwa `hist`.
  final String key;

  /// Das Zeichen der Quelle, etwa `§`.
  ///
  /// Die Kapitelliste zeigt es **nicht**: dort steht die römische Zahl
  /// (`screen-wallet.jsx:748`). Es ist übernommen, weil die Kapitelansicht aus
  /// Schritt 47 es in der Kopfzeile eines Kapitels braucht.
  final String glyph;

  /// Die Kategoriefarbe, `color` in der Quelle.
  final Color color;

  /// Die dunkle Schwester, `dk` in der Quelle.
  final Color darkColor;

  @override
  bool operator ==(Object other) =>
      other is LibraryChapterLook &&
      other.key == key &&
      other.glyph == glyph &&
      other.color == color &&
      other.darkColor == darkColor;

  @override
  int get hashCode => Object.hash(key, glyph, color, darkColor);
}

/// Die Fassungen aller Kapitel, nach Schlüssel.
///
/// Die sechs der Quelle tragen die Schriftzeichen des Reiseführers (`§`, `⌂`,
/// `☾`), die übrigen das Emoji der Karte, weil die Quelle für sie kein eigenes
/// Zeichen hat (E-78). Die Farben sind überall die aus [FactCategory].
final Map<String, LibraryChapterLook> libraryChapterLooks =
    <String, LibraryChapterLook>{
      for (final WalletCategoryRecord record in walletCategoryRecords)
        record.key: _look(FactCategory.ofId(record.key), record.glyph),
      for (final String key in <String>[
        ...libraryExtraCategories,
        FactCategory.unknown.id,
      ])
        key: _look(FactCategory.ofId(key), FactCategory.ofId(key).emoji),
    };

LibraryChapterLook _look(FactCategory category, String glyph) =>
    LibraryChapterLook(
      key: category.id,
      glyph: glyph,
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
