import 'dart:math' as math;

/// Ein Punkt in Dezimalgrad, für die Frage „in welcher Stadt liegt das?“.
///
/// Ein eigener Typ wie `FactCoordinates` und `MapPosition`: D-9 hat gemessen,
/// dass die Koordinatentypen je nach Rolle anderes Verhalten tragen und
/// deshalb getrennt bleiben (ADR-008).
final class CityPoint {
  /// Erzeugt einen Punkt ohne Prüfung.
  const CityPoint({required this.latitude, required this.longitude});

  /// Ein Punkt aus Rohwerten, `null`, wenn einer fehlt oder außerhalb liegt.
  static CityPoint? tryFrom({
    required double? latitude,
    required double? longitude,
  }) {
    if (latitude == null || longitude == null) {
      return null;
    }
    // Als „liegt drin“ gefragt und nicht als „liegt draußen“: mit `NaN` ist
    // jeder Vergleich falsch, und so fällt er heraus statt hinein.
    final bool isValid = latitude.abs() <= 90 && longitude.abs() <= 180;
    return isValid ? CityPoint(latitude: latitude, longitude: longitude) : null;
  }

  /// Erdradius der Quelle (`haversine`, `screen-map.jsx`), wie in
  /// `MapPosition.earthRadiusInMeters`.
  static const double _earthRadiusInMeters = 6371000;

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  /// Luftlinie zu [other] in Metern, Haversine-Formel wie in der Quelle.
  double distanceInMetersTo(CityPoint other) {
    double radians(double degrees) => degrees * math.pi / 180;
    final double sinLat = math.sin(radians(other.latitude - latitude) / 2);
    final double sinLng = math.sin(radians(other.longitude - longitude) / 2);
    final double a =
        sinLat * sinLat +
        math.cos(radians(latitude)) *
            math.cos(radians(other.latitude)) *
            sinLng *
            sinLng;
    return 2 * _earthRadiusInMeters * math.asin(math.sqrt(a));
  }

  @override
  bool operator ==(Object other) =>
      other is CityPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  /// Ohne Koordinaten: der Punkt kann der Standort des Nutzers sein, und der
  /// gehört nach `security.md` §6 in kein Log.
  @override
  String toString() => 'CityPoint';
}
