import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Größe der Kartenfläche, in Stilpixeln.
void main() {
  test('zwei gleiche Größen sind gleich, und zwar wertweise', () {
    // **Nicht mit `const` gebaut**, aus demselben Grund wie in
    // `map_screen_point_test.dart`: zwei gleich geschriebene `const`-Werte
    // sind in Dart dasselbe Objekt, und ein `expect` darauf prüfte nichts,
    // selbst wenn `==` auf `identical` reduziert wäre.
    final MapViewport a = MapViewport(
      widthInScreenPixels: 390.0 + 0.0,
      heightInScreenPixels: 844.0 + 0.0,
    );
    final MapViewport b = MapViewport(
      widthInScreenPixels: 390.0 + 0.0,
      heightInScreenPixels: 844.0 + 0.0,
    );

    expect(identical(a, b), isFalse, reason: 'wirklich zwei Objekte');
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('jedes Feld zählt für die Gleichheit', () {
    const MapViewport base = MapViewport(
      widthInScreenPixels: 390,
      heightInScreenPixels: 844,
    );

    expect(
      base,
      isNot(
        const MapViewport(widthInScreenPixels: 391, heightInScreenPixels: 844),
      ),
    );
    expect(
      base,
      isNot(
        const MapViewport(widthInScreenPixels: 390, heightInScreenPixels: 845),
      ),
    );
  });

  test('vertauschte Breite und Höhe sind eine andere Größe', () {
    // Die eine Verwechslung, die auf einer quadratischen Fläche unsichtbar
    // wäre.
    expect(
      const MapViewport(widthInScreenPixels: 390, heightInScreenPixels: 844),
      isNot(
        const MapViewport(widthInScreenPixels: 844, heightInScreenPixels: 390),
      ),
    );
  });

  test('ungleiche Größen streuen verschieden', () {
    // Dieselbe Lücke wie bei `MapPositionRect`: `int get hashCode => 0`
    // liefe durch jede Probe, die nicht zwei Streuwerte vergleicht.
    // Kollisionen sind nach dem Dart-Vertrag erlaubt, deshalb sichert diese
    // Probe nur zu, was für **diese** beiden Beispiele gelten muss.
    final MapViewport one = MapViewport(
      widthInScreenPixels: 411,
      heightInScreenPixels: 914,
    );
    final MapViewport other = MapViewport(
      widthInScreenPixels: 411,
      heightInScreenPixels: 915,
    );

    expect(one == other, isFalse);
    expect(one.hashCode, isNot(other.hashCode));
  });

  test('die Ausgabe nennt die Zahlen und die Einheit', () {
    // Anders als `MapPosition`: eine Flächengröße ist keine Standortangabe,
    // `security.md` §6 betrifft sie nicht, und ohne die Zahlen wäre die
    // Ausgabe für die Diagnose wertlos, um die es hier geht.
    const MapViewport viewport = MapViewport(
      widthInScreenPixels: 390,
      heightInScreenPixels: 844,
    );

    expect(viewport.toString(), contains('390'));
    expect(viewport.toString(), contains('844'));
    expect(viewport.toString(), contains('Stilpixel'));
  });

  group('wo der Punkt steht, auf den die Kamera schaut (P123)', () {
    test('bei 64 % der Höhe, wie im Prototyp gemessen', () {
      const MapViewport phone = MapViewport(
        widthInScreenPixels: 390,
        heightInScreenPixels: 844,
      );

      expect(mapFocusHeightShare, 0.64);
      expect(phone.focusYInScreenPixels, closeTo(0.64 * 844, 1e-9));
      // Der Rand schiebt die Mitte des Rests genau dorthin.
      expect(
        (phone.topInsetInScreenPixels + 844) / 2,
        closeTo(phone.focusYInScreenPixels, 1e-9),
      );
    });

    test('auf jedem Handy über der Karte unten', () {
      // Unten die Tab-Leiste mit 77, der Abstand der Karte zum Ballon und rund
      // 130 für sie selbst.
      for (final double height in <double>[640, 667, 740, 844, 932]) {
        final MapViewport phone = MapViewport(
          widthInScreenPixels: 360,
          heightInScreenPixels: height,
        );
        expect(
          phone.focusYInScreenPixels,
          lessThan(height - mapCardBottom(77) - 130),
          reason: '$height',
        );
      }
    });
  });
}
