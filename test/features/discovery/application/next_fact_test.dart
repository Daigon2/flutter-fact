import 'dart:math' as math;

import 'package:fact_app/features/discovery/application/fact_collect_limits.dart';
import 'package:fact_app/features/discovery/application/next_fact.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

/// Welcher Fakt auf der Karte „Nächster Fakt“ steht, `nearbyFact` in
/// `screen-map.jsx:2477-2485` (P27c).
void main() {
  const MapPosition user = MapPosition(latitude: 48.1351, longitude: 11.582);

  /// Ein Punkt in [meters] Metern nördlich des Nutzers.
  MapPosition northOf(double meters) => MapPosition(
    latitude: user.latitude + meters * 180 / (math.pi * 6371000),
    longitude: user.longitude,
  );

  MapOverlayPoint pointAt(String id, double meters) => MapOverlayPoint(
    id: id,
    position: northOf(meters),
    styleId: 'hist-uncollected',
    state: 'uncollected',
  );

  test('nimmt den nächsten offenen Fakt, nicht den ersten der Liste', () {
    // `factsWithDist` ist nach Entfernung sortiert (`:2469-2474`), `find`
    // nimmt den ersten offenen. Ohne den Vergleich stünde hier '1'.
    final MapOverlayPoint? next = pickNextFact(
      user: user,
      candidates: <MapOverlayPoint>[
        pointAt('1', 900),
        pointAt('2', 300),
        pointAt('3', 600),
      ],
      isOpen: (_) => true,
    );

    expect(next?.id, '2');
  });

  test('ein gesammelter Fakt zählt nicht, auch wenn er am nächsten liegt', () {
    final MapOverlayPoint? next = pickNextFact(
      user: user,
      candidates: <MapOverlayPoint>[pointAt('1', 10), pointAt('2', 400)],
      isOpen: (String id) => id != '1',
    );

    expect(next?.id, '2');
  });

  test('es gibt keinen Höchstabstand: auch 40 km weit weg ist der nächste', () {
    // Die Quelle filtert nicht nach Entfernung. Was „zu weit“ ist, entscheidet
    // dort erst die Geschichte des Tages (`MAP_DAILY_FAR_M`), und die gibt es
    // im Neubau noch nicht.
    final MapOverlayPoint? next = pickNextFact(
      user: user,
      candidates: <MapOverlayPoint>[pointAt('weit', 40000)],
      isOpen: (_) => true,
    );

    expect(next?.id, 'weit');
  });

  test('gleich weit: der erste in der Liste gewinnt', () {
    // `Array.prototype.sort` ist stabil, `find` nimmt dann den früheren.
    final MapOverlayPoint? next = pickNextFact(
      user: user,
      candidates: <MapOverlayPoint>[pointAt('a', 200), pointAt('b', 200)],
      isOpen: (_) => true,
    );

    expect(next?.id, 'a');
  });

  group('der gezeigte Fakt bleibt, solange kein anderer klar näher ist', () {
    MapOverlayPoint? pick(
      List<MapOverlayPoint> candidates, {
      required String? shownId,
      bool Function(String id)? isOpen,
    }) => pickNextFact(
      user: user,
      candidates: candidates,
      isOpen: isOpen ?? (_) => true,
      shownId: shownId,
    );

    test('ein paar Meter Unterschied wechseln nicht', () {
      // So groß ist eine gewöhnliche GPS-Schwankung im Stand.
      expect(
        pick(<MapOverlayPoint>[
          pointAt('a', 200),
          pointAt('b', 190),
        ], shownId: 'a')?.id,
        'a',
      );
    });

    test('20 Meter näher reichen beim Gehen noch nicht', () {
      // Mit 15 Metern Vorsprung sprang das Ziel auf künstlichen Wegen durch
      // die Altstadt noch viermal je Stunde gleich wieder zurück (P147).
      expect(
        pick(<MapOverlayPoint>[
          pointAt('a', 200),
          pointAt('b', 180),
        ], shownId: 'a')?.id,
        'a',
      );
    });

    test('ab dem Vorsprung wechselt es', () {
      expect(
        pick(<MapOverlayPoint>[
          pointAt('a', 200),
          pointAt('b', 200 - nextFactLeadInMeters - 1),
        ], shownId: 'a')?.id,
        'b',
      );
    });

    test('wer beim anderen schon einsammeln kann, sieht den anderen', () {
      final double radius = factCollectLimits.radiusInMeters;
      expect(
        pick(<MapOverlayPoint>[
          pointAt('a', radius + 4),
          pointAt('b', radius - 4),
        ], shownId: 'a')?.id,
        'b',
      );
    });

    test('ist der gezeigte gesammelt oder weg, gilt der nächste', () {
      final List<MapOverlayPoint> points = <MapOverlayPoint>[
        pointAt('a', 190),
        pointAt('b', 200),
      ];
      expect(
        pick(points, shownId: 'a', isOpen: (String id) => id != 'a')?.id,
        'b',
      );
      expect(pick(points, shownId: 'verschwunden')?.id, 'a');
    });
  });

  test('ohne offenen Fakt gibt es keinen nächsten', () {
    expect(
      pickNextFact(
        user: user,
        candidates: <MapOverlayPoint>[pointAt('1', 100)],
        isOpen: (_) => false,
      ),
      isNull,
    );
    expect(
      pickNextFact(
        user: user,
        candidates: const <MapOverlayPoint>[],
        isOpen: (_) => true,
      ),
      isNull,
    );
  });
}
