import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_fixtures.dart';

/// Welche Geschichten Highlights sind (P133, Abschnitt 5, P22 und P24).
void main() {
  const City munich = City(
    id: CityId('stadt-1'),
    slug: 'muenchen',
    name: 'München',
  );
  const FactCity inMunich = FactCity('München');
  const FactCity inRome = FactCity('Rom');

  Future<ProviderContainer> open(
    List<Fact> facts, {
    List<TourHighlightRecord>? places,
    List<FactId> collected = const <FactId>[],
    City? city = munich,
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        if (places != null)
          tourHighlightRecordsProvider.overrideWithValue(places),
        allFactsProvider.overrideWith((ref) async => facts),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
        positionCityProvider.overrideWithValue(null),
        currentCityProvider.overrideWithValue(city),
      ],
    );
    addTearDown(container.dispose);
    container.listen(tourOffersHighlightsProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  Set<int> highlights(ProviderContainer container) => <int>{
    for (final FactId id in container.read(tourHighlightIdsProvider)) id.value,
  };

  test('P24: 60 m neben einem bestätigten Ort zählt, 61 m nicht', () async {
    final ProviderContainer container = await open(
      <Fact>[
        factAt(1),
        factAt(2, north: 60),
        factAt(3, east: 60),
        factAt(4, north: 61.2),
        factAt(5, east: 61.2),
        factAt(6, north: 45, east: 45),
        Fact(id: const FactId(7), content: factAt(1).content, isApproved: true),
      ],
      places: <TourHighlightRecord>[highlightAt()],
    );
    expect(highlights(container), <int>{1, 2, 3});
  });

  test('P24: abgelehnte Vorschläge zählen nicht', () async {
    final ProviderContainer container = await open(
      <Fact>[factAt(1), factAt(2, north: 500)],
      places: <TourHighlightRecord>[
        highlightAt(isConfirmed: false),
        highlightAt(north: 500),
      ],
    );
    expect(highlights(container), <int>{2});
  });

  test('P22: das Feld fehlt nur ohne Highlight, zwei sind so gut wie drei '
      'oder sechzig', () async {
    // Achtzig Geschichten, an den ersten [count] steht ein Highlight.
    final List<Fact> facts = <Fact>[
      for (int id = 1; id <= 80; id++)
        factAt(id, north: id * 200).copyWith(city: inMunich),
    ];
    for (final int count in <int>[0, 1, 2, 3, 60]) {
      final ProviderContainer container = await open(
        facts,
        places: <TourHighlightRecord>[
          for (int id = 1; id <= count; id++) highlightAt(north: id * 200),
        ],
      );
      expect(highlights(container), hasLength(count));
      expect(
        container.read(tourOffersHighlightsProvider),
        count > 0,
        reason: '$count Highlights',
      );
    }
  });

  test(
    'P22: nur ein freies Highlight in dieser Stadt bringt das Feld',
    () async {
      Fact beside(int id, {FactCity city = inMunich}) =>
          factAt(id, north: id * 200).copyWith(city: city);
      final List<TourHighlightRecord> places = <TourHighlightRecord>[
        for (int id = 1; id <= 4; id++) highlightAt(north: id * 200),
      ];
      Future<bool> offers(
        List<Fact> facts, {
        List<FactId> collected = const <FactId>[],
        City? city = munich,
      }) async => (await open(
        facts,
        places: places,
        collected: collected,
        city: city,
      )).read(tourOffersHighlightsProvider);

      expect(await offers(<Fact>[beside(1)]), isTrue);
      // Eine andere Stadt hilft nicht.
      expect(await offers(<Fact>[beside(1, city: inRome)]), isFalse);
      // Was schon gesammelt ist, kann kein Stopp mehr werden.
      expect(
        await offers(<Fact>[beside(1)], collected: const <FactId>[FactId(1)]),
        isFalse,
      );
      expect(await offers(<Fact>[beside(1)], city: null), isFalse);
    },
  );

  test('die mitgelieferte Liste: Highlight ist, was bestätigt ist', () async {
    final List<TourHighlightRecord> shipped = <TourHighlightRecord>[
      for (final List<TourHighlightRecord> city
          in tourHighlightRecordsByCityName.values)
        ...city,
    ];
    expect(shipped, isNotEmpty);
    // Je Ort eine Geschichte genau dort, die Nummer ist die Stelle.
    final ProviderContainer container = await open(<Fact>[
      for (final (int index, TourHighlightRecord place) in shipped.indexed)
        factAt(index + 1).copyWith(
          coordinates: FactCoordinates(
            latitude: place.latitude,
            longitude: place.longitude,
          ),
        ),
    ]);
    final Set<int> found = highlights(container);
    for (final (int index, TourHighlightRecord place) in shipped.indexed) {
      if (place.isConfirmed) {
        expect(found, contains(index + 1), reason: place.name);
      }
    }
    // Es gibt überhaupt welche, sonst bewiese der Lauf nichts.
    expect(found, isNotEmpty);
  });
}
