/// Wie die Karte ausgerichtet ist, solange sie dem Nutzer folgt (P26c).
///
/// `orient` in `screen-map.jsx:2116`, gespeichert unter `fact_map_orient`
/// (`storage.jsx:242-243`). Ohne Eintrag gilt [north], seit `cd5b640`.
enum MapOrientation {
  /// Norden oben, die Karte dreht nicht mit.
  north('north'),

  /// Die Karte dreht mit der Blickrichtung des Geräts.
  heading('heading');

  const MapOrientation(this.storageValue);

  /// Der Wert im Speicher, derselbe wie in der PWA.
  final String storageValue;

  /// Die jeweils andere Ausrichtung, für den Kompass-Knopf.
  MapOrientation get toggled =>
      this == north ? MapOrientation.heading : MapOrientation.north;

  /// Liest einen gespeicherten Wert; alles Unbekannte wird [north].
  static MapOrientation fromStorage(String? value) =>
      value == heading.storageValue ? heading : north;
}

/// Hält die gewählte Ausrichtung je Gerät.
abstract interface class MapOrientationStore {
  /// Die gespeicherte Ausrichtung, ohne Eintrag [MapOrientation.north].
  MapOrientation read();

  /// Speichert [orientation].
  Future<void> write(MapOrientation orientation);
}

/// Für Tests und als Standard, solange nichts gespeichert wird.
final class InMemoryMapOrientationStore implements MapOrientationStore {
  /// Erzeugt einen Speicher mit [initial].
  InMemoryMapOrientationStore([this._value = MapOrientation.north]);

  MapOrientation _value;

  @override
  MapOrientation read() => _value;

  @override
  Future<void> write(MapOrientation orientation) async => _value = orientation;
}
