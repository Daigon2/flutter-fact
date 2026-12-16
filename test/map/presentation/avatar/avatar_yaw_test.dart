import 'package:fact_app/map/presentation/avatar/avatar_beam.dart';
import 'package:fact_app/map/presentation/avatar/avatar_yaw.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Drehung der Figur in die Blickrichtung (P31b),
/// `screen-map.jsx:2691-2698`: `setYaw(−(heading ?? 0 − bearing) · π/180)`.
void main() {
  int yaw(double? heading, double bearing) => avatarFigureYawDegrees(
    headingDegrees: heading,
    mapBearingDegrees: bearing,
  );

  group('ohne Kopfwert gilt Norden', () {
    test('bei Norden oben dreht sich nichts', () {
      expect(yaw(null, 0), 0);
    });

    test('auf gedrehter Karte steht die Figur fest in der Welt', () {
      // Karte um 30° gedreht: Norden liegt auf dem Bildschirm 30° links,
      // die Figur dreht sich um +30 (gegen den Uhrzeigersinn) mit.
      expect(yaw(null, 30), 30);
      expect(yaw(null, 300), -60);
    });
  });

  group('mit Kopfwert', () {
    test(
      'Blick nach Osten bei Norden oben: eine Vierteldrehung nach rechts',
      () {
        expect(yaw(90, 0), -90);
      },
    );

    test('bei „mitdrehen“ zeigt die Figur nach vorn', () {
      // Die Karte folgt dem Kompass, `rel ≈ 0`.
      expect(yaw(137, 137), 0);
    });

    test('immer das Gegenstück zum Kegel', () {
      for (final (double heading, double bearing) in <(double, double)>[
        (0, 0),
        (45, 10),
        (350, 20),
        (10, 350),
        (179, 0),
        (200, 0),
      ]) {
        final double beam = avatarBeamTurnDegrees(
          headingDegrees: heading,
          mapBearingDegrees: bearing,
        );
        final int figure = yaw(heading, bearing);
        expect(
          ((figure + beam) % 360).abs() < 0.5 ||
              ((figure + beam) % 360 - 360).abs() < 0.5,
          isTrue,
          reason:
              'heading $heading, bearing $bearing: Kegel $beam, '
              'Figur $figure',
        );
      }
    });
  });

  group('ganze Grad als Totzone', () {
    test('Bruchteile runden auf den nächsten Grad', () {
      expect(yaw(10.4, 0), -10);
      expect(yaw(10.6, 0), -11);
    });

    test('ein halbes Grad Zittern ändert nichts', () {
      expect(yaw(45.2, 0), yaw(45.4, 0));
    });

    test('der Bereich ist (−180, 180], 180 und −180 sind eins', () {
      expect(yaw(180, 0), 180);
      expect(yaw(179.6, 0), 180);
      expect(yaw(180.4, 0), 180);
      expect(yaw(181, 0), 179);
      expect(yaw(359, 0), 1);
    });
  });

  test('nicht endliche Eingaben drehen nicht, statt zu werfen', () {
    // `round` wirft bei NaN; im Bildaufbau wäre das ein roter Bildschirm.
    expect(yaw(double.nan, 0), 0);
    expect(yaw(double.infinity, 0), 0);
    expect(yaw(90, double.nan), -90);
  });
}
