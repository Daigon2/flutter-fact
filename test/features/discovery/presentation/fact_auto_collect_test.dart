import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/presentation/fact_auto_collect.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kandidaten des automatischen Sammelns, `screen-map.jsx:2362-2391`.
///
/// **Warum diese Tests mit Metern statt mit Koordinaten arbeiten, wo es
/// möglich ist:** weil `fact_proximity_test.dart` beim Rand der 150 genau
/// daran gescheitert ist. Der Rand einer Entfernungsregel ist über zwei
/// Koordinaten nicht ansteuerbar, `2 * R * asin(sqrt(a))` hat dort keine
/// feinere Auflösung. Hier ist der Rand deshalb über eine gesuchte Distanz
/// angefahren, siehe [_positionAtDistance].
void main() {
  /// Ein Punkt in der Innenstadt von München.
  const MapPosition user = MapPosition(latitude: 48.1372, longitude: 11.5756);

  MapOverlayPoint pointAt(String id, MapPosition position) => MapOverlayPoint(
    id: id,
    position: position,
    styleId: 'hist-uncollected',
    state: 'uncollected',
  );

  /// Ein scharfgeschaltetes Gedächtnis, damit der Scan sammeln darf (P29).
  final FactArrivals armed = const FactArrivals.unarmed()
      .scan(const <FactArrivalCandidate>[])
      .arrivals;

  String? arrivedAt(List<MapOverlayPoint> points) => armed
      .scan(
        arrivalCandidatesOf(
          user: user,
          points: points,
          isEligible: (_) => true,
        ),
      )
      .arrivedFactId;

  group('arrivalCandidatesOf mit dem Scan', () {
    test('nimmt nichts, wenn kein Fakt in Reichweite ist', () {
      expect(
        arrivedAt(<MapOverlayPoint>[
          pointAt('1', _positionAtDistance(user, 25)),
          pointAt('2', _positionAtDistance(user, 140)),
        ]),
        isNull,
      );
    });

    test('nimmt den nächsten und nicht den ersten in Reichweite', () {
      // `d <= 18 && d < nearestD` (`screen-map.jsx:2383`). Ohne den zweiten
      // Vergleich stünde hier '1'.
      expect(
        arrivedAt(<MapOverlayPoint>[
          pointAt('1', _positionAtDistance(user, 17)),
          pointAt('2', _positionAtDistance(user, 4)),
          pointAt('3', _positionAtDistance(user, 12)),
        ]),
        '2',
      );
    });

    test('bei gleicher Entfernung gewinnt der frühere in der Liste', () {
      // Mehrere Fakten an einem Gebäude teilen sich die Koordinate; die
      // Reihenfolge der Überlagerung muss deshalb erhalten bleiben.
      final MapPosition shared = _positionAtDistance(user, 9);

      expect(
        arrivedAt(<MapOverlayPoint>[
          pointAt('erster', shared),
          pointAt('zweiter', shared),
        ]),
        'erster',
      );
    });

    test('ein Fakt einen halben Meter dahinter bleibt liegen', () {
      // Absichtlich grob: genau 18,0 Meter sind über zwei Koordinaten nicht
      // erreichbar. Der exakte Rand steht bei [factAutoCollectsAt] in
      // `fact_arrival_test.dart`.
      expect(
        arrivedAt(<MapOverlayPoint>[
          pointAt(
            'knapp draußen',
            _positionAtDistance(user, factAutoCollectRadiusInMeters + 0.5),
          ),
        ]),
        isNull,
      );
    });
  });

  group('arrivalCandidatesOf', () {
    test('überspringt, was nicht in Frage kommt, auch wenn es näher ist', () {
      final List<FactArrivalCandidate> candidates = arrivalCandidatesOf(
        user: user,
        points: <MapOverlayPoint>[
          pointAt('gesammelt', _positionAtDistance(user, 2)),
          pointAt('offen', _positionAtDistance(user, 15)),
        ],
        isEligible: (String factId) => factId != 'gesammelt',
      ).toList();

      expect(candidates.map((c) => c.factId), <String>['offen']);
      expect(candidates.single.distanceInMeters, closeTo(15, 1e-6));
    });

    test(
      'fragt die Eignung, bevor es rechnet, in der Reihenfolge der Liste',
      () {
        final List<String> asked = <String>[];

        final List<FactArrivalCandidate> candidates = arrivalCandidatesOf(
          user: user,
          points: <MapOverlayPoint>[
            pointAt('1', _positionAtDistance(user, 5)),
            pointAt('2', _positionAtDistance(user, 5)),
          ],
          isEligible: (String factId) {
            asked.add(factId);
            return false;
          },
        ).toList();

        expect(asked, <String>['1', '2']);
        expect(candidates, isEmpty);
      },
    );

    test('eine leere Überlagerung gibt keine Kandidaten', () {
      expect(
        arrivalCandidatesOf(
          user: user,
          points: const <MapOverlayPoint>[],
          isEligible: (_) => true,
        ),
        isEmpty,
      );
    });
  });

  group('die Zahlen selbst', () {
    test('die zweite Suche wartet 600 Millisekunden', () {
      // `setTimeout(..., 600)` in `screen-map.jsx:2450`.
      expect(factAutoCollectRescanDelay, const Duration(milliseconds: 600));
    });
  });
}

/// Ein Punkt genau [distanceInMeters] nördlich von [from].
///
/// Über eine Bisektion der Breitendifferenz und **nicht** über eine gerechnete
/// Umkehrung: die Prüfung soll dieselbe Funktion benutzen, die im Code
/// entscheidet, sonst prüft sie zwei Formeln gegeneinander. Der Abbruch bei
/// 60 Schritten ist reichlich, die Halbierung erreicht die Auflösung eines
/// `double` viel früher.
MapPosition _positionAtDistance(MapPosition from, double distanceInMeters) {
  double low = 0;
  double high = 0.01;
  for (int i = 0; i < 60; i++) {
    final double middle = (low + high) / 2;
    final MapPosition candidate = MapPosition(
      latitude: from.latitude + middle,
      longitude: from.longitude,
    );
    if (from.distanceInMetersTo(candidate) < distanceInMeters) {
      low = middle;
    } else {
      high = middle;
    }
  }
  return MapPosition(latitude: from.latitude + high, longitude: from.longitude);
}
