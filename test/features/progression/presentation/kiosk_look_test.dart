import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jedes Teil, das die Migration anlegt, hat im Kiosk ein Aussehen und
/// einen Namen in beiden Sprachen, und jede Kategorie zeigt nur Fächer, die
/// es gibt (P44b).
void main() {
  final String migration = File(
    'supabase/migrations/20261219090000_kiosk_level_rewards.sql',
  ).readAsStringSync();
  // Dieselbe Zeilenform wie der Vertragstest des Adapters:
  // (key, slot, label, preis, min_level, stadt, geschichten).
  final Set<String> keys = <String>{
    for (final RegExpMatch m in RegExp(
      r"\('(\w+)','(\w+)','[^']*',(\d+),(null|\d+),(null|'\w+'),"
      r'(null|\d+)\)',
    ).allMatches(migration))
      m[1]!,
  };

  test('die Migration ist lesbar', () {
    // 28 zu kaufen, dazu Stadt-Teile und Sticker als Entwurf (D28).
    expect(keys.length, greaterThan(28));
  });

  test('jedes Teil der Migration hat ein Aussehen', () {
    for (final String key in keys) {
      expect(kioskLookOf(key), isNotNull, reason: key);
      for (final AppLanguage language in AppLanguage.values) {
        expect(
          AppStrings.of(language).hasText('kiosk.item.$key'),
          isTrue,
          reason: '$key auf ${language.code}',
        );
      }
    }
  });

  test('ein unbekanntes Teil heißt wie am Server, nie wie sein Schlüssel', () {
    final AppStrings en = AppStrings.of(AppLanguage.en);
    expect(
      kioskItemName(en, 'shirt_navy', label: 'T-Shirt Marineblau'),
      'Navy T-shirt',
    );
    expect(kioskItemName(en, 'hat_new', label: 'Neuer Hut'), 'Neuer Hut');
  });

  test('jedes Fach gehört genau einer Kategorie', () {
    final List<String> slots = <String>[
      for (final KioskCategory c in kioskCategories) ...c.slots,
    ];
    expect(slots.toSet().length, slots.length);
  });
}
