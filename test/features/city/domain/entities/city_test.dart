import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  City muenchen({
    String id = 'm',
    String slug = 'muenchen',
    String name = 'München',
    String? english = 'Munich',
    String? countryCode = 'DE',
    CityPoint? center = const CityPoint(latitude: 48.1351, longitude: 11.582),
  }) => City(
    id: CityId(id),
    slug: slug,
    name: name,
    names: <String, String>{'de': name, 'en': ?english},
    countryCode: countryCode,
    center: center,
  );

  test('der Name kommt in der gefragten Sprache', () {
    expect(muenchen().nameIn('de'), 'München');
    expect(muenchen().nameIn('en'), 'Munich');
  });

  test('fehlt die Sprache, gilt der Grundname', () {
    expect(muenchen(english: null).nameIn('en'), 'München');
    expect(muenchen().nameIn('it'), 'München');
  });

  test('gleich ist eine Stadt nur, wenn alles gleich ist', () {
    // Der Vergleich trägt `currentCityProvider`: nur ein echter Wechsel baut
    // neu, und ein nachgereichter Name muss ankommen.
    expect(muenchen(), muenchen());
    expect(muenchen().hashCode, muenchen().hashCode);
    for (final City andere in <City>[
      muenchen(id: 'x'),
      muenchen(slug: 'x'),
      muenchen(name: 'Minga'),
      muenchen(english: null),
      muenchen(english: 'München'),
      muenchen(countryCode: null),
      muenchen(center: null),
    ]) {
      expect(andere, isNot(muenchen()), reason: '$andere');
    }
  });

  test('CityPoint nimmt nur gültige Koordinaten aus Rohwerten', () {
    expect(
      CityPoint.tryFrom(latitude: 48.1, longitude: 11.5),
      const CityPoint(latitude: 48.1, longitude: 11.5),
    );
    expect(CityPoint.tryFrom(latitude: null, longitude: 11.5), isNull);
    expect(CityPoint.tryFrom(latitude: 48.1, longitude: null), isNull);
    expect(CityPoint.tryFrom(latitude: 90.1, longitude: 0), isNull);
    expect(CityPoint.tryFrom(latitude: -90.1, longitude: 0), isNull);
    expect(CityPoint.tryFrom(latitude: 0, longitude: 180.1), isNull);
    expect(CityPoint.tryFrom(latitude: 0, longitude: -180.1), isNull);
    expect(CityPoint.tryFrom(latitude: double.nan, longitude: 0), isNull);
  });
}
