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

  group('auf einem Rundgang gehen die Stopps vor (P125)', () {
    FactArrivalCandidate stop(String id, double meters, {bool isDue = false}) =>
        FactArrivalCandidate(
          factId: id,
          distanceInMeters: meters,
          preference: isDue
              ? FactArrivalPreference.dueStop
              : FactArrivalPreference.openStop,
        );

    test('N1: der Stopp gewinnt gegen den näheren Nachbarn, der danach '
        'drankommt', () {
      final List<FactArrivalCandidate> here = <FactArrivalCandidate>[
        at('fremd', 5),
        stop('stopp', 17, isDue: true),
      ];
      final FactArrivalStep first = armed().scan(here);

      expect(first.arrivedFactId, 'stopp');
      expect(first.arrivals.scan(here).arrivedFactId, 'fremd');
    });

    test('N2: erst der Stopp, der dran ist, sonst der nähere', () {
      expect(
        armed().scan(<FactArrivalCandidate>[
          stop('6', 3),
          stop('4', 15, isDue: true),
        ]).arrivedFactId,
        '4',
      );
      expect(
        armed().scan(<FactArrivalCandidate>[
          stop('7', 9),
          stop('6', 3),
        ]).arrivedFactId,
        '6',
      );
    });

    test('N3: ein ausgelassener Stopp hat keinen Vorrang', () {
      expect(
        armed().scan(<FactArrivalCandidate>[
          at('ausgelassen', 2),
          stop('offen', 16),
        ]).arrivedFactId,
        'offen',
      );
    });

    test('springt ein gewöhnlicher Fakt auf, bleibt es bei einem', () {
      final List<FactArrivalCandidate> here = <FactArrivalCandidate>[
        at('1', 5),
        at('2', 9),
      ];
      expect(
        armed().scan(here).arrivals.scan(here).arrivedFactId,
        isNull,
      );
    });

    test('auch ein Stopp springt nicht beim App-Start auf', () {
      final List<FactArrivalCandidate> here = <FactArrivalCandidate>[
        stop('4', 3, isDue: true),
      ];
      final FactArrivalStep start = const FactArrivals.unarmed().scan(here);

      expect(start.arrivedFactId, isNull);
      expect(start.arrivals.scan(here).arrivedFactId, isNull);
      expect(
        start.arrivals.forget(<String>{'4'}).scan(here).arrivedFactId,
        '4',
        reason: 'wer dort losgeht, bekommt ihn',
      );
    });
  });

  group('Wiederkommen ist wieder ein Ankommen (J9)', () {
    // Abweichung von der PWA: die leert `autoOpenedRef` nie (`sm:2152`).

    /// Ein Gedächtnis, in dem Fakt 7 vorgemerkt ist.
    FactArrivals marked() =>
        armed().scan(<FactArrivalCandidate>[at('7', 3)]).arrivals;

    test('wer den Radius mit 10 m Abstand verlässt und wiederkommt, kommt '
        'an', () {
      final FactArrivals away = marked().scan(<FactArrivalCandidate>[
        at('7', 500),
      ]).arrivals;

      expect(away.hasHandled('7'), isFalse);
      expect(away.scan(<FactArrivalCandidate>[at('7', 3)]).arrivedFactId, '7');
    });

    test('die Grenze liegt bei 28 m, genau darauf zählt noch als nah', () {
      expect(factArrivalReleaseMarginInMeters, 10);
      expect(factArrivalReleasesAt(28), isFalse);
      expect(factArrivalReleasesAt(28 + 4e-15), isTrue);
      expect(
        marked()
            .scan(<FactArrivalCandidate>[at('7', 28)])
            .arrivals
            .hasHandled('7'),
        isTrue,
      );
      expect(
        marked()
            .scan(<FactArrivalCandidate>[at('7', 28.1)])
            .arrivals
            .hasHandled('7'),
        isFalse,
      );
    });

    test('GPS-Zittern am Rand löst nichts aus', () {
      FactArrivals arrivals = marked();
      for (final double meters in <double>[17, 19, 16, 24, 18, 27.9, 5, 28]) {
        final FactArrivalStep step = arrivals.scan(<FactArrivalCandidate>[
          at('7', meters),
        ]);
        expect(step.arrivedFactId, isNull, reason: '$meters m');
        arrivals = step.arrivals;
      }
      expect(arrivals.hasHandled('7'), isTrue);
    });

    test('auch was beim Start vorgemerkt wurde, wird frei', () {
      FactArrivals arrivals = const FactArrivals.unarmed().scan(
        <FactArrivalCandidate>[at('7', 5)],
      ).arrivals;
      arrivals = arrivals.scan(<FactArrivalCandidate>[at('7', 40)]).arrivals;

      expect(
        arrivals.scan(<FactArrivalCandidate>[at('7', 5)]).arrivedFactId,
        '7',
      );
    });

    test('frei wird nur, wovon man sich entfernt hat', () {
      // Man geht vom nahen Fakt zum Nachbarn: 7 ist jetzt weit weg, 8 nicht.
      final FactArrivals both = armed().scan(<FactArrivalCandidate>[
        at('7', 3),
        at('8', 12),
      ]).arrivals;
      final FactArrivalStep step = both.scan(<FactArrivalCandidate>[
        at('7', 30),
        at('8', 2),
      ]);

      expect(step.arrivedFactId, isNull);
      expect(step.arrivals.hasHandled('7'), isFalse);
      expect(step.arrivals.hasHandled('8'), isTrue);
    });

    test('was gerade nicht unter den Kandidaten ist, bleibt vorgemerkt', () {
      // Ohne Entfernung weiß niemand, ob man weg war.
      expect(
        marked().scan(const <FactArrivalCandidate>[]).arrivals.hasHandled('7'),
        isTrue,
      );
    });

    test('release allein gibt frei, ohne zu sammeln oder scharfzuschalten', () {
      final FactArrivals released = marked().release(<FactArrivalCandidate>[
        at('7', 40),
        at('8', 1),
      ]);

      expect(released.hasHandled('7'), isFalse);
      expect(released.hasHandled('8'), isFalse);
      expect(
        const FactArrivals.unarmed().release(<FactArrivalCandidate>[
          at('7', 40),
        ]).armed,
        isFalse,
      );
    });

    test('das alte Gedächtnis ändert sich dabei nicht', () {
      final FactArrivals before = marked();
      before.scan(<FactArrivalCandidate>[at('7', 40)]);

      expect(before.hasHandled('7'), isTrue);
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
