import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_choices.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Was die Stadt hergibt und wo ihre Rundgänge beginnen können (P133,
/// Abschnitte 4 und 11).
void main() {
  const City munich = City(
    id: CityId('stadt-1'),
    slug: 'muenchen',
    name: 'München',
  );
  const City goettingen = City(
    id: CityId('stadt-2'),
    slug: 'goettingen',
    name: 'Göttingen',
  );
  const MapPosition marienplatz = MapPosition(
    latitude: 48.1373,
    longitude: 11.5755,
  );
  const MapPosition gaertnerplatz = MapPosition(
    latitude: 48.1316,
    longitude: 11.5762,
  );
  const MapPosition theresienwiese = MapPosition(
    latitude: 48.1316,
    longitude: 11.5498,
  );
  const MapPosition olympiapark = MapPosition(
    latitude: 48.1743,
    longitude: 11.5537,
  );
  const MapPosition gaenseliesel = MapPosition(
    latitude: 51.5333,
    longitude: 9.9355,
  );
  const MapPosition goettingenStation = MapPosition(
    latitude: 51.5363,
    longitude: 9.9268,
  );

  late List<Fact> facts;
  late List<MapPosition> highlights;
  setUp(() {
    facts = <Fact>[];
    highlights = <MapPosition>[];
  });

  MapPosition north(MapPosition from, double meters) => MapPosition(
    latitude: from.latitude + meters / metersPerDegree,
    longitude: from.longitude,
  );

  /// [count] Geschichten in einer Reihe, zehn Meter auseinander.
  void stories(
    int count,
    City city,
    MapPosition place, {
    String categoryId = 'hist',
  }) {
    for (int n = 0; n < count; n++) {
      final MapPosition at = north(place, 10.0 * n);
      facts.add(
        factAt(facts.length + 1, categoryId: categoryId).copyWith(
          city: FactCity(city.name),
          coordinates: FactCoordinates(
            latitude: at.latitude,
            longitude: at.longitude,
          ),
        ),
      );
    }
  }

  Future<ProviderContainer> open({
    City? here,
    City? onMap,
    MapPosition? position,
    double accuracy = 10,
    int collected = 0,
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourClockProvider.overrideWithValue(() => tourStartedAt),
        tourFixProvider.overrideWithValue(
          position == null
              ? null
              : TourFix(
                  position: position,
                  accuracyInMeters: accuracy,
                  measuredAt: tourStartedAt,
                ),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(<FactId>[
            for (int n = 1; n <= collected; n++) FactId(n),
          ]),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
        positionCityProvider.overrideWithValue(here),
        currentCityProvider.overrideWithValue(onMap),
        tourHighlightRecordsProvider.overrideWithValue(<TourHighlightRecord>[
          for (final MapPosition at in highlights)
            (
              name: 'Ort',
              wikidataId: 'Q1',
              latitude: at.latitude,
              longitude: at.longitude,
              languages: 8,
              isConfirmed: true,
            ),
        ]),
      ],
    );
    addTearDown(container.dispose);
    container.listen(tourCityStandProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  group('Was die Stadt hergibt', () {
    test('drei Geschichten reichen, zwei nicht', () async {
      for (final (int count, int collected, TourCityStand expected)
          in <(int, int, TourCityStand)>[
            (0, 0, TourCityStand.noTours),
            (2, 0, TourCityStand.noTours),
            (2, 2, TourCityStand.noTours),
            (3, 0, TourCityStand.ready),
            (4, 1, TourCityStand.ready),
            (4, 2, TourCityStand.almostAllKnown),
            (4, 4, TourCityStand.allKnown),
          ]) {
        facts = <Fact>[];
        stories(count, munich, marienplatz);
        final ProviderContainer container = await open(
          here: munich,
          collected: collected,
        );
        expect(
          container.read(tourCityStandProvider),
          expected,
          reason: '$count Geschichten, $collected gesammelt',
        );
      }
    });

    test('ohne Stadt gibt es keine Rundgänge', () async {
      stories(5, munich, marienplatz);
      final ProviderContainer container = await open();
      expect(container.read(tourCityStandProvider), TourCityStand.noTours);
    });

    test('nur die freien Geschichten der Stadt zählen', () async {
      stories(4, munich, marienplatz);
      stories(5, goettingen, gaenseliesel);
      final ProviderContainer container = await open(
        here: munich,
        collected: 1,
      );
      expect(
        container
            .read(tourCityStoriesProvider)
            .map((Fact fact) => fact.id.value),
        <int>[2, 3, 4],
      );
    });

    test('ein Thema ohne freie Geschichte steht nicht zur Wahl', () async {
      stories(1, munich, marienplatz, categoryId: 'myth');
      stories(3, munich, marienplatz);
      stories(1, munich, marienplatz, categoryId: 'geo');
      stories(1, goettingen, gaenseliesel, categoryId: 'arch');
      final ProviderContainer container = await open(
        here: munich,
        collected: 1,
      );
      expect(container.read(tourTopicsProvider), <FactTopic>[
        FactTopic.history,
        FactTopic.nature,
      ]);
    });

    test('hier alles bekannt, dann gilt die Stadt auf der Karte', () async {
      stories(3, munich, marienplatz);
      stories(3, goettingen, gaenseliesel);
      expect(
        (await open(here: munich, onMap: goettingen)).read(tourCityProvider),
        munich,
      );
      final ProviderContainer known = await open(
        here: munich,
        onMap: goettingen,
        collected: 3,
      );
      expect(known.read(tourCityProvider), goettingen);
      expect(known.read(tourCityStandProvider), TourCityStand.ready);
    });
  });

  group('Vorschläge für den Start', () {
    List<String> near(TourStartChoices choices) => <String>[
      for (final TourSpotChoice choice in choices.near) choice.spot.id,
    ];

    test('die zwei nächsten, an denen drei Geschichten liegen', () async {
      stories(3, munich, olympiapark);
      stories(3, munich, theresienwiese);
      stories(2, munich, marienplatz);
      stories(3, munich, north(gaertnerplatz, -300));
      final ProviderContainer container = await open(
        here: munich,
        position: gaertnerplatz,
      );
      final TourStartChoices choices = container.read(
        tourStartChoicesProvider(false),
      );
      expect(choices.highlights, isNull);
      expect(near(choices), <String>[
        'muc-gaertnerplatz',
        'muc-theresienwiese',
      ]);
      // Von Hand: 0,0264 Grad Länge auf 48,13 Grad Breite.
      expect(choices.near.last.meters, closeTo(1960, 10));
    });

    test('G3: keine Highlights in der Nähe, dann führt der Ort mit den '
        'meisten die Liste an', () async {
      stories(3, munich, olympiapark);
      stories(3, munich, theresienwiese);
      stories(4, munich, gaertnerplatz);
      highlights = <MapPosition>[olympiapark, gaertnerplatz];
      final ProviderContainer container = await open(
        here: munich,
        position: north(olympiapark, 1600),
      );
      final TourStartChoices choices = container.read(
        tourStartChoicesProvider(true),
      );
      expect(choices.highlights!.spot.id, 'muc-gaertnerplatz');
      // Neben dieser Zeile ist nur noch Platz für einen Ort.
      expect(near(choices), <String>['muc-olympiapark']);
      expect(
        container.read(tourStartChoicesProvider(false)).highlights,
        isNull,
        reason: 'keine Highlights gewählt',
      );
    });

    test('G3: genauso in Göttingen', () async {
      stories(3, goettingen, goettingenStation);
      stories(3, goettingen, gaenseliesel);
      highlights = <MapPosition>[gaenseliesel];
      final ProviderContainer container = await open(
        here: goettingen,
        position: north(gaenseliesel, 3000),
      );
      final TourStartChoices choices = container.read(
        tourStartChoicesProvider(true),
      );
      expect(choices.highlights!.spot.id, 'goe-markt');
      expect(choices.highlights!.meters, closeTo(3000, 10));
      expect(near(choices), <String>['goe-bahnhof']);
    });

    test('ein Highlight bis 1,5 km reicht, dann fehlt die Zeile', () async {
      stories(3, munich, olympiapark);
      highlights = <MapPosition>[olympiapark];
      for (final (double meters, Matcher expected) in <(double, Matcher)>[
        (1490, isNull),
        (1560, isNotNull),
      ]) {
        final ProviderContainer container = await open(
          here: munich,
          position: north(olympiapark, meters),
        );
        expect(
          container.read(tourStartChoicesProvider(true)).highlights,
          expected,
          reason: '$meters m',
        );
      }
    });

    test('ohne Standort stehen die Orte mit den meisten vorn', () async {
      stories(3, munich, olympiapark);
      stories(5, munich, theresienwiese);
      stories(4, munich, gaertnerplatz);
      final ProviderContainer container = await open(onMap: munich);
      final TourStartChoices choices = container.read(
        tourStartChoicesProvider(false),
      );
      expect(near(choices), <String>[
        'muc-theresienwiese',
        'muc-gaertnerplatz',
      ]);
      expect(choices.near.first.meters, isNull);
    });

    test('wer woanders ist, bekommt keine Entfernung aus der Ferne', () async {
      stories(3, goettingen, gaenseliesel);
      final ProviderContainer container = await open(
        here: munich,
        onMap: goettingen,
        position: marienplatz,
      );
      final TourStartChoices choices = container.read(
        tourStartChoicesProvider(false),
      );
      expect(near(choices), <String>['goe-markt']);
      expect(choices.near.single.meters, isNull);
    });
  });

  test('wie viel rund um die Nadel liegt, zählt bis 800 m', () async {
    stories(6, munich, marienplatz);
    TourStoriesAround around(int count, double meters) => tourStoriesAround(
      north(marienplatz, -meters),
      facts.take(count).toList(),
    );
    expect(around(6, 700), TourStoriesAround.many);
    expect(around(5, 700), TourStoriesAround.some);
    expect(around(3, 700), TourStoriesAround.some);
    expect(around(2, 700), TourStoriesAround.few);
    expect(around(1, 700), TourStoriesAround.few);
    expect(around(0, 700), TourStoriesAround.none);
    expect(around(6, 805), TourStoriesAround.none);
  });
}
