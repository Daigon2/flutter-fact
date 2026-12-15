import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Ankunftsregeln (P29), `screen-map.jsx:2358-2391` am Stand `e24d67d`.
///
/// Mit Metern und nicht mit Koordinaten, aus dem Grund an
/// [factAutoCollectsAt]: über zwei Koordinaten ist der Rand nicht ansteuerbar.
void main() {
  FactArrivalCandidate at(String id, double meters) =>
      FactArrivalCandidate(factId: id, distanceInMeters: meters);

  /// Ein scharfgeschaltetes Gedächtnis ohne vorgemerkte Fakten.
  FactArrivals armed() => const FactArrivals.unarmed()
      .scan(const <FactArrivalCandidate>[])
      .arrivals;

  group('nicht beim App-Start', () {
    test('der erste Scan sammelt nicht, auch direkt neben einem Fakt', () {
      final FactArrivalStep step = const FactArrivals.unarmed().scan(
        <FactArrivalCandidate>[at('7', 0)],
      );

      expect(step.arrivedFactId, isNull);
      expect(step.arrivals.armed, isTrue);
    });

    test('und merkt alles im Radius vor, sodass der zweite auch nicht '
        'sammelt', () {
      final FactArrivals afterStart = const FactArrivals.unarmed().scan(
        <FactArrivalCandidate>[at('7', 5), at('8', 18), at('9', 19)],
      ).arrivals;

      expect(afterStart.hasHandled('7'), isTrue);
      expect(afterStart.hasHandled('8'), isTrue, reason: 'Rand einschließlich');
      expect(afterStart.hasHandled('9'), isFalse, reason: 'außerhalb');
      expect(
        afterStart.scan(<FactArrivalCandidate>[at('7', 5)]).arrivedFactId,
        isNull,
      );
    });

    test('ein Fakt außerhalb beim Start springt beim Ankommen auf', () {
      final FactArrivals afterStart = const FactArrivals.unarmed().scan(
        <FactArrivalCandidate>[at('9', 40)],
      ).arrivals;

      expect(
        afterStart.scan(<FactArrivalCandidate>[at('9', 10)]).arrivedFactId,
        '9',
      );
    });

    test('ein leerer erster Scan schaltet trotzdem scharf', () {
      expect(armed().armed, isTrue);
    });
  });

  group('keine Kette am selben Fleck', () {
    test('beim Aufpoppen kommen alle Fakten im Radius in die Vormerkung', () {
      final FactArrivalStep step = armed().scan(<FactArrivalCandidate>[
        at('fern', 30),
        at('mittel', 12),
        at('nah', 4),
      ]);

      expect(step.arrivedFactId, 'nah');
      expect(step.arrivals.hasHandled('nah'), isTrue);
      expect(step.arrivals.hasHandled('mittel'), isTrue);
      expect(step.arrivals.hasHandled('fern'), isFalse);
      expect(
        step.arrivals.scan(<FactArrivalCandidate>[
          at('mittel', 12),
        ]).arrivedFactId,
        isNull,
        reason: 'der Rescan nach dem Schließen findet den Nachbarn nicht',
      );
    });

    test('ein Vorgemerkter springt auch nach Weggehen nicht wieder auf', () {
      // Die Quelle leert `autoOpenedRef` nie (`sm:2152`). Gebaut wie die
      // PWA, offen als J9.
      FactArrivals arrivals = armed().scan(<FactArrivalCandidate>[
        at('7', 3),
      ]).arrivals;
      arrivals = arrivals.scan(<FactArrivalCandidate>[at('7', 500)]).arrivals;

      expect(
        arrivals.scan(<FactArrivalCandidate>[at('7', 3)]).arrivedFactId,
        isNull,
      );
    });

    test('der Nächste gewinnt, bei Gleichstand der frühere', () {
      expect(
        armed().scan(<FactArrivalCandidate>[
          at('1', 17),
          at('2', 4),
          at('3', 4),
        ]).arrivedFactId,
        '2',
      );
    });

    test('ohne Fakt im Radius bleibt das Gedächtnis gleich', () {
      final FactArrivals before = armed();
      final FactArrivalStep step = before.scan(<FactArrivalCandidate>[
        at('1', 19),
      ]);

      expect(step.arrivedFactId, isNull);
      expect(step.arrivals.hasHandled('1'), isFalse);
    });

    test('das Gedächtnis ist unveränderlich', () {
      final FactArrivals before = armed();
      before.scan(<FactArrivalCandidate>[at('1', 1)]);

      expect(before.hasHandled('1'), isFalse);
    });
  });

  group('factAutoCollectsAt, der Rand exakt', () {
    // `d <= 18` (`sm:2382`), einschließend. E-67 legt beim Tipp `<` fest; diese
    // Zahl hat nur eine Fundstelle, und die ist einschließend.
    test('genau am Radius ja, der nächste double dahinter nicht', () {
      expect(factAutoCollectsAt(18), isTrue);
      expect(factAutoCollectsAt(18 + 4e-15), isFalse);
    });

    test('davor ja, weit dahinter nicht', () {
      expect(factAutoCollectsAt(0), isTrue);
      expect(factAutoCollectsAt(17.9), isTrue);
      expect(factAutoCollectsAt(19), isFalse);
    });

    test('der Radius ist 18 und nicht die 30 aus dem Kommentar', () {
      expect(factAutoCollectRadiusInMeters, 18);
    });
  });

  group('Schritttempo', () {
    test('die Grenze ist 2 m/s, einschließlich', () {
      expect(walkingSpeedLimitInMetersPerSecond, 2);
      expect(isWalkingSpeed(2), isTrue);
      expect(isWalkingSpeed(2 + 4e-16), isFalse);
      expect(isWalkingSpeed(1.4), isTrue);
      expect(isWalkingSpeed(0), isTrue);
      expect(isWalkingSpeed(13.9), isFalse);
    });

    test('unbekannt heißt erlaubt', () {
      // `speedRef.current == null` (`sm:2361`).
      expect(isWalkingSpeed(null), isTrue);
    });
  });

  group('die Sperren', () {
    FactArrivalHold? holdOf({
      bool mapVisible = true,
      bool factOpen = false,
      bool collecting = false,
      bool huntRunning = false,
      double? speed,
      bool factsLoaded = true,
      bool accurateEnough = true,
    }) => factArrivalHoldOf(
      mapVisible: mapVisible,
      factOpen: factOpen,
      collecting: collecting,
      huntRunning: huntRunning,
      speedInMetersPerSecond: speed,
      factsLoaded: factsLoaded,
      accurateEnough: accurateEnough,
    );

    test('ohne Sperre geht der Scan durch', () {
      expect(holdOf(), isNull);
      expect(holdOf(speed: 2), isNull);
    });

    test('jede einzelne Sperre hält ihn an', () {
      expect(holdOf(mapVisible: false), FactArrivalHold.mapHidden);
      expect(holdOf(factOpen: true), FactArrivalHold.factOpen);
      expect(holdOf(collecting: true), FactArrivalHold.collecting);
      expect(holdOf(huntRunning: true), FactArrivalHold.huntRunning);
      expect(holdOf(speed: 2.5), FactArrivalHold.tooFast);
      expect(holdOf(factsLoaded: false), FactArrivalHold.factsLoading);
      expect(holdOf(accurateEnough: false), FactArrivalHold.gpsTooInaccurate);
    });

    test('die Reihenfolge ist die der Quelle', () {
      // Sichtbar vor Blatt vor Animation vor Jagd vor Tempo (`sm:2364-2369`).
      expect(
        holdOf(mapVisible: false, factOpen: true, huntRunning: true, speed: 9),
        FactArrivalHold.mapHidden,
      );
      expect(holdOf(huntRunning: true, speed: 9), FactArrivalHold.huntRunning);
    });
  });
}
