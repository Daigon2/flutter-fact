import 'dart:async';

import 'package:fact_app/app/creator/creator_city.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was die Komposition dem Creator über Städte und Karte sagt (P66, P99).
void main() {
  const City munich = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    countryCode: 'DE',
    center: CityPoint(latitude: 48.1351, longitude: 11.582),
  );
  const City vienna = City(
    id: CityId('w'),
    slug: 'wien',
    name: 'Wien',
    countryCode: 'AT',
    center: CityPoint(latitude: 48.2082, longitude: 16.3738),
  );
  late _Host host;

  Future<ProviderContainer> container({
    CityPoint? lastFix,
    List<City> cities = const <City>[munich, vienna],
    bool offline = false,
  }) async {
    host = _Host();
    addTearDown(host.close);
    final ProviderContainer container = ProviderContainer(
      retry: (int count, Object error) => null,
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        mapHostProvider.overrideWithValue(host),
        cityPositionProvider.overrideWith((ref) => lastFix),
        citiesProvider.overrideWith(
          (ref) => offline ? throw StateError('offline') : cities,
        ),
        creatorCityAtProvider.overrideWith(creatorCityAtOf),
        creatorCitiesKnownProvider.overrideWith(creatorCitiesKnownOf),
        creatorMapStartProvider.overrideWith(creatorMapStartOf),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(creatorMapStartProvider, (_, _) {})
      ..listen(creatorCitiesKnownProvider, (_, _) {});
    try {
      await container.read(citiesProvider.future);
    } on StateError {
      // Der Fall ohne Liste.
    }
    return container;
  }

  MapCameraView start(ProviderContainer c) => c.read(creatorMapStartProvider);

  test('die letzte Ortung geht vor, nah dran', () async {
    final ProviderContainer c = await container(
      lastFix: const CityPoint(latitude: 53.55, longitude: 9.99),
    );
    host.move(vienna.center!);
    expect(start(c).center.latitude, 53.55);
    expect(start(c).zoom, 17);
  });

  test('sonst die Stadt, die die Karte zeigt', () async {
    final ProviderContainer c = await container();
    host.move(const CityPoint(latitude: 48.21, longitude: 16.4));
    expect(start(c).center.latitude, vienna.center!.latitude);
    expect(start(c).center.longitude, vienna.center!.longitude);
  });

  test('der Platzhalter der Karte ist keine Auskunft: ohne Standort beginnt '
      'niemand in München, nur weil FACT dort startet', () async {
    final ProviderContainer c = await container();
    final MapPosition placeholder = MapPage.placeholderCamera.center;
    host.move(
      CityPoint(
        latitude: placeholder.latitude,
        longitude: placeholder.longitude,
      ),
    );
    // Die Mitte zwischen allen Städten, von weit weg.
    expect(start(c).center.longitude, closeTo((11.582 + 16.3738) / 2, 1e-9));
    expect(start(c).zoom, 4);
  });

  test('ohne Städte bleibt die weite Ansicht', () async {
    expect(start(await container(cities: <City>[])), creatorWorldView);
    final ProviderContainer offline = await container(offline: true);
    expect(start(offline), creatorWorldView);
    expect(offline.read(creatorCitiesKnownProvider), isFalse);
  });

  test('die Stadt am Ort, und weit weg keine', () async {
    final ProviderContainer c = await container();
    expect(c.read(creatorCitiesKnownProvider), isTrue);
    expect(c.read(creatorCityAtProvider)(48.2, 11.6)?.cityId, 'm');
    expect(c.read(creatorCityAtProvider)(39.5, 2.7), isNull);
  });
}

class _Host implements MapHost {
  final StreamController<MapCameraView> _changes =
      StreamController<MapCameraView>.broadcast(sync: true);

  @override
  Stream<MapCameraView> get cameraChanges => _changes.stream;

  void move(CityPoint center) => _changes.add(
    MapCameraView(
      center: MapPosition(
        latitude: center.latitude,
        longitude: center.longitude,
      ),
      zoom: 14,
      bearing: 0,
      pitch: 0,
    ),
  );

  Future<void> close() => _changes.close();

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('$invocation');
}
