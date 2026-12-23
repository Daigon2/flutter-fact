import 'dart:math' as math;

import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_walking_routes.dart';

/// Wann der Fußweg geholt wird, wie viel davon noch vor einem liegt und wann
/// die Luftlinie gilt (P41).
void main() {
  /// [north] und [east] in Metern vom Marienplatz aus.
  MapPosition at(double north, double east) => MapPosition(
    latitude: 48.1351 + north * 180 / (math.pi * 6371000),
    longitude:
        11.582 +
        east * 180 / (math.pi * 6371000 * math.cos(48.1351 * math.pi / 180)),
  );

  List<WalkingPoint> points(List<MapPosition> path) => <WalkingPoint>[
    for (final MapPosition p in path)
      (latitude: p.latitude, longitude: p.longitude),
  ];

  // Erst 500 m nach Osten, dann 500 m nach Norden.
  final MapPosition target = at(500, 500);
  final List<MapPosition> corner = <MapPosition>[
    at(0, 0),
    at(0, 500),
    at(500, 500),
  ];

  group('was vom Weg vor einem liegt', () {
    test('am Start der ganze Weg', () {
      final ahead = wayAhead(corner, user: at(0, 0), target: target);
      expect(ahead.meters, closeTo(1000, 2));
      expect(ahead.off, closeTo(0, 0.1));
      expect(ahead.path.first, at(0, 0));
      expect(ahead.path.last, target);
    });

    test('unterwegs nur der Rest, vom eigenen Punkt aus', () {
      final MapPosition user = at(20, 300);
      final ahead = wayAhead(corner, user: user, target: target);
      expect(ahead.off, closeTo(20, 0.5));
      expect(ahead.meters, closeTo(20 + 200 + 500, 2));
      expect(ahead.path.first, user);
      expect(ahead.path[1].distanceInMetersTo(at(0, 300)), lessThan(1));
      expect(ahead.path[2], corner[1]);
    });

    test('das Stück von der Straße zum Ziel zählt mit', () {
      final ahead = wayAhead(corner, user: at(0, 0), target: at(540, 500));
      expect(ahead.meters, closeTo(1040, 2));
    });

    test('zwei gleiche Stellen hintereinander stören nicht', () {
      final ahead = wayAhead(
        <MapPosition>[at(0, 0), at(0, 0), at(0, 100)],
        user: at(0, 0),
        target: at(0, 100),
      );
      expect(ahead.meters, closeTo(100, 1));
    });
  });

  group('wann gefragt wird', () {
    late FakeWalkingRoutes routes;
    late DateTime now;
    late ProviderContainer container;

    setUp(() {
      routes = FakeWalkingRoutes();
      now = DateTime.utc(2026, 12, 23, 12);
      container = ProviderContainer(
        overrides: [
          walkingRoutesProvider.overrideWithValue(routes),
          wayRouteClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      container.listen(wayRouteProvider, (_, _) {});
    });

    WayRoute shown() => container.read(wayRouteProvider);

    void follow(MapPosition user, {MapPosition? to, bool mayAsk = true}) =>
        container
            .read(wayRouteProvider.notifier)
            .follow(user: user, target: to ?? target, mayAsk: mayAsk);

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    Future<void> arrive([List<MapPosition>? path]) {
      routes.calls.last.answer(points(path ?? corner));
      return settle();
    }

    Future<void> fail([NoRouteReason reason = NoRouteReason.failed]) {
      routes.calls.last.fail(reason);
      return settle();
    }

    test('erst die Luftlinie, dann der Fußweg', () async {
      follow(at(0, 0));
      expect(shown().kind, WayRouteKind.beeline);
      expect(shown().meters, closeTo(707, 2));
      expect(shown().path, isEmpty);

      await arrive();
      expect(shown().kind, WayRouteKind.onFoot);
      expect(shown().meters, closeTo(1000, 2));
    });

    test('Ortungen auf dem Weg fragen nicht noch einmal', () async {
      follow(at(0, 0));
      await arrive();
      for (double east = 10; east <= 500; east += 10) {
        now = now.add(const Duration(seconds: 7));
        follow(at(30, east));
      }
      expect(routes.calls, hasLength(1));
      // An der Ecke, 30 m nördlich davon: die liegen schon auf dem Weg.
      expect(shown().meters, closeTo(470, 3));
    });

    test('solange eine Anfrage läuft, kommt keine zweite', () {
      follow(at(0, 0));
      now = now.add(const Duration(minutes: 5));
      follow(at(-300, 0));
      expect(routes.calls, hasLength(1));
    });

    test('neben dem Weg fragt sie neu und behält ihn solange', () async {
      follow(at(0, 0));
      await arrive();
      now = now.add(const Duration(minutes: 2));
      follow(at(-80, 200));
      expect(routes.calls, hasLength(2));
      expect(shown().kind, WayRouteKind.onFoot);
    });

    test(
      'weit neben dem Weg gilt die Luftlinie, bis der neue da ist',
      () async {
        follow(at(0, 0));
        await arrive();
        now = now.add(const Duration(minutes: 2));
        follow(at(-150, 200));
        expect(shown().kind, WayRouteKind.beeline);

        await arrive(<MapPosition>[at(-150, 200), target]);
        expect(shown().kind, WayRouteKind.onFoot);
      },
    );

    test('nach einem Fehlschlag erst 100 m weiter und 30 Sekunden '
        'später', () async {
      follow(at(0, 0));
      await fail();
      expect(shown().kind, WayRouteKind.beeline);

      now = now.add(const Duration(minutes: 10));
      follow(at(0, 90));
      expect(routes.calls, hasLength(1), reason: 'zu nah an der letzten');

      follow(at(0, 110));
      expect(routes.calls, hasLength(2));
      await fail();

      now = now.add(const Duration(seconds: 29));
      follow(at(0, 230));
      expect(routes.calls, hasLength(2), reason: 'zu früh');
      now = now.add(const Duration(seconds: 1));
      follow(at(0, 230));
      expect(routes.calls, hasLength(3));
    });

    test('nach drei Fehlschlägen ist für diesen Weg Schluss', () async {
      for (int i = 0; i < 6; i++) {
        follow(at(0, i * 110));
        if (i < wayRouteMaxFailures) {
          await fail();
        }
        now = now.add(const Duration(minutes: 1));
      }
      expect(routes.calls, hasLength(wayRouteMaxFailures));

      // Ein neues Ziel beginnt neu.
      follow(at(0, 0), to: at(0, 900));
      expect(routes.calls, hasLength(wayRouteMaxFailures + 1));
    });

    test('solange der Server Pause hat, zählt nichts, und danach kommt der '
        'Weg ohne einen Schritt', () async {
      routes.isPaused = true;
      for (int i = 0; i < 20; i++) {
        follow(at(0, 0));
      }
      expect(routes.calls, isEmpty);
      expect(shown().kind, WayRouteKind.beeline);

      routes.isPaused = false;
      follow(at(0, 0));
      expect(routes.calls, hasLength(1));
      await arrive();
      expect(shown().kind, WayRouteKind.onFoot);
    });

    test('eine Grenze des Servers ist kein Fehlschlag', () async {
      for (int i = 0; i < wayRouteMaxFailures + 1; i++) {
        follow(at(0, i * 110));
        await fail(NoRouteReason.busy);
        now = now.add(const Duration(minutes: 1));
      }
      expect(routes.calls, hasLength(wayRouteMaxFailures + 1));
      follow(at(0, 600));
      await arrive();
      expect(shown().kind, WayRouteKind.onFoot);
    });

    test('eine abgelehnte Frage kommt für diesen Weg nicht wieder', () async {
      follow(at(0, 0));
      await fail(NoRouteReason.refused);
      now = now.add(const Duration(minutes: 5));
      follow(at(0, 300));
      expect(routes.calls, hasLength(1));

      follow(at(0, 300), to: at(0, 900));
      expect(routes.calls, hasLength(2));
    });

    test('mehr als zehn Anfragen gibt es je Weg nicht', () async {
      for (int i = 0; i < 15; i++) {
        final MapPosition user = at(-200.0 * i, 0);
        follow(user);
        if (i < wayRouteMaxQuestions) {
          await arrive(<MapPosition>[user, at(-200.0 * i, 10)]);
        }
        now = now.add(const Duration(minutes: 1));
      }
      expect(routes.calls, hasLength(wayRouteMaxQuestions));
    });

    test('weiter als zehn Kilometer fragt sie nicht', () {
      follow(at(0, 0), to: at(10050, 0));
      expect(routes.calls, isEmpty);
      expect(shown().kind, WayRouteKind.beeline);

      follow(at(100, 0), to: at(10050, 0));
      expect(routes.calls, hasLength(1));
    });

    test('bei verdeckter Karte geht nichts hinaus', () {
      follow(at(0, 0), mayAsk: false);
      expect(routes.calls, isEmpty);
      follow(at(0, 0));
      expect(routes.calls, hasLength(1));
    });

    test('ist der Weg weg, bricht die Anfrage ab und eine späte Antwort '
        'zählt nicht', () async {
      follow(at(0, 0));
      container.read(wayRouteProvider.notifier).clear();
      expect(routes.calls.single.isCancelled, isTrue);
      expect(shown().kind, WayRouteKind.none);

      await arrive();
      expect(shown().kind, WayRouteKind.none);
    });

    test('ein neues Ziel verwirft den alten Weg', () async {
      follow(at(0, 0));
      final FakeWalkingRouteCall old = routes.calls.single;
      follow(at(0, 0), to: at(0, 900));
      expect(old.isCancelled, isTrue);
      old.answer(points(corner));
      await settle();
      expect(shown().kind, WayRouteKind.beeline);
      expect(shown().meters, closeTo(900, 2));
    });

    test('mit dem Kartenbildschirm endet auch die Anfrage', () {
      follow(at(0, 0));
      container.dispose();
      expect(routes.calls.single.isCancelled, isTrue);
    });

    test('kein Zustand verrät Koordinaten', () async {
      follow(at(0, 0));
      await arrive();
      expect('${shown()}', isNot(contains('48')));
    });
  });

  test('ohne Fußwege bleibt alles still', () {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(wayRouteProvider, (_, _) {});
    container
        .read(wayRouteProvider.notifier)
        .follow(user: at(0, 0), target: target, mayAsk: true);
    expect(container.read(wayRouteProvider).kind, WayRouteKind.none);
  });
}
