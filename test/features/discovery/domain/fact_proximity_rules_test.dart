import 'package:fact_app/features/discovery/domain/fact_proximity_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Nähe-Regeln als Domäne (P17): Radien, nächster Fakt, Tipp-Entscheidung.
///
/// Mit Metern und nicht mit Koordinaten, aus dem Grund an `factTapCollectsAt`:
/// über zwei Koordinaten ist ein Rand wie genau 150,0 m nicht ansteuerbar,
/// und dann wäre `<` von `<=` durch keinen Test zu unterscheiden.
void main() {
  /// Die Grenzen des Servers, wie `CollectAttempt` sie spiegelt. Hier als
  /// Zahl, weil die Domäne von `collection` nichts wissen darf; dass die
  /// Verdrahtung dieselben Zahlen nimmt, prüft `fact_collect_decision_test`.
  const FactCollectLimits limits = FactCollectLimits(
    radiusInMeters: 50,
    maxAccuracyInMeters: 30,
  );

  group('Der Nähe-Radius', () {
    test('ist 150 m und schließt die Kante aus', () {
      expect(factProximityRadiusInMeters, 150);
      expect(factIsNearAt(149.999), isTrue);
      expect(factIsNearAt(150), isFalse);
      expect(factIsNearAt(150.001), isFalse);
    });

    test('auf dem Fakt selbst ist man nah', () {
      expect(factIsNearAt(0), isTrue);
    });

    test('die Betonung ist 1 auf dem Fakt, ½ in der Mitte, 0 am Rand', () {
      expect(factEmphasisAt(0), 1);
      expect(factEmphasisAt(75), 0.5);
      expect(factEmphasisAt(150), 0);
    });
  });

  group('Der Sammel-Radius', () {
    test('schließt die Kante aus (E-67)', () {
      expect(limits.collectsAt(49.999), isTrue);
      expect(limits.collectsAt(50), isFalse);
      expect(limits.collectsAt(50.001), isFalse);
    });

    test('die fehlenden Meter sind 0 innerhalb und der Rest außerhalb', () {
      expect(limits.metersToCollectAt(10), 0);
      expect(limits.metersToCollectAt(50), 0);
      expect(limits.metersToCollectAt(80), 30);
    });
  });

  group('Die Genauigkeit', () {
    test('30 m gehen, 30,001 m nicht', () {
      expect(limits.isAccurateEnough(30), isTrue);
      expect(limits.isAccurateEnough(30.001), isFalse);
    });

    test('ohne Angabe, unendlich oder NaN ist nie genau genug', () {
      expect(limits.isAccurateEnough(null), isFalse);
      expect(limits.isAccurateEnough(double.infinity), isFalse);
      expect(limits.isAccurateEnough(double.nan), isFalse);
    });

    test('E-154: eine negative Genauigkeit ist ungültig, nicht perfekt', () {
      // iOS meldet eine ungültige Ortung mit negativer `horizontalAccuracy`.
      // `CollectAttempt.precheck` lehnt sie ab; bis P17 hätten Tipp und
      // Ankunft sie als „sehr genau“ durchgelassen.
      expect(limits.isAccurateEnough(-1), isFalse);
      expect(limits.isAccurateEnough(0), isTrue);
    });
  });

  group('Die Tipp-Entscheidung', () {
    test('ohne Ortung nie sammeln, sondern die Vorschau', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: null,
        accuracyInMeters: 5,
        limits: limits,
      );

      expect(decision.action, FactTapAction.teaser);
      expect(decision.distanceInMeters, isNull);
      expect(decision.metersToCollect, isNull);
      expect(decision.isLocked, isFalse);
    });

    test('nah, genau und langsam: sammeln', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: 49.999,
        accuracyInMeters: 30,
        speedInMetersPerSecond: 2,
        limits: limits,
      );

      expect(decision.collects, isTrue);
      expect(decision.metersToCollect, 0);
    });

    test('genau am Sammelradius: Vorschau mit 0 fehlenden Metern', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: 50,
        accuracyInMeters: 5,
        limits: limits,
      );

      expect(decision.collects, isFalse);
      expect(decision.isLocked, isFalse);
      expect(decision.metersToCollect, 0);
    });

    test('außerhalb zählen weder Genauigkeit noch Tempo', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: 120,
        accuracyInMeters: null,
        speedInMetersPerSecond: 30,
        limits: limits,
      );

      expect(decision.collects, isFalse);
      expect(decision.gpsTooInaccurate, isFalse);
      expect(decision.tooFast, isFalse);
      expect(decision.metersToCollect, 70);
    });

    test('ungenau geht vor zu schnell', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: 10,
        accuracyInMeters: 31,
        speedInMetersPerSecond: 30,
        limits: limits,
      );

      expect(decision.gpsTooInaccurate, isTrue);
      expect(decision.tooFast, isFalse);
      expect(decision.isLocked, isTrue);
    });

    test('über 2 m/s gesperrt, unbekanntes Tempo erlaubt', () {
      expect(
        decideFactTapAt(
          distanceInMeters: 10,
          accuracyInMeters: 5,
          speedInMetersPerSecond: 2.001,
          limits: limits,
        ).tooFast,
        isTrue,
      );
      expect(
        decideFactTapAt(
          distanceInMeters: 10,
          accuracyInMeters: 5,
          limits: limits,
        ).collects,
        isTrue,
      );
    });

    test('E-154: mit negativer Genauigkeit wird nicht gesammelt', () {
      final FactTapDecision decision = decideFactTapAt(
        distanceInMeters: 10,
        accuracyInMeters: -1,
        limits: limits,
      );

      expect(decision.collects, isFalse);
      expect(decision.gpsTooInaccurate, isTrue);
    });
  });

  group('Wer nah ist', () {
    double distanceOf((String, double) fact) => fact.$2;

    test('eine leere Liste ergibt eine leere Liste', () {
      expect(
        factsInProximity(const <(String, double)>[], distanceOf: distanceOf),
        isEmpty,
      );
    });

    test('nur unter 150 m, aufsteigend nach Entfernung', () {
      expect(
        factsInProximity(const <(String, double)>[
          ('a', 120),
          ('b', 150),
          ('c', 3),
          ('d', 149.999),
        ], distanceOf: distanceOf).map(((String, double) f) => f.$1),
        <String>['c', 'a', 'd'],
      );
    });

    test('bei gleicher Entfernung bleibt die Reihenfolge der Eingabe', () {
      // Mehr als 32 Einträge, weil `List.sort` darunter zufällig stabil ist
      // (Einfügesortierung) und darüber nicht zugesagt.
      final List<(String, double)> facts = <(String, double)>[
        for (int i = 0; i < 40; i++) ('f$i', (i % 2) * 10.0),
      ];

      final List<String> ids = factsInProximity(
        facts,
        distanceOf: distanceOf,
      ).map(((String, double) f) => f.$1).toList();

      expect(ids, <String>[
        for (int i = 0; i < 40; i += 2) 'f$i',
        for (int i = 1; i < 40; i += 2) 'f$i',
      ]);
    });
  });

  group('Der nächste', () {
    double distanceOf((String, double) fact) => fact.$2;

    test('ohne Kandidaten gibt es keinen', () {
      expect(
        nearestFact(const <(String, double)>[], distanceOf: distanceOf),
        isNull,
      );
    });

    test('ohne Höchstabstand: auch 40 km weit weg ist er der nächste', () {
      expect(
        nearestFact(const <(String, double)>[
          ('weit', 40000),
          ('weiter', 41000),
        ], distanceOf: distanceOf)?.$1,
        'weit',
      );
    });

    test('bei Gleichstand gewinnt der frühere', () {
      expect(
        nearestFact(const <(String, double)>[
          ('x', 30),
          ('a', 10),
          ('b', 10),
        ], distanceOf: distanceOf)?.$1,
        'a',
      );
    });

    test('jede Entfernung wird genau einmal gefragt', () {
      int calls = 0;
      nearestFact(
        const <(String, double)>[('a', 1), ('b', 2), ('c', 3)],
        distanceOf: ((String, double) f) {
          calls++;
          return f.$2;
        },
      );
      expect(calls, 3);
    });
  });
}
