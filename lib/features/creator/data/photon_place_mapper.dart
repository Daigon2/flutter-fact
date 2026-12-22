/// Macht aus einer Antwort von Photon Vorschläge (P107).
///
/// Format: GeoJSON mit den Feldern aus
/// https://github.com/komoot/photon/blob/master/docs/api-v1.md. Gelesen und an
/// echten Antworten geprüft am 22.12.2026
/// (`test/features/creator/data/photon_samples/`).
library;

import 'package:fact_app/features/creator/domain/place_search.dart';

/// Mehr Vorschläge überblickt niemand.
const int photonMaxPlaces = 6;

/// Die Vorschläge aus [body] zur Suche nach [typed].
///
/// Einzelne unlesbare Treffer fallen weg. Ist [body] keine Trefferliste, wirft
/// die Funktion [FormatException], ohne Inhalt in der Meldung.
List<FoundPlace> photonPlacesOf(Object? body, {required String typed}) {
  final Object? features = body is Map<String, Object?>
      ? body['features']
      : null;
  if (features is! List<Object?>) {
    throw const FormatException('Keine Trefferliste');
  }
  final List<_Hit> hits = <_Hit>[
    for (final Object? feature in features) ?_Hit.of(feature),
  ];
  final bool sameCountry =
      hits.map((_Hit hit) => hit['countrycode']).toSet().length < 2;
  final Set<(String, String)> seen = <(String, String)>{};
  final List<FoundPlace> places = <FoundPlace>[];
  for (final _Hit hit in hits) {
    final FoundPlace? place = hit.toPlace(typed, sameCountry: sameCountry);
    // Dasselbe Kloster steht als Gebäude, als Fußweg und als Grundstück in den
    // Daten. Wer zwei gleiche Zeilen sieht, kann nicht wählen.
    if (place != null && seen.add((place.name, place.detail))) {
      places.add(place);
    }
    if (places.length == photonMaxPlaces) {
      break;
    }
  }
  return places;
}

final class _Hit {
  const _Hit(this._properties, this._latitude, this._longitude);

  static _Hit? of(Object? feature) {
    if (feature is! Map<String, Object?>) {
      return null;
    }
    final Object? properties = feature['properties'];
    final Object? geometry = feature['geometry'];
    final Object? point = geometry is Map<String, Object?>
        ? geometry['coordinates']
        : null;
    if (properties is! Map<String, Object?> || point is! List<Object?>) {
      return null;
    }
    // GeoJSON: erst die Länge, dann die Breite.
    if (point case [
      final num longitude,
      final num latitude,
      ...,
    ] when latitude.abs() <= 90 && longitude.abs() <= 180) {
      return _Hit(properties, latitude.toDouble(), longitude.toDouble());
    }
    return null;
  }

  final Map<String, Object?> _properties;
  final double _latitude;
  final double _longitude;

  String? operator [](String key) {
    final Object? value = _properties[key];
    if (value is! String) {
      return null;
    }
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }

  FoundPlaceKind get _kind => switch (this['type']) {
    'street' => FoundPlaceKind.street,
    'locality' || 'district' => FoundPlaceKind.district,
    'city' => FoundPlaceKind.city,
    'county' || 'state' || 'country' => FoundPlaceKind.region,
    _ => FoundPlaceKind.spot,
  };

  FoundPlace? toPlace(String typed, {required bool sameCountry}) {
    final String? street = this['street'];
    final String? number = this['housenumber'];
    final String? address = street == null
        ? null
        : number == null
        ? street
        : '$street $number';
    final String? own = this['name'];
    final String? name = own == null || _asksForAddress(typed, own)
        ? address ?? own
        : own;
    if (name == null) {
      return null;
    }
    final String? town = this['city'] ?? this['district'];
    final String? postcode = this['postcode'];
    final List<String?> parts = switch (_kind) {
      FoundPlaceKind.spot || FoundPlaceKind.street => <String?>[
        // „Kloster Andechs, Kloster Andechs“ sagt nichts.
        if (street != name) address,
        if (town != null) postcode == null ? town : '$postcode $town',
        if (town == null) this['county'] ?? this['state'],
        if (!sameCountry) this['country'],
      ],
      // Dörfer gleichen Namens unterscheidet der Landkreis.
      _ => <String?>[
        this['city'],
        this['county'] ?? this['state'],
        this['country'],
      ],
    };
    final Set<String> detail = <String>{
      for (final String? part in parts)
        if (part != null && part != name) part,
    };
    return FoundPlace(
      name: name,
      detail: detail.join(', '),
      kind: _kind,
      latitude: _latitude,
      longitude: _longitude,
    );
  }

  /// Ob [typed] nach der Hausnummer fragt und nicht nach dem, was dort
  /// eingetragen ist: zu „Marienplatz 1 München“ liefert Photon Café, Kiosk und
  /// Juwelier derselben Adresse, und gemeint ist das Haus.
  bool _asksForAddress(String typed, String own) {
    final String? street = this['street'];
    final String? number = this['housenumber'];
    if (street == null || number == null) {
      return false;
    }
    final Set<String> words = _words(typed);
    return words.contains(number.toLowerCase()) &&
        _words(street).any(words.contains) &&
        !_words(own).difference(_words(street)).any(words.contains);
  }

  static Set<String> _words(String text) => text
      .toLowerCase()
      .split(RegExp(r'[\s,;]+'))
      .where((String word) => word.isNotEmpty)
      .toSet();
}

/// [typed] ohne die Hausnummer, wenn [places] die getippte Straße nicht
/// enthält; sonst `null`.
///
/// Fehlt eine Hausnummer in den Daten, füllt Photon mit derselben Nummer in
/// anderen Straßen auf: zu „Sendlinger Straße 9“ kam am 22.12.2026 die
/// Wackersberger Straße 9, ohne die Nummer dagegen sofort die richtige Straße.
/// Von dort ist der Ballon mit einem Tipp am Haus.
String? photonWithoutNumber(String typed, List<FoundPlace> places) {
  final TypedAddress? address = TypedAddress.of(typed);
  return address == null || places.any(address.isOnStreet)
      ? null
      : address.withoutNumber;
}
