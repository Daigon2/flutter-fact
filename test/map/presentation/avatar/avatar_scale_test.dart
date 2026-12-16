import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/map/presentation/avatar/avatar_scale.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Zoomkurve der Figur, `screen-map.jsx:751-766`, P30.
///
/// Die Zahlen sind ausgeschrieben und von Hand nachgerechnet, nicht aus den
/// Konstanten der Produktion abgeleitet: ein Test, der die Formel
/// nachbaut, wäre grün, wenn beide denselben Fehler machen.
void main() {
  group('avatarScaleAtZoom', () {
    test('beim Heimatzoom ist sie 0,75 groß', () {
      expect(avatarScaleAtZoom(17.4), 0.75);
    });

    test('eine Stufe näher wächst sie um 1,3 und nicht aufs Doppelte', () {
      // 0,75 · 1,3 = 0,975.
      expect(avatarScaleAtZoom(18.4), 0.975);
    });

    test('eine Stufe weiter weg schrumpft sie um 1,3', () {
      // 0,75 / 1,3 = 0,5769…, auf drei Stellen 0,577.
      expect(avatarScaleAtZoom(16.4), 0.577);
    });

    test('Zwischenwerte folgen der Potenz, gerundet auf drei Stellen', () {
      // 0,75 · 1,3^0,6 = 0,8779… und 0,75 · 1,3^1,6 = 1,1412…
      expect(avatarScaleAtZoom(18), 0.878);
      expect(avatarScaleAtZoom(19), 1.141);
    });

    test('weit draußen bleibt sie bei 0,55 stehen', () {
      // Die Grenze liegt bei 17,4 + ln(0,55/0,75)/ln(1,3) ≈ 16,22.
      expect(avatarScaleAtZoom(16.2), 0.55);
      expect(avatarScaleAtZoom(13), 0.55);
      expect(avatarScaleAtZoom(3), 0.55);
      expect(avatarScaleAtZoom(16.3), greaterThan(0.55));
    });

    test('ganz nah bleibt sie bei 1,55 stehen', () {
      // Die Grenze liegt bei 17,4 + ln(1,55/0,75)/ln(1,3) ≈ 20,17.
      expect(avatarScaleAtZoom(20.2), 1.55);
      expect(avatarScaleAtZoom(22), 1.55);
      expect(avatarScaleAtZoom(20.1), lessThan(1.55));
    });

    test('sie wächst mit dem Zoom und nie dagegen', () {
      double previous = 0;
      for (double zoom = 10; zoom <= 22; zoom += 0.1) {
        final double scale = avatarScaleAtZoom(zoom);
        expect(scale, greaterThanOrEqualTo(previous), reason: 'Zoom $zoom');
        previous = scale;
      }
    });

    test('ein Zoom ohne Wert ergibt die Grundgröße und kein NaN', () {
      // `Transform.scale` mit NaN zeichnet nichts, die Figur wäre weg.
      expect(avatarScaleAtZoom(double.nan), 0.75);
      expect(avatarScaleAtZoom(double.infinity), 0.75);
    });
  });

  test('der Heimatzoom ist derselbe wie der der Kamera', () {
    // Zwei Konstanten, weil Regel 18 `map/` nicht in `discovery/` sehen
    // lässt. Ohne diesen Test liefe die Figur beim Start mit falscher Größe,
    // sobald jemand den Heimatzoom der Kamera ändert.
    expect(avatarHomeZoom, mapHomeZoom);
  });
}
