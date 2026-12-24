import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kategorientabelle gegen ihre Quelle.
///
/// **Jede der zwölf Kategorien wird einzeln geprüft, und das ist Absicht.** Ein
/// Test, der nur `factCategoryStyles.length` zählt, ist grün, wenn zwei Farben
/// vertauscht sind; einer, der über die Liste läuft und sie mit sich selbst
/// vergleicht, ist immer grün. Hier stehen die Werte deshalb ausgeschrieben,
/// die Farben abgetippt aus `02_Frontend/app/screen-map.jsx:195-208`, die
/// Zeichen aus der freigegebenen Skizze (P140). Diese Datei ist bewusst langweilig: sie ist eine zweite Abschrift derselben Tabelle, und
/// genau dadurch fällt ein Tippfehler in der ersten auf.
void main() {
  FactCategoryStyle styleOf(String key) {
    final FactCategoryStyle? style = factCategoryStylesByKey[key];
    expect(style, isNotNull, reason: 'Kategorie $key fehlt');
    return style!;
  }

  void expectCategory(String key, AppSymbol symbol, int color, int darkColor) {
    final FactCategoryStyle style = styleOf(key);
    expect(style.symbol, symbol, reason: 'Zeichen von $key');
    expect(style.color, Color(color), reason: 'Farbe von $key');
    expect(style.darkColor, Color(darkColor), reason: 'Dunkelfarbe von $key');
  }

  group('CAT', () {
    test('es sind genau zwölf und der graue, ohne doppelten Schlüssel', () {
      expect(factCategoryStyles, hasLength(12 + 1));
      expect(factCategoryStylesByKey, hasLength(12 + 1));
    });

    test('hist ist rot mit der Säule', () {
      expectCategory('hist', AppSymbols.column, 0xFFE8380D, 0xFFA82508);
    });

    test('myth ist violett mit dem Drachen', () {
      expectCategory('myth', AppSymbols.dragon, 0xFFA855F7, 0xFF7C3AC0);
    });

    test('fun ist gelb mit dem Lachen', () {
      expectCategory('fun', AppSymbols.laugh, 0xFFF5C518, 0xFFC49A0A);
    });

    test('geo ist türkis mit der Faltkarte', () {
      expectCategory('geo', AppSymbols.foldedMap, 0xFF00C2A8, 0xFF007A6B);
    });

    test('arch ist blau mit dem Stadttor', () {
      expectCategory('arch', AppSymbols.gate, 0xFF3B82F6, 0xFF1D4ED8);
    });

    test('nat ist grün mit dem Trieb', () {
      expectCategory('nat', AppSymbols.sprout, 0xFF22C55E, 0xFF15803D);
    });

    test('kul ist orange mit der Schüssel', () {
      expectCategory('kul', AppSymbols.bowl, 0xFFF97316, 0xFFC2410C);
    });

    test('pers ist magenta mit der Büste', () {
      expectCategory('pers', AppSymbols.bust, 0xFFD946EF, 0xFFA21CAF);
    });

    test('kult ist bernstein mit der Maske', () {
      expectCategory('kult', AppSymbols.mask, 0xFFF59E0B, 0xFFB45309);
    });

    test('dark ist schiefergrau mit dem Fingerabdruck', () {
      expectCategory('dark', AppSymbols.fingerprint, 0xFF64748B, 0xFF1E293B);
    });

    test('kirche ist indigo mit der Kerze', () {
      expectCategory('kirche', AppSymbols.candle, 0xFF7B86F7, 0xFF4338CA);
    });

    test('heute ist pink mit den Häusern', () {
      expectCategory('heute', AppSymbols.houses, 0xFFEC4899, 0xFFBE185D);
    });

    test('der Stil für Unbekanntes ist grau und steht zuletzt', () {
      expectCategory('unknown', AppSymbols.signpost, 0xFF78716C, 0xFF44403C);
      expect(unknownFactCategoryStyle, factCategoryStyles.last);
      expect(unknownFactCategoryStyle.key, 'unknown');
    });
  });
}
