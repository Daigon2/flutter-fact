/// Wie jemand seinen Startpunkt gewählt hat.
enum TourStartKind {
  /// Der eigene Standort.
  own('own'),

  /// Ein bekannter Startpunkt aus der mitgelieferten Liste.
  spot('spot'),

  /// Ein Treffer der Suche. Der Suchtext wird nie gespeichert.
  search('search'),

  /// Ein Tipp auf die Karte.
  mapPoint('map');

  const TourStartKind(this.code);

  /// So steht die Art im Gerätespeicher. Umbenennen heißt neue Version.
  final String code;

  /// Die Art zu [code], sonst `null`.
  static TourStartKind? fromCode(Object? code) =>
      values.where((TourStartKind kind) => kind.code == code).firstOrNull;
}

/// Wo ein Rundweg beginnt und endet.
final class TourStart {
  /// Erzeugt einen Startpunkt. Was aus dem Speicher kommt, geht durch
  /// [tryFromPayload].
  const TourStart({
    required this.latitude,
    required this.longitude,
    required this.kind,
    this.spotId,
  });

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  /// Wie er gewählt wurde.
  final TourStartKind kind;

  /// Die Kennung des bekannten Orts, nur bei [TourStartKind.spot].
  final String? spotId;

  /// Liest einen gespeicherten Startpunkt, `null` bei jeder kaputten Form.
  static TourStart? tryFromPayload(Object? payload) {
    if (payload is! Map<Object?, Object?>) {
      return null;
    }
    final Object? latitude = payload['lat'];
    final Object? longitude = payload['lng'];
    final TourStartKind? kind = TourStartKind.fromCode(payload['kind']);
    final Object? spotId = payload['spot'];
    if (latitude is! num ||
        longitude is! num ||
        kind == null ||
        spotId is! String? ||
        // `NaN` fällt hier mit durch: jeder Vergleich damit ist falsch.
        !(latitude.abs() <= 90) ||
        !(longitude.abs() <= 180)) {
      return null;
    }
    return TourStart(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      kind: kind,
      spotId: spotId,
    );
  }

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'lat': latitude,
    'lng': longitude,
    'kind': kind.code,
    'spot': spotId,
  };

  @override
  bool operator ==(Object other) =>
      other is TourStart &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.kind == kind &&
      other.spotId == spotId;

  @override
  int get hashCode => Object.hash(latitude, longitude, kind, spotId);

  /// Ohne Koordinaten, `docs/engineering/security.md` §6.
  @override
  String toString() => 'TourStart(${kind.code})';
}
