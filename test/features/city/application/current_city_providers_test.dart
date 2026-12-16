import 'dart:async';

import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die aktuelle Stadt, `screen-map.jsx:4786-4821`, mit mehreren Städten, ohne
/// Stadt in Reichweite und ohne Städteliste.
void main() {
  const City muenchen = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    center: CityPoint(latitude: 48.1351, longitude: 11.582),
  );
  const City rom = City(
    id: CityId('r'),
    slug: 'rom',
    name: 'Rom',
    center: CityPoint(latitude: 41.896, longitude: 12.4822),
  );
  const CityPoint inMuenchen = CityPoint(latitude: 48.14, longitude: 11.57);
  const CityPoint inRom = CityPoint(latitude: 41.9, longitude: 12.49);
  const CityPoint inReykjavik = CityPoint(latitude: 64.15, longitude: -21.94);

  late _Cameras cameras;
  late _Position position;

  setUp(() {
    cameras = _Cameras();
    position = _Position();
  });

  /// Ein Container mit echter Kartenmitte (über den Kamerastrom) und echter
  /// Regel; nur Liste, Ortung und Host sind gestellt.
  Future<ProviderContainer> containerWith({
    CityRepository repository = const _Cities(<City>[muenchen, rom]),
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        cityRepositoryProvider.overrideWithValue(repository),
        mapHostProvider.overrideWithValue(cameras),
        cityPositionProvider.overrideWith((ref) => ref.watch(_positionSource)),
        _positionSource.overrideWith(() => position),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(cameras.close);
    container
      ..listen(currentCityProvider, (_, _) {})
      ..listen(positionCityProvider, (_, _) {});
    try {
      await container.read(citiesProvider.future);
    } on CityListUnavailable {
      // Der Fehlerfall ist ein Testfall, siehe unten.
    }
    return container;
  }

  Future<void> panTo(CityPoint point) async {
    cameras.emit(point);
    await pumpEventQueue();
  }

  test('ohne Karte und ohne Ortung gibt es keine aktuelle Stadt', () async {
    final ProviderContainer container = await containerWith();
    expect(container.read(currentCityProvider), isNull);
    expect(container.read(positionCityProvider), isNull);
  });

  test('die Kartenmitte bestimmt die Stadt, in beiden Städten', () async {
    final ProviderContainer container = await containerWith();

    await panTo(inMuenchen);
    expect(container.read(currentCityProvider), muenchen);

    await panTo(inRom);
    expect(container.read(currentCityProvider), rom);
  });

  test('vor der ersten Kamera gilt die Ortung', () async {
    final ProviderContainer container = await containerWith();
    position.set(inRom);
    await pumpEventQueue();

    expect(container.read(currentCityProvider), rom);
  });

  test('die Karte geht vor, die Ortung behält ihre eigene Stadt', () async {
    // Wer zu Hause in München die Karte nach Rom schiebt, liest „Rom“, steht
    // aber weiter in München. Davon lebt die Jagd und später das Stadt-Intro.
    final ProviderContainer container = await containerWith();
    position.set(inMuenchen);
    await panTo(inRom);

    expect(container.read(currentCityProvider), rom);
    expect(container.read(positionCityProvider), muenchen);
  });

  test(
    'außerhalb jeder Stadt ist die Antwort keine, nicht die letzte',
    () async {
      final ProviderContainer container = await containerWith();
      await panTo(inMuenchen);
      await panTo(inReykjavik);

      expect(container.read(currentCityProvider), isNull);
    },
  );

  test(
    'eine Kartenmitte ohne Stadt fällt nicht auf die Ortung zurück',
    () async {
      final ProviderContainer container = await containerWith();
      position.set(inMuenchen);
      await panTo(inReykjavik);

      expect(container.read(currentCityProvider), isNull);
      expect(container.read(positionCityProvider), muenchen);
    },
  );

  test('eine leere Städteliste ergibt keine Stadt, ohne Fehler', () async {
    final ProviderContainer container = await containerWith(
      repository: const _Cities(<City>[]),
    );
    await panTo(inMuenchen);

    expect(container.read(citiesProvider).hasError, isFalse);
    expect(container.read(currentCityProvider), isNull);
  });

  test(
    'ohne Netz gibt es keine Stadt, und der Fehler bleibt sichtbar',
    () async {
      final ProviderContainer container = await containerWith(
        repository: const _Offline(),
      );
      position.set(inMuenchen);
      await panTo(inMuenchen);

      expect(container.read(citiesProvider).hasError, isTrue);
      expect(container.read(currentCityProvider), isNull);
      expect(container.read(positionCityProvider), isNull);
    },
  );

  test('eine später geladene Liste setzt die Stadt nach', () async {
    final _Late repository = _Late();
    final ProviderContainer container = ProviderContainer(
      overrides: [
        cityRepositoryProvider.overrideWithValue(repository),
        mapHostProvider.overrideWithValue(cameras),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(cameras.close);
    container.listen(currentCityProvider, (_, _) {});
    await panTo(inRom);
    expect(container.read(currentCityProvider), isNull);

    repository.completer.complete(<City>[muenchen, rom]);
    await pumpEventQueue();
    expect(container.read(currentCityProvider), rom);
  });

  test('innerhalb einer Stadt meldet die Karte keinen Wechsel', () async {
    final ProviderContainer container = await containerWith();
    final List<City?> seen = <City?>[];
    container.listen(currentCityProvider, (_, City? next) => seen.add(next));

    await panTo(inMuenchen);
    await panTo(const CityPoint(latitude: 48.15, longitude: 11.58));
    await panTo(const CityPoint(latitude: 48.16, longitude: 11.59));

    expect(seen, <City>[muenchen]);
  });

  test('ohne App-Komposition ist die Liste leer statt ein Fehler', () async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(citiesProvider.future), isEmpty);
    expect(container.read(cityPositionProvider), isNull);
  });
}

final NotifierProvider<_Position, CityPoint?> _positionSource =
    NotifierProvider<_Position, CityPoint?>(_Position.new);

class _Position extends Notifier<CityPoint?> {
  @override
  CityPoint? build() => null;

  void set(CityPoint value) => state = value;
}

class _Cities implements CityRepository {
  const _Cities(this.cities);
  final List<City> cities;

  @override
  Future<List<City>> fetchCities() async => cities;
}

class _Offline implements CityRepository {
  const _Offline();

  @override
  Future<List<City>> fetchCities() async =>
      throw const CityListUnavailable('SocketException');
}

class _Late implements CityRepository {
  final Completer<List<City>> completer = Completer<List<City>>();

  @override
  Future<List<City>> fetchCities() => completer.future;
}

/// Nur der Kamerastrom; alles andere darf die Stadt nicht anfassen.
class _Cameras implements MapHost {
  final StreamController<MapCameraView> _controller =
      StreamController<MapCameraView>.broadcast();

  void emit(CityPoint center) => _controller.add(
    MapCameraView(
      center: MapPosition(
        latitude: center.latitude,
        longitude: center.longitude,
      ),
      zoom: 14,
      bearing: 0,
      pitch: 35,
    ),
  );

  Future<void> close() => _controller.close();

  @override
  Stream<MapCameraView> get cameraChanges => _controller.stream;

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('unerwartet: ${invocation.memberName}');
}
