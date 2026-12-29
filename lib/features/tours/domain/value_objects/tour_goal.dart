/// Wo eine fertige Tour endet. Ein Ort der Redaktion, nie der eigene.
final class TourGoal {
  /// Erzeugt das Ziel. Was aus dem Speicher kommt, geht durch
  /// [tryFromPayload].
  const TourGoal({
    required this.latitude,
    required this.longitude,
    required this.name,
  });

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  /// Wie der Ort heißt. Ortsnamen sind in beiden Sprachen gleich.
  final String name;

  /// Liest ein gespeichertes Ziel, `null` bei jeder kaputten Form.
  static TourGoal? tryFromPayload(Object? payload) {
    if (payload is! Map<Object?, Object?>) {
      return null;
    }
    final Object? latitude = payload['lat'];
    final Object? longitude = payload['lng'];
    final Object? name = payload['name'];
    if (latitude is! num ||
        longitude is! num ||
        name is! String ||
        !(latitude.abs() <= 90) ||
        !(longitude.abs() <= 180)) {
      return null;
    }
    return TourGoal(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      name: name,
    );
  }

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'lat': latitude,
    'lng': longitude,
    'name': name,
  };

  @override
  bool operator ==(Object other) =>
      other is TourGoal &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.name == name;

  @override
  int get hashCode => Object.hash(latitude, longitude, name);

  /// Ohne Koordinaten, `docs/engineering/security.md` §6.
  @override
  String toString() => 'TourGoal';
}
