import 'dart:async';

import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_start_choices.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/tour_content_contract.dart';
import '../tour_fixtures.dart';

/// Woher Startpunkte und Themenrouten kommen (RG10, D40).
void main() {
  group('die mitgelieferte Liste, Vertrag:', () {
    tourContentContract(
      open: () async => bundledTourContent,
      citySlug: 'muenchen',
      hasRoutes: false,
    );
  });

  late _FakeContent content;
  setUp(() => content = _FakeContent());

  Future<ProviderContainer> open() async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourContentRepositoryProvider.overrideWithValue(content),
        tourCityProvider.overrideWithValue(_munich),
      ],
    );
    addTearDown(container.dispose);
    container.listen(tourSpotsProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  List<String> ids(ProviderContainer container) => <String>[
    for (final TourStartSpot spot in container.read(tourSpotsProvider)) spot.id,
  ];

  group('Startpunkte', () {
    test('vom Server ersetzen sie die mitgelieferten der Stadt', () async {
      content.spots = <TourStartSpot>[_spot('neu')];
      final ProviderContainer container = await open();
      expect(ids(container), <String>['neu']);
      expect(content.asked, <String>['starts muenchen']);
    });

    test('hat der Server keine, gilt die mitgelieferte Liste', () async {
      final ProviderContainer container = await open();
      expect(ids(container), contains('muc-marienplatz'));
    });

    test('solange er lädt und wenn er ausfällt auch', () async {
      content.waiting = Completer<void>();
      final ProviderContainer container = await open();
      expect(ids(container), contains('muc-marienplatz'));
      content.waiting!.completeError(const TourContentUnavailable('x'));
      await pumpEventQueue();
      expect(ids(container), contains('muc-marienplatz'));
    });

    test('ein Ausfall wird nicht von selbst wiederholt', () async {
      final content = _FakeContent()
        ..waiting = (Completer<void>()
          ..future.ignore()
          ..completeError(const TourContentUnavailable('x')));
      final container = ProviderContainer(
        overrides: [tourContentRepositoryProvider.overrideWithValue(content)],
      );
      addTearDown(container.dispose);
      container
        ..listen(tourStartSpotsProvider('muenchen'), (_, _) {})
        ..listen(themedTourRoutesProvider('muenchen'), (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(content.asked, <String>['starts muenchen', 'routes muenchen']);
    });

    test('nach Themenrouten fragt noch niemand', () async {
      await open();
      expect(content.asked, <String>['starts muenchen']);
    });

    test('ein Name vom Server geht dem mitgelieferten vor', () async {
      content.spots = <TourStartSpot>[_spot('muc-marienplatz')];
      final ProviderContainer container = await open();
      String? name(String id) =>
          container.read(tourSpotProvider(id))?.nameIn('de');
      expect(name('muc-marienplatz'), 'Ort muc-marienplatz');
      // Ein Vorschlag aus einer anderen Stadt behält seinen auch.
      expect(name('pir-tartini'), tourStartSpotOf('pir-tartini')!.nameIn('de'));
      expect(name('gibt-es-nicht'), isNull);
    });
  });
}

const City _munich = City(
  id: CityId('stadt-1'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{},
  countryCode: 'DE',
  center: null,
);

TourStartSpot _spot(String id) => TourStartSpot(
  id: id,
  emoji: '📍',
  names: <String, String>{'de': 'Ort $id', 'en': 'Place $id'},
  latitude: centerLatitude,
  longitude: centerLongitude,
);

class _FakeContent implements TourContentRepository {
  List<TourStartSpot> spots = const <TourStartSpot>[];
  Completer<void>? waiting;
  final List<String> asked = <String>[];

  @override
  Future<List<TourStartSpot>> startSpots(String citySlug) async {
    asked.add('starts $citySlug');
    await waiting?.future;
    return spots;
  }

  @override
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug) async {
    asked.add('routes $citySlug');
    await waiting?.future;
    return const <ThemedTourRoute>[];
  }
}
