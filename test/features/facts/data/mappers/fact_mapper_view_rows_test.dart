// Der echte FactMapper gegen echte Zeilen aus `public.facts`.
//
// `view_rows/public_facts.json` ist am 15.12.2026 aus dem lokalen Stack
// (`npx supabase@2.116.0 db start`, Seed aus `supabase/seed.sql`) als `anon`
// gelesen worden, ohne `published_at`:
//
//   select jsonb_pretty(jsonb_agg(to_jsonb(f) - 'published_at' order by id))
//     from public.facts f where id in (1, 11, 12);
//
// Fakt 1: München, nur Deutsch, keine Rätsel. Fakt 11: Göttingen mit
// Englisch, darunter ein Auswahlrätsel. Fakt 12: Göttingen mit einem
// Zählrätsel. Die PWA-Fixtures in `fact_row_fixtures.dart` zeigen, was die
// alte Tabelle lieferte; diese hier zeigen, was Dairens View liefert.
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/facts/data/mappers/fact_mapper.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final List<Object?> rows =
      jsonDecode(
            File(
              'test/features/facts/data/view_rows/public_facts.json',
            ).readAsStringSync(),
          )
          as List<Object?>;
  final FactMappingResult result = const FactMapper().mapRecords(rows);

  Fact fact(int id) => result.facts.singleWhere((Fact f) => f.id.value == id);

  test('alle drei Zeilen werden Fakten, ohne Defekt', () {
    expect(result.recordCount, 3);
    expect(result.defects, isEmpty);
    expect(result.facts, hasLength(3));
  });

  test('Ort, Stadt, Zone und Farben kommen an', () {
    final Fact muenchen = fact(1);
    expect(muenchen.coordinates, isNotNull);
    expect(
      muenchen.city,
      const FactCity(
        'München',
        id: CityId('995c4087-82e1-4a80-8b47-b25a6a07bb18'),
        serverSlug: 'muenchen',
      ),
    );
    expect(
      fact(11).city,
      const FactCity(
        'Göttingen',
        id: CityId('225eae89-090b-4e8f-8525-b6192ea69ba6'),
        serverSlug: 'goettingen',
      ),
    );
    expect(muenchen.zone, 2);
    expect(muenchen.heroColors, <String>['#2C1810', '#0E0A06']);
    expect(muenchen.qualityScore, 2);
    expect(muenchen.isApproved, isTrue);
  });

  test('Deutsch allein ergibt genau eine Übersetzung', () {
    expect(fact(1).translations.keys, <String>['de']);
  });

  test('Göttingen trägt Deutsch und Englisch', () {
    expect(fact(11).translations.keys.toSet(), <String>{'de', 'en'});
  });

  test('Rätsel aus puzzle_fit kommen an, ohne Lösung', () {
    final puzzles = fact(11).puzzles;
    expect(puzzles, hasLength(3));
    final choiceQuestions = puzzles.where((p) => p.type == 'mcq').toList();
    expect(choiceQuestions, isNotEmpty);
    for (final mcq in choiceQuestions) {
      expect(mcq.choices.length, greaterThanOrEqualTo(2));
      expect(mcq.gpsRadiusMeters, 150);
    }
    // Die View liefert keine Lösung, also darf auch keine entstehen.
    for (final p in puzzles) {
      expect(p.expectedAnswer, isNull);
      expect(p.explanation, isNull);
    }
  });

  test('ein Zählrätsel kommt ohne erwartete Zahl an', () {
    final counting = fact(12).puzzles.singleWhere((p) => p.type == 'zaehlen');
    expect(counting.expectedCount, isNull);
  });

  test('Rätsel, Fassung und Antworten behalten ihre Kennungen (P21)', () {
    // Ohne sie lässt sich auf dem Server nichts beantworten (P13).
    final List<Object?> raw =
        (rows[1]! as Map<String, Object?>)['puzzle_fit']! as List<Object?>;
    final List<FactPuzzle> puzzles = fact(11).puzzles;
    for (int i = 0; i < raw.length; i++) {
      final Map<String, Object?> row = raw[i]! as Map<String, Object?>;
      expect(puzzles[i].id, row['puzzle_id']);
      expect(puzzles[i].versionId, row['puzzle_version_id']);
      expect(puzzles[i].choiceIds, row['choice_ids']);
      expect(puzzles[i].choiceIds, hasLength(puzzles[i].choices.length));
    }
    expect(puzzles.where((FactPuzzle p) => p.choiceIds.isNotEmpty), isNotEmpty);
  });
}
