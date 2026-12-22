import 'dart:async';

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Karte mit der festen Nadel, ohne Karte geprüft (P99).
class FakeSpotDriver implements MapSpotDriver {
  final List<(MapCameraView, bool)> shown = <(MapCameraView, bool)>[];
  final List<Completer<void>> running = <Completer<void>>[];

  @override
  Future<void> show(MapCameraView view, {required bool animated}) {
    shown.add((view, animated));
    final Completer<void> done = Completer<void>();
    running.add(done);
    return done.future;
  }

  final List<MapPosition> asked = <MapPosition>[];
  final Completer<MapSpotName?> name = Completer<MapSpotName?>();
  late bool Function() isCurrent;

  @override
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  }) {
    asked.add(at);
    this.isCurrent = isCurrent;
    return name.future;
  }
}

MapCameraView at(double latitude, double longitude, {double zoom = 17}) =>
    MapCameraView(
      center: MapPosition(latitude: latitude, longitude: longitude),
      zoom: zoom,
      bearing: 0,
      pitch: 0,
    );

void main() {
  final MapCameraView rome = at(41.9, 12.5);

  test('ohne Karte bewegt sich die Nadel trotzdem', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final List<MapCameraView> settled = <MapCameraView>[];
    picker.settled.listen(settled.add);
    await picker.show(at(42, 12.5), animated: true);
    await pumpEventQueue();
    expect(picker.view, at(42, 12.5));
    expect(settled, <MapCameraView>[at(42, 12.5)]);
  });

  test('eine Karte, die später kommt, springt an die Stelle', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final FakeSpotDriver untouched = FakeSpotDriver();
    picker.attach(untouched);
    expect(untouched.shown, isEmpty, reason: 'steht schon richtig');
    picker.detach(untouched);
    await picker.show(at(42, 12.5), animated: true);
    final FakeSpotDriver late = FakeSpotDriver();
    picker.attach(late);
    expect(late.shown, <(MapCameraView, bool)>[(at(42, 12.5), false)]);
  });

  test('während der Fahrt gilt das Ziel, danach die Karte', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final FakeSpotDriver driver = FakeSpotDriver();
    picker.attach(driver);
    final Future<void> ride = picker.show(at(42, 12.5), animated: true);
    picker.handleMove(at(41.95, 12.5));
    expect(picker.view, at(42, 12.5));
    // Ein Finger hält die Fahrt an: das SDK meldet sie als beendet.
    driver.running.single.complete();
    await ride;
    expect(picker.view, at(41.95, 12.5));
  });

  test('meldet Bewegung nur, wenn sie beginnt und wenn sie endet', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final List<bool> moving = <bool>[];
    picker.moving.listen(moving.add);
    picker
      ..handleMove(at(41.91, 12.5))
      ..handleMove(at(41.92, 12.5))
      ..handleIdle()
      ..handleIdle();
    await pumpEventQueue();
    expect(moving, <bool>[true, false]);
  });

  test('fragt die Karte nach dem Namen unter der Nadel', () async {
    const MapSpotName tal = (name: 'Tal', kind: MapSpotNameKind.street);
    final MapSpotPicker picker = MapSpotPicker(rome);
    expect(await picker.nameHere('de'), isNull, reason: 'noch keine Karte');

    final FakeSpotDriver driver = FakeSpotDriver();
    picker.attach(driver);
    final Future<MapSpotName?> name = picker.nameHere('de');
    driver.name.complete(tal);
    expect(await name, tal);
    expect(driver.asked, <MapPosition>[rome.center]);
  });

  test(
    'ein Name von vorhin gilt nicht mehr, wenn die Karte weiter ist',
    () async {
      final MapSpotPicker picker = MapSpotPicker(rome);
      final FakeSpotDriver driver = FakeSpotDriver();
      picker.attach(driver);
      final Future<MapSpotName?> name = picker.nameHere('de');
      expect(driver.isCurrent(), isTrue);
      picker.handleMove(at(42, 12.5));
      expect(driver.isCurrent(), isFalse);
      driver.name.complete((name: 'Tal', kind: MapSpotNameKind.street));
      expect(await name, isNull);
    },
  );

  test('eine zweite Fahrt überlebt das Ende der ersten', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final FakeSpotDriver driver = FakeSpotDriver();
    picker.attach(driver);
    final Future<void> first = picker.show(at(42, 12.5), animated: true);
    unawaited(picker.show(at(43, 12.5), animated: true));
    driver.running.first.complete();
    await first;
    expect(picker.view, at(43, 12.5));
  });

  test('eine Fahrt, die scheitert, hängt nicht am Ziel fest', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final FakeSpotDriver driver = FakeSpotDriver();
    picker.attach(driver);
    final Future<void> ride = picker.show(at(42, 12.5), animated: true);
    driver.running.single.completeError(StateError('weg'));
    await expectLater(ride, throwsStateError);
    expect(picker.view, rome);
  });

  test(
    'Stillstand wird gemeldet, Bewegung nicht, Zittern auch nicht',
    () async {
      final MapSpotPicker picker = MapSpotPicker(rome);
      final List<MapCameraView> settled = <MapCameraView>[];
      picker.settled.listen(settled.add);
      picker.handleMove(at(41.95, 12.5));
      await pumpEventQueue();
      expect(settled, isEmpty);
      picker.handleIdle();
      await pumpEventQueue();
      expect(settled, <MapCameraView>[at(41.95, 12.5)]);
      picker
        ..handleMove(at(41.950000001, 12.5))
        ..handleIdle();
      await pumpEventQueue();
      expect(settled, hasLength(1));
      picker
        ..handleMove(at(41.950000001, 12.5, zoom: 16))
        ..handleIdle();
      await pumpEventQueue();
      expect(settled, hasLength(2), reason: 'der Zoom zählt auch');
    },
  );

  test('steht die Karte woanders still, gilt sie und nicht das alte Ziel', () {
    // Ein Finger bricht die Fahrt ab, und die Karte meldet ihr Ende nie. Sonst
    // würde ein Ort gespeichert, der nicht unter der Nadel liegt.
    final MapSpotPicker picker = MapSpotPicker(rome)..attach(FakeSpotDriver());
    unawaited(picker.show(at(42, 12.5), animated: true));
    picker
      ..handleMove(at(41.95, 12.5))
      ..handleIdle();
    expect(picker.view, at(41.95, 12.5));
  });

  test('unberührt ist, was noch am Anfang steht', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    expect(picker.isUntouched, isTrue);
    // Die Karte meldet ihren Anfang mit Rundungsrest.
    picker.handleMove(at(41.9000000001, 12.4999999999));
    expect(picker.isUntouched, isTrue);
    picker.handleMove(at(41.9, 12.5, zoom: 16));
    expect(picker.isUntouched, isFalse);
  });

  test('nach dem Schließen meldet nichts mehr etwas', () async {
    final MapSpotPicker picker = MapSpotPicker(rome);
    final FakeSpotDriver driver = FakeSpotDriver();
    picker.attach(driver);
    final Future<void> ride = picker.show(at(42, 12.5), animated: true);
    picker.dispose();
    driver.running.single.complete();
    await ride;
    picker.handleIdle();
  });

  group('Schritte', () {
    test('sind rund und schrumpfen mit dem Zoom', () {
      expect(mapSpotStepInMeters(at(48, 11, zoom: 15)), 100);
      expect(mapSpotStepInMeters(at(48, 11, zoom: 16)), 50);
      expect(mapSpotStepInMeters(at(48, 11)), 20);
      expect(mapSpotStepInMeters(at(48, 11, zoom: 18)), 10);
      expect(mapSpotStepInMeters(at(48, 11, zoom: 20)), 2);
      expect(mapSpotStepInMeters(at(48, 11, zoom: 5)), 100000);
    });

    test('führen genau so weit in die Richtung, wie angesagt', () {
      final MapCameraView from = at(48, 11);
      for (final (MapSpotDirection direction, double bearing)
          in <(MapSpotDirection, double)>[
            (MapSpotDirection.north, 0),
            (MapSpotDirection.east, 90),
            (MapSpotDirection.south, 180),
            (MapSpotDirection.west, 270),
          ]) {
        final MapCameraView to = mapSpotStepped(from, direction);
        expect(
          from.center.distanceInMetersTo(to.center),
          closeTo(20, 0.01),
          reason: direction.name,
        );
        expect(
          from.center.bearingInDegreesTo(to.center) % 360,
          closeTo(bearing, 0.01),
          reason: direction.name,
        );
        expect(to.zoom, from.zoom);
      }
    });

    test('enden vor den Polen und laufen über die Datumsgrenze', () {
      final MapCameraView north = mapSpotStepped(
        at(84.9, 0, zoom: 2),
        MapSpotDirection.north,
      );
      expect(north.center.latitude, 85);
      final MapCameraView east = mapSpotStepped(
        at(0, 179.9, zoom: 5),
        MapSpotDirection.east,
      );
      expect(east.center.longitude, inInclusiveRange(-180, -178));
    });

    test('der Zoom bleibt in den Grenzen der Karte', () {
      expect(mapSpotZoomed(at(48, 11), 1).zoom, 18);
      expect(mapSpotZoomed(at(48, 11, zoom: 19.5), 1).zoom, 20);
      expect(mapSpotZoomed(at(48, 11, zoom: 0.5), -1).zoom, 0);
    });
  });
}
