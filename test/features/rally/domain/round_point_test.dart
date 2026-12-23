import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der grobe Startpunkt (E-471): Andere sehen die Gegend, nicht die Haustür.
void main() {
  double metres(RoundPoint a, RoundPoint b) {
    const double perDegree = 111194.93;
    final double north = (a.latitude - b.latitude) * perDegree;
    final double east =
        (a.longitude - b.longitude) *
        perDegree *
        math.cos(a.latitude * math.pi / 180);
    return math.sqrt(north * north + east * east);
  }

  const List<RoundPoint> places = <RoundPoint>[
    RoundPoint(48.137154, 11.576124),
    RoundPoint(53.550341, 10.000654),
    RoundPoint(-33.868820, 151.209296),
    RoundPoint(64.146582, -21.942635),
    RoundPoint(0.000031, -0.000042),
  ];

  for (final RoundPoint exact in places) {
    test('$exact: nah genug für den Treffpunkt, nicht genau', () {
      expect(metres(exact, exact.coarse), lessThan(75));
      expect(metres(exact, exact.coarse), greaterThan(1));
      // Zweimal gröber machen verschiebt nichts mehr.
      expect(exact.coarse.coarse, exact.coarse);
    });
  }

  test('viele Runden vom selben Platz verraten im Mittel nicht mehr', () {
    // GPS streut um ein paar Meter. Jede Runde nennt denselben Punkt.
    final Set<RoundPoint> sent = <RoundPoint>{
      for (int i = 0; i < 100; i++)
        RoundPoint(
          48.13716 + (i % 10 - 5) * 0.00002,
          11.57606 + (i ~/ 10 - 5) * 0.00002,
        ).coarse,
    };
    expect(sent, hasLength(1));
  });

  test('wer nebenan wohnt, sieht gleich aus: rund 100 m je Feld', () {
    final Set<RoundPoint> cells = <RoundPoint>{
      for (int i = 0; i < 1000; i++)
        RoundPoint(48.1371, 11.5 + i * 1 / 74205).coarse,
    };
    // Ein Kilometer nach Osten, jeder Meter einmal.
    expect(cells.length, inInclusiveRange(10, 11));
  });
}
