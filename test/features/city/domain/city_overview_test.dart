import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  City city(String slug, {bool hasCenter = true}) => City(
    id: CityId(slug),
    slug: slug,
    name: slug,
    center: hasCenter ? const CityPoint(latitude: 48, longitude: 11) : null,
  );

  List<String> slugsOf(List<CityOverviewEntry> entries) =>
      entries.map((CityOverviewEntry e) => e.city.slug).toList();

  group('cityOverviewOf', () {
    test('sortiert nach Anzahl, die meisten zuerst', () {
      final List<CityOverviewEntry> entries = cityOverviewOf(
        <City>[city('bologna'), city('muenchen'), city('rom')],
        storyCounts: <String, int>{'bologna': 3, 'muenchen': 40, 'rom': 12},
      );

      expect(slugsOf(entries), <String>['muenchen', 'rom', 'bologna']);
      expect(entries.map((CityOverviewEntry e) => e.storyCount), <int>[
        40,
        12,
        3,
      ]);
    });

    test('bei gleicher Anzahl entscheidet der Slug, nicht die Eingabe', () {
      final Map<String, int> same = <String, int>{'rom': 5, 'bologna': 5};

      expect(
        slugsOf(
          cityOverviewOf(<City>[
            city('rom'),
            city('bologna'),
          ], storyCounts: same),
        ),
        <String>['bologna', 'rom'],
      );
      expect(
        slugsOf(
          cityOverviewOf(<City>[
            city('bologna'),
            city('rom'),
          ], storyCounts: same),
        ),
        <String>['bologna', 'rom'],
      );
    });

    test('eine Stadt ohne Geschichte steht nicht in der Liste', () {
      final List<CityOverviewEntry> entries = cityOverviewOf(
        <City>[city('rom'), city('wien'), city('passau')],
        storyCounts: <String, int>{'rom': 1, 'wien': 0},
      );

      expect(slugsOf(entries), <String>['rom']);
    });

    test('ohne bekannte Anzahl stehen alle Städte da, nach Slug', () {
      final List<CityOverviewEntry> entries = cityOverviewOf(<City>[
        city('rom'),
        city('bologna'),
      ], storyCounts: null);

      expect(slugsOf(entries), <String>['bologna', 'rom']);
      expect(entries.first.storyCount, isNull);
    });

    test('eine Stadt ohne Mittelpunkt zählt mit, ist aber kein Flugziel', () {
      final List<CityOverviewEntry> entries = cityOverviewOf(
        <City>[city('rom', hasCenter: false), city('wien')],
        storyCounts: <String, int>{'rom': 2, 'wien': 1},
      );

      expect(slugsOf(entries), <String>['rom', 'wien']);
      expect(entries.first.canFly, isFalse);
      expect(entries.last.canFly, isTrue);
    });

    test('die leere Liste bleibt leer', () {
      expect(cityOverviewOf(const <City>[], storyCounts: null), isEmpty);
      expect(
        cityOverviewOf(const <City>[], storyCounts: const <String, int>{}),
        isEmpty,
      );
    });
  });

  group('countryFlagOf', () {
    test('baut die Flagge aus dem Ländercode', () {
      expect(countryFlagOf('DE'), '🇩🇪');
      expect(countryFlagOf('si'), '🇸🇮');
    });

    test('ohne brauchbaren Code gibt es keine', () {
      expect(countryFlagOf(null), isNull);
      expect(countryFlagOf(''), isNull);
      expect(countryFlagOf('DEU'), isNull);
      expect(countryFlagOf('D1'), isNull);
    });
  });
}
