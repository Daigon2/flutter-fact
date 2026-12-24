/// Der Ort einer eigenen Geschichte (P99).
///
/// Die Karte beginnt am eigenen Standort, wählen kann man jeden Ort der Welt
/// (Janek, 22.12.2026). Der Server prüft beim Einreichen keine Anwesenheit; er
/// nimmt Breite und Länge, wie sie kommen.
final class StoryPlace {
  /// Erzeugt den Ort.
  const StoryPlace({
    required this.latitude,
    required this.longitude,
    this.name,
  });

  /// Der Ort unter der Nadel, wie die Karte ihn liefert.
  ///
  /// Auf sechs Nachkommastellen gerundet, das sind gut zehn Zentimeter. Wer die
  /// Karte über die Datumsgrenze schiebt, bekommt von manchen Karten Längen
  /// jenseits von 180 Grad; die gibt es auf dem Server nicht.
  factory StoryPlace.picked({
    required double latitude,
    required double longitude,
    String? name,
  }) => StoryPlace(
    name: name,
    latitude: _sixDigits(latitude),
    longitude: _sixDigits((longitude + 180) % 360 - 180),
  );

  /// Breite in Grad.
  final double latitude;

  /// Länge in Grad.
  final double longitude;

  /// Wie die Stelle für den Schreibenden heißt: der Suchtreffer oder die Straße
  /// auf der Karte (P107). Seit P121 geht er als Hinweis für die Redaktion mit.
  final String? name;

  /// Aus dem Gerätespeicher, `null` bei unlesbarem Inhalt.
  static StoryPlace? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? latitude = raw['latitude'];
    final Object? longitude = raw['longitude'];
    if (latitude is! num || longitude is! num) {
      return null;
    }
    final Object? name = raw['name'];
    // Als „liegt drin“ gefragt: mit `NaN` ist jeder Vergleich falsch.
    final bool isValid = latitude.abs() <= 90 && longitude.abs() <= 180;
    return isValid
        ? StoryPlace(
            latitude: latitude.toDouble(),
            longitude: longitude.toDouble(),
            name: name is String ? name : null,
          )
        : null;
  }

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'latitude': latitude,
    'longitude': longitude,
    'name': ?name,
  };

  static double _sixDigits(double degrees) =>
      (degrees * 1000000).roundToDouble() / 1000000;

  @override
  bool operator ==(Object other) =>
      other is StoryPlace &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.name == name;

  /// Ob es dieselbe Stelle ist, egal wie sie heißt.
  bool isSameSpot(StoryPlace other) =>
      other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude, name);

  /// Ohne Koordinaten, damit keine in ein Protokoll gerät (`security.md` §6).
  @override
  String toString() => 'StoryPlace(gesetzt)';
}
