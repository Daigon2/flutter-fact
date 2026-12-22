import 'package:fact_app/features/facts/data/mappers/fact_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fact_row_fixtures.dart';

/// Archivierte Fakten aus `get_my_archived_facts()` (P96, J79).
///
/// Die Zeile hat genau die Schlüssel einer Zeile aus `public.facts`
/// (`20261222100000_archive_fact.sql`, geprüft in `91_archivieren`). Woran
/// man einen archivierten Fakt erkennt, steht deshalb **nicht** in der Zeile:
/// sie sagt sogar `is_approved: true`. Das weiß nur, wer die Zeile von dort
/// geholt hat, und der sagt es dem Mapper.
void main() {
  const FactMapper mapper = FactMapper();

  /// Eine Zeile, wie `get_my_archived_facts()` sie liefert, Schlüssel für
  /// Schlüssel aus der Migration abgeschrieben.
  Map<String, dynamic> archivedRow({int id = 2001}) => <String, dynamic>{
    'id': id,
    'titel': 'Der vergessene Brunnen',
    'text': 'Hier stand bis 1944 ein Brunnen.',
    'text2': null,
    'text3': null,
    'text4': null,
    'ort': 'Marienplatz',
    'kategorie': 'Geschichte',
    'quelle': 'Stadtarchiv',
    'caption': null,
    'city': 'München',
    'city_slug': 'muenchen',
    'city_id': 'b0d0c2f4-0000-4000-8000-000000000001',
    'category_id': 'hist',
    'genre': 'Geschichte',
    'zone': null,
    'lat': 48.137,
    'lng': 11.575,
    'quality_score': 2,
    'hero': <dynamic>['#1A2030', '#0D1018'],
    'is_user_created': false,
    'is_approved': true,
    'version': 4,
    'published_at': '2026-11-02T10:00:00+00:00',
    'content_language': 'de',
    'is_language_fallback': false,
    '_i18n': <String, dynamic>{
      'en': <String, dynamic>{
        'titel': 'The forgotten fountain',
        'text': 'A fountain stood here until 1944.',
        'next_hints': null,
      },
    },
    'puzzle_fit': <dynamic>[],
    'hook': 'Wasser, das keiner mehr sieht.',
    'next_hints': null,
  };

  group('mit archived: true', () {
    test('ist jeder Fakt archiviert und nicht mehr veröffentlicht', () {
      final FactMappingResult result = mapper.mapRecords(<Object?>[
        archivedRow(),
        archivedRow(id: 2002),
      ], archived: true);

      expect(result.defects, isEmpty);
      expect(result.facts, hasLength(2));
      for (final fact in result.facts) {
        expect(fact.isArchived, isTrue, reason: '${fact.id}');
        // Die Zeile sagt `is_approved: true`, weil sie die Form von
        // `public.facts` nachbildet. Veröffentlicht ist der Fakt nicht mehr.
        expect(fact.isApproved, isFalse, reason: '${fact.id}');
      }
    });

    test('Text, Übersetzung, Stadt und Ort kommen wie sonst an', () {
      final fact = mapper
          .mapRecords(<Object?>[archivedRow()], archived: true)
          .facts
          .single;

      expect(fact.id.value, 2001);
      expect(fact.canonicalTitle, 'Der vergessene Brunnen');
      expect(fact.contentFor('en').title, 'The forgotten fountain');
      expect(fact.city?.matchesSlug('muenchen'), isTrue);
      expect(fact.categoryId, 'hist');
      expect(fact.coordinates?.latitude, 48.137);
      expect(fact.content.hook, 'Wasser, das keiner mehr sieht.');
      // Ohne Rätsel und ohne Hinweis auf den Ort: dorthin führt keine Jagd.
      expect(fact.puzzles, isEmpty);
      expect(fact.stationHints, isEmpty);
    });

    test('ein kaputter Datensatz kostet nur sich selbst', () {
      final FactMappingResult result = mapper.mapRecords(<Object?>[
        archivedRow(),
        <String, dynamic>{'id': 2002},
        archivedRow(id: 2003),
      ], archived: true);

      expect(result.facts.map((fact) => fact.id.value), <int>[2001, 2003]);
      expect(result.defects, hasLength(1));
    });
  });

  group('ohne den Schalter', () {
    test('ist nichts archiviert, und is_approved gilt wie geliefert', () {
      final FactMappingResult result = mapper.mapRecords(<Object?>[
        factRow(),
        factRow(overrides: <String, Object?>{'id': 1005, 'is_approved': false}),
      ]);

      expect(result.facts.map((fact) => fact.isArchived), <bool>[false, false]);
      expect(result.facts.map((fact) => fact.isApproved), <bool>[true, false]);
    });

    test('auch archived: false ändert nichts', () {
      final fact = mapper
          .mapRecords(<Object?>[archivedRow()], archived: false)
          .facts
          .single;

      expect(fact.isArchived, isFalse);
      expect(fact.isApproved, isTrue);
    });
  });
}
