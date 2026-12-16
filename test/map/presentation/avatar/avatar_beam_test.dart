import 'dart:math' as math;

import 'package:fact_app/map/presentation/avatar/avatar_beam.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Lichtkegel, `screen-map.jsx:787-797` und `:2690-2705`, P30.
void main() {
  group('avatarBeamTurnDegrees', () {
    test('Norden oben: der Kegel zeigt die Blickrichtung selbst', () {
      expect(
        avatarBeamTurnDegrees(headingDegrees: 90, mapBearingDegrees: 0),
        90,
      );
    });

    test('dreht die Karte mit, zeigt er nach vorn', () {
      // Bei „mitdrehen“ steht die Karte auf der Blickrichtung, `rel ≈ 0`.
      expect(
        avatarBeamTurnDegrees(headingDegrees: 213, mapBearingDegrees: 213),
        0,
      );
    });

    test('die Kartenrichtung wird abgezogen und nicht addiert', () {
      expect(
        avatarBeamTurnDegrees(headingDegrees: 90, mapBearingDegrees: 30),
        60,
      );
    });

    test('über die Nordrichtung hinweg der kurze Weg', () {
      expect(
        avatarBeamTurnDegrees(headingDegrees: 10, mapBearingDegrees: 350),
        20,
      );
      expect(
        avatarBeamTurnDegrees(headingDegrees: 350, mapBearingDegrees: 10),
        -20,
      );
    });
  });

  group('avatarBeamTransform', () {
    /// Wohin die Spitze der Öffnung zeigt, ein Punkt 100 vor der Spitze.
    Offset tipOf(Matrix4 transform) {
      final Offset tip = MatrixUtils.transformPoint(
        transform,
        const Offset(0, -100),
      );
      return Offset(
        (tip.dx * 1000).roundToDouble() / 1000,
        (tip.dy * 1000).roundToDouble() / 1000,
      );
    }

    test('ohne Drehung und Neigung zeigt er nach oben', () {
      expect(
        tipOf(
          avatarBeamTransform(
            headingDegrees: 0,
            mapBearingDegrees: 0,
            pitchDegrees: 0,
          ),
        ),
        const Offset(0, -100),
      );
    });

    test('nach Osten zeigt er nach rechts', () {
      // Im Uhrzeigersinn positiv, wie `rotateZ` in CSS.
      expect(
        tipOf(
          avatarBeamTransform(
            headingDegrees: 90,
            mapBearingDegrees: 0,
            pitchDegrees: 0,
          ),
        ),
        const Offset(100, 0),
      );
    });

    test('die Neigung staucht ihn in der Höhe, ohne Perspektive', () {
      // 60° Neigung: cos 60° = 0,5, aus 100 nach oben werden 50.
      expect(
        tipOf(
          avatarBeamTransform(
            headingDegrees: 0,
            mapBearingDegrees: 0,
            pitchDegrees: 60,
          ),
        ),
        const Offset(0, -50),
      );
    });

    test('erst drehen, dann kippen', () {
      // Nach Osten gedreht liegt der Kegel waagerecht; das Kippen um die
      // waagerechte Achse ändert daran nichts. Andersherum multipliziert
      // käme ein gestauchter, schräger Kegel heraus.
      final Offset tip = tipOf(
        avatarBeamTransform(
          headingDegrees: 90,
          mapBearingDegrees: 0,
          pitchDegrees: 60,
        ),
      );
      expect(tip, const Offset(100, 0));
    });
  });

  test('der Keil ist der der Quelle: rund 50° Öffnung, Radius 118', () {
    final double halfAngle =
        math.atan(avatarBeamHalfWidth / avatarBeamChordDepth) * 180 / math.pi;
    expect(halfAngle, closeTo(25.05, 0.01));
    // Die Ecken liegen auf dem Bogen: √(50² + 107²) = 118,1.
    expect(
      math.sqrt(
        avatarBeamHalfWidth * avatarBeamHalfWidth +
            avatarBeamChordDepth * avatarBeamChordDepth,
      ),
      closeTo(avatarBeamRadius, 0.2),
    );
  });
}
