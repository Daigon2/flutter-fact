/// Wie die Stelle unter der Nadel heißt, gelesen aus der Karte selbst (P107).
///
/// Die Kacheln, die ohnehin geladen sind, tragen Straßen- und Ortsnamen. So
/// erfährt niemand, wohin jemand seine Nadel setzt: es gibt keine Anfrage dafür.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_position.dart';

/// Etwas mit Namen auf der Karte.
final class MapNamedFeature {
  /// Erzeugt es.
  const MapNamedFeature({
    required this.name,
    required this.kind,
    required this.lines,
  });

  /// Der Name in der Sprache der Karte.
  final String name;

  /// Was es ist.
  final MapSpotNameKind kind;

  /// Der Verlauf. Ein Ort ist eine Linie aus einem Punkt.
  final List<List<MapPosition>> lines;
}

/// Wonach eine Stelle benannt ist.
enum MapSpotNameKind {
  /// Nach der Straße, an der sie liegt.
  street,

  /// Nach dem Ort oder Stadtteil.
  place,
}

/// Der Name einer Stelle.
typedef MapSpotName = ({String name, MapSpotNameKind kind});

/// Weiter weg liegt eine Stelle nicht mehr „an“ einer Straße.
const double mapSpotStreetReach = 60;

/// Weiter weg ist der nächste Ort keine Auskunft mehr. Die Grenze fängt auch
/// die alten Kacheln ab: gleich nach einem Sprung liefert die Karte noch die
/// Gegend davor, gemessen am Emulator 34 km daneben.
const double mapSpotPlaceReach = 2000;

/// Die nächste Straße zu [at], sonst der nächste Ort, sonst `null`.
MapSpotName? nearestSpotName(
  Iterable<MapNamedFeature> features,
  MapPosition at,
) {
  MapSpotName? street;
  MapSpotName? place;
  double streetDistance = mapSpotStreetReach;
  double placeDistance = mapSpotPlaceReach;
  for (final MapNamedFeature feature in features) {
    final double distance = _distance(feature.lines, at);
    switch (feature.kind) {
      case MapSpotNameKind.street when distance <= streetDistance:
        streetDistance = distance;
        street = (name: feature.name, kind: feature.kind);
      case MapSpotNameKind.place when distance <= placeDistance:
        placeDistance = distance;
        place = (name: feature.name, kind: feature.kind);
      case MapSpotNameKind.street || MapSpotNameKind.place:
        break;
    }
  }
  return street ?? place;
}

double _distance(List<List<MapPosition>> lines, MapPosition at) {
  double best = double.infinity;
  for (final List<MapPosition> line in lines) {
    for (int i = 0; i < line.length; i++) {
      final MapPosition to = line[i + 1 < line.length ? i + 1 : i];
      best = math.min(best, _toSegment(at, line[i], to));
    }
  }
  return best;
}

/// Eben gerechnet. Auf zwei Kilometer ist die Erde flach genug.
double _toSegment(MapPosition at, MapPosition from, MapPosition to) {
  const double perDegree = MapPosition.earthRadiusInMeters * math.pi / 180;
  final double shrink = math.cos(at.latitude * math.pi / 180);
  double x(MapPosition p) => (p.longitude - at.longitude) * perDegree * shrink;
  double y(MapPosition p) => (p.latitude - at.latitude) * perDegree;
  final double dx = x(to) - x(from);
  final double dy = y(to) - y(from);
  final double squared = dx * dx + dy * dy;
  final double along = squared == 0
      ? 0
      : (-(x(from) * dx + y(from) * dy) / squared).clamp(0, 1).toDouble();
  final double nearX = x(from) + along * dx;
  final double nearY = y(from) + along * dy;
  return math.sqrt(nearX * nearX + nearY * nearY);
}
