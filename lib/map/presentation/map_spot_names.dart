/// Liest den Namen einer Stelle aus den geladenen Kacheln (P107).
///
/// Gemessen am Emulator (`docs/rebuild/p107-ort-suche.md`): ab Zoom 15 stehen
/// dort alle Straßen, gleich nach einem Sprung aber noch die Gegend davor.
/// Darum fragt [MapSpotNames.nameAt] mehrmals, bis eine Straße gefunden ist.
library;

import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Ab hier stehen alle Straßen in den Kacheln. Weiter weg fehlt die nächste oft,
/// und es käme die übernächste heraus.
const double mapSpotNameMinZoom = 15;

/// Pausen vor jedem Versuch. Am Emulator war nach der zweiten alles da.
const List<Duration> mapSpotNamePauses = <Duration>[
  Duration.zero,
  Duration(milliseconds: 400),
  Duration(milliseconds: 1200),
];

const List<(MapSpotNameKind, String)> _layers = <(MapSpotNameKind, String)>[
  (MapSpotNameKind.street, 'transportation_name'),
  (MapSpotNameKind.place, 'place'),
];

/// Fragt eine Ebene der Kacheln ab, `querySourceFeatures` von MapLibre.
typedef MapTileQuery = Future<List<Object?>> Function(String sourceLayer);

/// Der Name einer Stelle aus der Karte.
class MapSpotNames {
  /// Liest über [query].
  const MapSpotNames(this._query);

  /// Liest aus der Karte von [controller].
  MapSpotNames.of(MapLibreMapController controller)
    // Ohne Filter: `NSPredicate(mglJSONObject:)` beendet auf dem iPhone die
    // App, wenn es einen Ausdruck nicht kennt.
    : this(
        (String layer) =>
            controller.querySourceFeatures('openmaptiles', layer, null),
      );

  final MapTileQuery _query;

  /// Wie [at] heißt, `null` ohne Auskunft oder sobald [isCurrent] verneint:
  /// dann hat jemand die Karte weiterbewegt.
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  }) async {
    MapSpotName? place;
    for (final Duration pause in mapSpotNamePauses) {
      await Future<void>.delayed(pause);
      if (!isCurrent()) {
        return null;
      }
      // Orte nur, wenn keine Straße nah genug ist: jede Abfrage kostet Zeit.
      for (final (MapSpotNameKind kind, String layer) in _layers) {
        final List<Object?> found = await _query(layer);
        if (!isCurrent()) {
          return null;
        }
        final MapSpotName? name = nearestSpotName(<MapNamedFeature>[
          for (final Object? raw in found)
            ?mapNamedFeatureOf(raw, kind, languageCode),
        ], at);
        if (name?.kind == MapSpotNameKind.street) {
          return name;
        }
        place = name ?? place;
      }
    }
    return place;
  }
}

/// Ohne Fähren, Bahnen und Seilbahnen: „an der Fähre Herrsching - Dießen“ ist
/// kein Ort.
const Set<String> _streets = <String>{
  'motorway',
  'trunk',
  'primary',
  'secondary',
  'tertiary',
  'minor',
  'service',
  'track',
  'path',
};

/// Ohne Länder und Bundesländer.
const Set<String> _places = <String>{
  'city',
  'town',
  'village',
  'hamlet',
  'suburb',
  'quarter',
  'neighbourhood',
  'isolated_dwelling',
};

/// [raw], ein GeoJSON-Objekt aus den Kacheln, als [MapNamedFeature]; `null`,
/// wenn es keinen Namen hat oder nichts ist, wonach man eine Stelle benennt.
MapNamedFeature? mapNamedFeatureOf(
  Object? raw,
  MapSpotNameKind kind,
  String languageCode,
) {
  if (raw is! Map<String, Object?>) {
    return null;
  }
  final Object? properties = raw['properties'];
  final Object? geometry = raw['geometry'];
  if (properties is! Map<String, Object?> ||
      geometry is! Map<String, Object?>) {
    return null;
  }
  final Set<String> wanted = kind == MapSpotNameKind.street
      ? _streets
      : _places;
  if (!wanted.contains(properties['class'])) {
    return null;
  }
  // Dieselbe Reihenfolge wie die Schrift auf der Karte (`mapStyleWithNames`):
  // Karte und Text darunter sollen dasselbe sagen.
  final Object? name =
      properties['name:$languageCode'] ??
      properties['name:latin'] ??
      properties['name'];
  final Object? points = geometry['coordinates'];
  final List<List<MapPosition>> lines = switch (geometry['type']) {
    'Point' => <List<MapPosition>>[
      <MapPosition>[?_position(points)],
    ],
    'LineString' || 'MultiPoint' => <List<MapPosition>>[_line(points)],
    'MultiLineString' when points is List<Object?> => <List<MapPosition>>[
      for (final Object? line in points) _line(line),
    ],
    _ => const <List<MapPosition>>[],
  };
  return name is! String ||
          name.trim().isEmpty ||
          lines.every((List<MapPosition> line) => line.isEmpty)
      ? null
      : MapNamedFeature(name: name.trim(), kind: kind, lines: lines);
}

List<MapPosition> _line(Object? points) => <MapPosition>[
  if (points is List<Object?>)
    for (final Object? point in points) ?_position(point),
];

/// GeoJSON: erst die Länge, dann die Breite.
MapPosition? _position(Object? point) => switch (point) {
  [final num longitude, final num latitude, ...] => MapPosition(
    latitude: latitude.toDouble(),
    longitude: longitude.toDouble(),
  ),
  _ => null,
};
