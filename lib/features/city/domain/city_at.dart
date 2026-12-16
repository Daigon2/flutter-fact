import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';

/// Bis zu dieser Entfernung vom Mittelpunkt ist man „in“ einer Stadt,
/// `MAP_CITY_MAX_M` (`screen-map.jsx:369`).
const double cityRadiusInMeters = 30000;

/// Die Stadt am [point]: die nächste aus [cities], höchstens
/// [cityRadiusInMeters] entfernt, sonst `null`.
///
/// `detectCity` der Quelle (`screen-map.jsx:356-373`). Städte ohne Mittelpunkt
/// werden übergangen. Bei gleichem Abstand gilt die erste der Liste, wie dort.
City? cityAt(CityPoint point, Iterable<City> cities) {
  City? nearest;
  double nearestDistance = double.infinity;
  for (final City city in cities) {
    final CityPoint? center = city.center;
    if (center == null) {
      continue;
    }
    final double distance = point.distanceInMetersTo(center);
    if (distance < nearestDistance) {
      nearest = city;
      nearestDistance = distance;
    }
  }
  return nearestDistance <= cityRadiusInMeters ? nearest : null;
}
