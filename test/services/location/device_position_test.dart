import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Wertobjekt des Ortungsdienstes.
///
/// Klein, und trotzdem geprüft: zwei Typen mit gleichem Muster, von denen
/// nur einer geprüft ist, sind in diesem Repository die Stelle, an der man
/// suchen muss. `MapCameraChange` hat so zwei seiner vier Felder aus der
/// Gleichheit verloren, ohne dass ein Test anschlug.
void main() {
  /// **Zur Laufzeit erzeugt und nicht `const`.** Dart kanonisiert konstante
  /// Ausdrücke: zwei gleich geschriebene `const DevicePosition(...)` sind
  /// dasselbe Objekt, und ein Gleichheitstest darauf prüft nichts. Genau diese
  /// Falle hat in Schritt 9 einen echten Fehler durchgelassen.
  DevicePosition position({
    double latitude = 48.1351,
    double longitude = 11.582,
    double accuracy = 8,
    DateTime? measuredAt,
  }) => DevicePosition(
    latitude: latitude,
    longitude: longitude,
    accuracyInMeters: accuracy,
    measuredAtUtc: measuredAt ?? DateTime.utc(2026, 12, 15, 18),
  );

  test('gleiche Werte sind gleich, ohne dasselbe Objekt zu sein', () {
    final a = position();
    final b = position();

    expect(
      identical(a, b),
      isFalse,
      reason: 'sonst prüft der Vergleich nichts',
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('der Messzeitpunkt trägt zur Gleichheit bei', () {
    // Sonst verwirft Riverpod eine neue Messung am selben Ort als „gleich",
    // der gespeicherte Zeitpunkt veraltet, und `collect_fact` lehnt nach 30 s
    // ab, obwohl der Nutzer seit einer Minute vor dem Fakt steht.
    expect(
      position(),
      isNot(position(measuredAt: DateTime.utc(2026, 12, 15, 18, 0, 1))),
    );
    expect(
      position().hashCode,
      isNot(
        position(measuredAt: DateTime.utc(2026, 12, 15, 18, 0, 1)).hashCode,
      ),
    );
  });

  test('eine lokale Uhrzeit wird abgelehnt', () {
    expect(
      () => DevicePosition(
        latitude: 0,
        longitude: 0,
        accuracyInMeters: 1,
        measuredAtUtc: DateTime(2026),
      ),
      throwsArgumentError,
    );
  });

  test('jedes der drei Felder trägt zur Gleichheit bei', () {
    final reference = position();

    expect(reference, isNot(position(latitude: 48.1352)));
    expect(reference, isNot(position(longitude: 11.5821)));
    expect(
      reference,
      isNot(position(accuracy: 9)),
      reason:
          'die Genauigkeit ist der einzige Grund, eine Ortung zu verwerfen; '
          'fiele sie aus der Gleichheit, wäre eine gute Ortung von einer '
          'schlechten an derselben Stelle nicht zu unterscheiden',
    );
  });

  test('die Geschwindigkeit ist optional und trägt zur Gleichheit bei', () {
    expect(position().speedInMetersPerSecond, isNull);
    final DevicePosition walking = DevicePosition(
      latitude: 48.1351,
      longitude: 11.582,
      accuracyInMeters: 8,
      measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
      speedInMetersPerSecond: 1.4,
    );
    expect(walking.speedInMetersPerSecond, 1.4);
    expect(walking, isNot(position()));
    expect(walking.hashCode, isNot(position().hashCode));
  });

  test('ungleiche Ortungen streuen ungleich', () {
    // **Der Vertrag „gleich streut gleich" allein lässt einen konstanten
    // `hashCode` durch**, und der ist formal richtig und praktisch wertlos:
    // jede `Map` und jedes `Set` mit Ortungen darin würde zur linearen Liste.
    // Gemessen: `Object.hash` durch eine feste Zahl zu ersetzen, überlebte
    // die ganze Suite, solange nur der gleiche Fall geprüft war. Drei
    // Felder, drei Vergleiche, wie oben bei der Gleichheit.
    final reference = position();

    expect(reference.hashCode, isNot(position(latitude: 48.1352).hashCode));
    expect(reference.hashCode, isNot(position(longitude: 11.5821).hashCode));
    expect(reference.hashCode, isNot(position(accuracy: 9).hashCode));
  });

  test('toString nennt keine Koordinaten', () {
    // `docs/engineering/security.md` §6 verbietet genaue Standortangaben im
    // Log, und dieser Typ ist immer der Aufenthaltsort des Nutzers.
    final text = position(latitude: 48.1351, longitude: 11.582).toString();

    expect(text, isNot(contains('48.1351')));
    expect(text, isNot(contains('11.582')));
    expect(
      text,
      contains('8'),
      reason: 'ohne die Genauigkeit wäre eine Diagnose des Filters wertlos',
    );
  });
}
