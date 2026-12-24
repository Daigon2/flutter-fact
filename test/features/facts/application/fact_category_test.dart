import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/features/collection/application/generated/wallet_categories.g.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die eine Kategorietabelle der App, nach `app.categories.id` (P48).
void main() {
  /// Alle Kategorie-Kennungen, die eine SQL-Datei anlegt.
  Set<String> idsIn(String path) => <String>{
    for (final RegExpMatch m in RegExp(
      r"insert into app\.categories \(id, sort_order\) values \('([a-z0-9_]+)'",
    ).allMatches(File(path).readAsStringSync()))
      m.group(1)!,
  };

  test('jede Kennung aus Seed, Importer und Teststadt ist bekannt', () {
    // Aus den Dateien gelesen und nicht abgetippt: legt jemand eine elfte
    // Kategorie an, wird dieser Test rot und nicht der Ballon grau.
    final Set<String> seed = idsIn('supabase/seed.sql');
    final Set<String> testCity = idsIn('supabase/teststadt/laden.sql');
    final Set<String> importer = <String>{
      for (final RegExpMatch m in RegExp(
        r"'([a-z]+)': LegacyCategory\(",
      ).allMatches(File('tool/import_legacy_facts.dart').readAsStringSync()))
        m.group(1)!,
    };
    expect(seed, hasLength(10));
    expect(importer, seed);
    expect(testCity, isNotEmpty);

    for (final String id in <String>{...seed, ...testCity, ...importer}) {
      final FactCategory category = FactCategory.ofId(id);
      expect(category, isNot(FactCategory.unknown), reason: id);
      expect(category.id, id);
    }
  });

  test('eine fehlende oder fremde Kennung ergibt unknown, nie hist', () {
    for (final String? id in <String?>[
      null,
      '',
      'raumfahrt',
      'HIST',
      // Der alte Weg. Ein Anzeigename ist keine Kennung mehr.
      'Historisch',
      'Geschichte',
    ]) {
      expect(FactCategory.ofId(id), FactCategory.unknown, reason: '$id');
    }
  });

  test('unknown sieht nach keiner bekannten Kategorie aus', () {
    for (final FactCategory category in FactCategory.values) {
      if (category == FactCategory.unknown) {
        continue;
      }
      expect(category.colorArgb, isNot(FactCategory.unknown.colorArgb));
    }
  });

  test('jede Kategorie hat ihr eigenes Zeichen', () {
    expect(<AppSymbol>{
      for (final FactCategory category in FactCategory.values) category.symbol,
    }, hasLength(FactCategory.values.length));
  });

  test('das Reisebuch hat für seine sechs dieselben Farben', () {
    // `wallet_categories.g.dart` ist aus der PWA erzeugt. Läuft sie von der
    // Tabelle hier weg, ist derselbe Fakt auf der Karte anders gefärbt als im
    // Buch.
    //
    // Zwei dunkle Töne weichen in der Quelle selbst ab (`wallet-colors.jsx`
    // gegen `screen-map.jsx:195-208`). Es gilt der Ton der Karte. Im Buch
    // zeichnet ihn heute niemand, zu sehen ist davon also nichts.
    const Map<String, String> darkDiffers = <String, String>{
      'arch': '#1d4ed8',
      'geo': '#007a6b',
    };
    for (final WalletCategoryRecord record in walletCategoryRecords) {
      final FactCategory category = FactCategory.ofId(record.key);
      String hex(int argb) =>
          '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      expect(hex(category.colorArgb), record.color.toLowerCase());
      expect(
        hex(category.darkColorArgb),
        darkDiffers[record.key] ?? record.dark.toLowerCase(),
      );
    }
  });

  test('jede Kategorie hat in beiden Sprachen einen Namen', () {
    for (final AppLanguage language in AppLanguage.values) {
      final AppStrings strings = AppStrings.of(language);
      for (final FactCategory category in FactCategory.values) {
        expect(
          strings.hasText(category.nameKey),
          isTrue,
          reason: '${category.nameKey} in ${language.code}',
        );
      }
    }
  });

  group('unlistedCategoryLabel', () {
    Fact fact(String? id, {String? label, String? english}) => Fact(
      id: const FactId(1),
      categoryId: id,
      content: FactText(title: 't', category: label),
      translations: <String, FactText>{
        if (english != null) 'en': FactText(category: english),
      },
    );

    String? labelOf(Fact fact, String language) => unlistedCategoryLabel(
      fact,
      languageCode: language,
      fallbackLanguageCode: 'de',
    );

    test('bekannte Kennung: kein Text vom Server', () {
      expect(labelOf(fact('hist', label: 'Geschichte'), 'de'), isNull);
    });

    test('fremde Kennung: der Text vom Server, wo vorhanden übersetzt', () {
      final Fact both = fact('raum', label: 'Raumfahrt', english: 'Space');
      expect(labelOf(both, 'de'), 'Raumfahrt');
      expect(labelOf(both, 'en'), 'Space');
      expect(labelOf(fact('raum', label: 'Raumfahrt'), 'en'), 'Raumfahrt');
    });

    test('ohne brauchbaren Text: nichts', () {
      expect(labelOf(fact('raum'), 'de'), isNull);
      expect(labelOf(fact('raum', label: '  '), 'de'), isNull);
    });
  });
}
