import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was der Creator anbietet, muss die Datenbank kennen: `category_id` ist dort
/// ein Fremdschlüssel, und eine unbekannte Kennung fiele erst auf, wenn die
/// Redaktion die Geschichte freigibt (E-353).
void main() {
  // Jede Migration zählt, nicht nur die erste: Kategorien können dazukommen.
  final String migrations = <String>[
    for (final FileSystemEntity file in Directory(
      'supabase/migrations',
    ).listSync())
      if (file is File && file.path.endsWith('.sql')) file.readAsStringSync(),
  ].join('\n').replaceAll(RegExp('--[^\n]*'), '');

  Iterable<RegExpMatch> rowsOf(String table, String row) => RegExp(
    'insert into $table\\b.*?;',
    dotAll: true,
  ).allMatches(migrations).expand((m) => RegExp(row).allMatches(m[0]!));

  test('der Creator bietet genau die Kategorien der Migrationen an', () {
    final Set<String> known = <String>{
      for (final RegExpMatch m in rowsOf(
        r'app\.categories',
        r"\('([a-z_]+)',\s*\d+\)",
      ))
        m[1]!,
    };
    expect(known, contains('hist'));
    expect(creatorCategoryIds.toSet(), known);
    expect(creatorCategoryIds, hasLength(known.length));
  });

  test('jede hat Zeichen, eigene Farbe und einen Namen in beiden Sprachen', () {
    final List<FactCategory> offered = <FactCategory>[
      for (final String id in creatorCategoryIds) FactCategory.ofId(id),
    ];
    expect(offered, isNot(contains(FactCategory.unknown)));
    expect(
      offered.map((FactCategory c) => c.colorArgb).toSet(),
      hasLength(offered.length),
    );
    for (final AppLanguage language in AppLanguage.values) {
      final AppStrings strings = AppStrings.of(language);
      final List<String> names = <String>[
        for (final FactCategory c in offered) strings.text(c.nameKey),
      ];
      expect(names.toSet(), hasLength(offered.length), reason: '$names');
      for (final String name in names) {
        expect(name.trim(), isNotEmpty);
        expect(name, isNot(startsWith('cat.')));
      }
    }
  });

  test('„Stadt heute“ heißt in der Datenbank wie in der App', () {
    final Map<String, String> labels = <String, String>{
      for (final RegExpMatch m in rowsOf(
        r'app\.category_texts',
        r"\('heute',\s*'([a-z]+)',\s*'([^']+)'\)",
      ))
        m[1]!: m[2]!,
    };
    expect(labels['de'], AppStrings.of(AppLanguage.de).text('cat.heute'));

    // Im Englischen heißt sie in der App „The city today“ (E-567). Die
    // Datenbank steht noch auf dem alten Namen; zu sehen ist er nirgends, weil
    // die App ihre bekannten Kategorien selbst benennt.
    // Wird sie nachgezogen, gehört hier wieder der Vergleich mit der App hin.
    expect(labels['en'], 'City Today');
  });

  test('„Natur“ von früher gilt als „Geografie & Natur“', () {
    expect(creatorCategoryIds, isNot(contains('nat')));
    expect(storyCategoryOf('nat'), 'geo');
    expect(storyCategoryOf('kul'), 'kul');
    expect(storyCategoryOf(null), isNull);
    final StoryDraft draft = StoryDraft.fromJson(<String, Object?>{
      'category_id': 'nat',
      'place': <String, Object?>{'latitude': 48.1, 'longitude': 11.5},
    });
    expect(draft.categoryId, 'geo');
    expect(draft.payload(languageCode: 'de')['category_id'], 'geo');
  });
}
