import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/walked_step.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/simulated_fixes.dart';

/// Die eine Regel für gelaufene Meter (E-430), Zahlen aus
/// `docs/rebuild/nv1-rundgang.md`, Abschnitt 4b.
void main() {
  WalkedStep step(
    double north, {
    double accuracy = 5,
    bool isWalking = true,
    double factor = walkedCountingFactor,
    MapPosition? anchor = simulatedOrigin,
  }) => walkedStep(
    anchor: anchor,
    at: offsetPosition(north: north),
    accuracyInMeters: accuracy,
    factor: factor,
    isWalking: isWalking,
  );

  test('die erste brauchbare Ortung setzt nur den Anker', () {
    expect(step(0, anchor: null), WalkedStep.anchored);
    expect(step(0, anchor: null, accuracy: 30), WalkedStep.anchored);
    expect(step(0, anchor: null, accuracy: 30.1), WalkedStep.ignored);
    expect(step(0, anchor: null, accuracy: double.nan), WalkedStep.ignored);
  });

  test('gezählt wird ab 25 m oder der vierfachen Ungenauigkeit', () {
    expect(step(24.9), WalkedStep.ignored);
    expect(step(25.1), WalkedStep.walked);
    expect(step(79, accuracy: 20), WalkedStep.ignored);
    expect(step(80.01, accuracy: 20), WalkedStep.walked);
    expect(step(100, accuracy: 31), WalkedStep.ignored);
  });

  test('gezeichnet wird schon ab der dreifachen', () {
    const double drawing = walkedDrawingFactor;
    expect(step(24.9, factor: drawing), WalkedStep.ignored);
    expect(step(59, accuracy: 20, factor: drawing), WalkedStep.ignored);
    expect(step(60.01, accuracy: 20, factor: drawing), WalkedStep.walked);
  });

  test('über 200 m ist ein Sprung, in der Bahn wird gefahren', () {
    expect(step(199.9), WalkedStep.walked);
    expect(step(200.1), WalkedStep.jumped);
    expect(step(100, isWalking: false), WalkedStep.rode);
    expect(step(300, isWalking: false), WalkedStep.jumped);
    expect(step(10, isWalking: false), WalkedStep.ignored);
  });
}
