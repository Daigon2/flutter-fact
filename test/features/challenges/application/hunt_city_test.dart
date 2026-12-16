import 'package:fact_app/features/challenges/application/hunt_city.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Stadt der Schnitzeljagd, `screen-challenge.jsx:2568-2569`.
void main() {
  const City muenchen = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    names: <String, String>{'de': 'München', 'en': 'Munich'},
  );
  const City rom = City(id: CityId('r'), slug: 'rom', name: 'Rom');

  City? huntCity({City? position, City? map}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        positionCityProvider.overrideWithValue(position),
        currentCityProvider.overrideWithValue(map),
      ],
    );
    addTearDown(container.dispose);
    return container.read(huntCityProvider);
  }

  test('die Stadt, in der man steht, geht vor der auf der Karte', () {
    expect(huntCity(position: muenchen, map: rom), muenchen);
  });

  test('ohne Ortung in einer Stadt gilt die auf der Karte', () {
    expect(huntCity(map: rom), rom);
  });

  test('ohne beides gibt es keine Stadt, auch nicht München', () {
    expect(huntCity(), isNull);
  });

  Fact fact(int id, FactCity? city) => Fact(
    id: FactId(id),
    content: FactText(title: 'Fakt $id'),
    city: city,
  );

  test('der Kandidatenpool enthält nur Fakten dieser Stadt', () {
    final List<Fact> facts = <Fact>[
      fact(1, const FactCity('München', id: CityId('m'))),
      fact(2, const FactCity('Rom', id: CityId('r'))),
      fact(3, const FactCity('München')),
      fact(4, null),
      // Gleicher Name, andere Stadt: die Kennung entscheidet.
      fact(5, const FactCity('München', id: CityId('x'))),
    ];
    List<int> ids(City city) =>
        factsInCity(facts, city).map((Fact f) => f.id.value).toList();

    expect(ids(muenchen), <int>[1, 3]);
    expect(ids(rom), <int>[2]);
  });

  group('Name der laufenden Jagd', () {
    HuntPlan planIn(FactCity? city) => HuntPlan(
      stops: <HuntStop>[
        HuntStop(
          fact: fact(1, city),
          puzzle: const FactPuzzle(question: '?'),
        ),
      ],
      difficulty: PuzzleDifficulty.leicht,
      duration: HuntDuration.thirty,
    );

    test('kommt aus der Städteliste, in der Sprache der App', () {
      final HuntPlan plan = planIn(const FactCity('München', id: CityId('m')));

      expect(huntCityName(plan, <City>[rom, muenchen], 'en'), 'Munich');
      expect(huntCityName(plan, <City>[rom, muenchen], 'de'), 'München');
    });

    test('ohne Liste gilt der Name am Fakt', () {
      expect(
        huntCityName(planIn(const FactCity('München')), <City>[], 'en'),
        'München',
      );
    });

    test('ohne Stadt am Fakt gibt es keinen Namen', () {
      expect(huntCityName(planIn(null), <City>[muenchen], 'de'), isNull);
    });
  });
}
