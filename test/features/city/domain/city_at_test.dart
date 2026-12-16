import 'package:fact_app/features/city/domain/city_at.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Regel `detectCity` (`screen-map.jsx:356-373`) mit mehreren Städten.
void main() {
  City city(String slug, double? latitude, double? longitude) => City(
    id: CityId('id-$slug'),
    slug: slug,
    name: slug,
    center: latitude == null || longitude == null
        ? null
        : CityPoint(latitude: latitude, longitude: longitude),
  );

  final City muenchen = city('muenchen', 48.1351, 11.5820);
  final City rom = city('rom', 41.8960, 12.4822);
  final City salzburg = city('salzburg', 47.8095, 13.0550);
  final List<City> cities = <City>[rom, muenchen, salzburg];

  test('jede Stadt wird an ihrem Ort gefunden', () {
    expect(
      cityAt(const CityPoint(latitude: 48.14, longitude: 11.57), cities),
      muenchen,
    );
    expect(
      cityAt(const CityPoint(latitude: 41.90, longitude: 12.49), cities),
      rom,
    );
  });

  test('zwischen zwei Städten in Reichweite gewinnt die nähere', () {
    // Beide Mittelpunkte liegen rund 22 km auseinander, der Punkt liegt
    // näher am zweiten. Die Reihenfolge der Liste darf nichts entscheiden.
    final City west = city('west', 48.0, 11.0);
    final City ost = city('ost', 48.0, 11.3);
    const CityPoint naeherOst = CityPoint(latitude: 48, longitude: 11.2);

    expect(cityAt(naeherOst, <City>[west, ost]), ost);
    expect(cityAt(naeherOst, <City>[ost, west]), ost);
  });

  test('30 km sind die Grenze, auf der einen Seite drin, sonst draußen', () {
    // Ein Breitengrad ist bei R = 6.371.000 m genau 111.194,93 m. 0,2697°
    // sind 29.989 m, 0,2699° sind 30.012 m.
    final City ort = city('ort', 48, 11);
    expect(
      cityAt(const CityPoint(latitude: 48.2697, longitude: 11), <City>[ort]),
      ort,
    );
    expect(
      cityAt(const CityPoint(latitude: 48.2699, longitude: 11), <City>[ort]),
      isNull,
    );
  });

  test('weit draußen ist man in keiner Stadt, auch nicht in der nächsten', () {
    expect(
      cityAt(const CityPoint(latitude: 64.1466, longitude: -21.9426), cities),
      isNull,
    );
  });

  test('ohne Städte gibt es keine Stadt', () {
    expect(
      cityAt(const CityPoint(latitude: 48.1351, longitude: 11.582), <City>[]),
      isNull,
    );
  });

  test('eine Stadt ohne Mittelpunkt wird übergangen und verdeckt keine', () {
    final City ohneMitte = city('ohne', null, null);
    const CityPoint punkt = CityPoint(latitude: 48.14, longitude: 11.57);

    expect(cityAt(punkt, <City>[ohneMitte]), isNull);
    expect(cityAt(punkt, <City>[ohneMitte, muenchen]), muenchen);
  });

  test('bei gleichem Abstand gilt die erste der Liste', () {
    final City a = city('a', 48, 11);
    final City b = city('b', 48, 11);
    const CityPoint punkt = CityPoint(latitude: 48, longitude: 11);

    expect(cityAt(punkt, <City>[a, b]), a);
    expect(cityAt(punkt, <City>[b, a]), b);
  });
}
