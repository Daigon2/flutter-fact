import 'package:fact_app/app/daily/daily_city_links.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Brücke von `daily` zu `city` und `facts` (P64).
void main() {
  test(
    'Städte mit Namen je Sprache und Intro, die Sammlung als Zahlen',
    () async {
      final ProviderContainer c = ProviderContainer(
        overrides: [
          citiesProvider.overrideWith(
            (ref) async => const <City>[
              City(
                id: CityId('m'),
                slug: 'muenchen',
                name: 'München',
                names: <String, String>{'en': 'Munich'},
              ),
              City(id: CityId('x'), slug: 'nirgendwo', name: 'Nirgendwo'),
            ],
          ),
          collectedFactsProvider.overrideWithBuild(
            (ref, _) => const <FactId>[FactId(3), FactId(9)],
          ),
          dailyCitiesProvider.overrideWith(dailyCitiesOf),
          dailyCollectedFactIdsProvider.overrideWith(dailyCollectedOf),
        ],
      );
      addTearDown(c.dispose);
      c.listen(dailyCitiesProvider, (_, _) {});
      await c.read(citiesProvider.future);

      final Map<String, DailyCityInfo> cities = c.read(dailyCitiesProvider);
      expect(cities['m']!.nameIn('en'), 'Munich');
      expect(cities['m']!.nameIn('de'), 'München');
      expect(cities['m']!.hasIntro, isTrue);
      expect(cities['x']!.hasIntro, isFalse);
      // P131f: das Bild zum Teilen hat die Farben der Willkommenskarte.
      final CityIntroCard welcome = cityIntroOf('muenchen')!.cards.first;
      expect(cities['m']!.gradient, (
        welcome.gradientStart,
        welcome.gradientEnd,
      ));
      expect(cities['x']!.gradient, isNull);
      expect(c.read(dailyCollectedFactIdsProvider), <int>{3, 9});
    },
  );
}
