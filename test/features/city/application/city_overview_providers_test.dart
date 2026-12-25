import 'dart:async';

import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const City muenchen = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
  );
  const City wien = City(id: CityId('w'), slug: 'wien', name: 'Wien');

  var nextId = 0;
  Fact fact(
    FactCity? city, {
    bool own = false,
    bool approved = true,
    bool located = true,
  }) => Fact(
    id: FactId(++nextId),
    content: const FactText(title: 'x', category: 'Historisch'),
    city: city,
    isUserCreated: own,
    isApproved: approved,
    coordinates: located
        ? const FactCoordinates(latitude: 48, longitude: 11)
        : null,
  );
  const FactCity inMunich = FactCity('München', id: CityId('m'));
  const FactCity inVienna = FactCity('Wien', id: CityId('w'));

  Future<AsyncValue<List<CityOverviewEntry>>> overview({
    required FutureOr<List<City>> Function() cities,
    required FutureOr<List<Fact>> Function() facts,
  }) async {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        citiesProvider.overrideWith((ref) => cities()),
        allFactsProvider.overrideWith((ref) async => facts()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(cityOverviewProvider, (_, _) {});
    await pumpEventQueue();
    return container.read(cityOverviewProvider);
  }

  List<String> rowsOf(AsyncValue<List<CityOverviewEntry>> value) => value
      .requireValue
      .map((CityOverviewEntry e) => '${e.city.slug}:${e.storyCount}')
      .toList();

  test('zählt je Stadt über die Kennung und sortiert', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => const <City>[muenchen, wien],
      facts: () => <Fact>[fact(inMunich), fact(inVienna), fact(inVienna)],
    );
    expect(rowsOf(value), <String>['wien:2', 'muenchen:1']);
  });

  test(
    'Geschichten von Nutzern zählen, ungeprüfte und ortlose nicht',
    () async {
      final AsyncValue<List<CityOverviewEntry>> value = await overview(
        cities: () => const <City>[muenchen, wien],
        facts: () => <Fact>[
          fact(inMunich),
          fact(inMunich, own: true),
          fact(inMunich, approved: false),
          fact(inMunich, located: false),
          fact(inVienna, own: true),
          fact(null),
        ],
      );
      expect(rowsOf(value), <String>['muenchen:2', 'wien:1']);
    },
  );

  test('ein Fakt ohne Kennung zählt über den Slug', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => const <City>[muenchen],
      facts: () => <Fact>[fact(const FactCity('München'))],
    );
    expect(rowsOf(value), <String>['muenchen:1']);
  });

  test('ohne Fakten stehen die Städte ohne Anzahl da', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => const <City>[wien, muenchen],
      facts: () => throw StateError('offline'),
    );
    expect(rowsOf(value), <String>['muenchen:null', 'wien:null']);
  });

  test('ohne Städte ist es ein Fehler und keine leere Liste', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => throw StateError('offline'),
      facts: () => <Fact>[fact(inMunich)],
    );
    expect(value.hasError, isTrue);
    expect(value.hasValue, isFalse);
  });

  test('die leere Städteliste ist leer und kein Fehler', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => const <City>[],
      facts: () => const <Fact>[],
    );
    expect(value.requireValue, isEmpty);
  });

  test('solange die Fakten laden, steht noch keine Zahl da', () async {
    final AsyncValue<List<CityOverviewEntry>> value = await overview(
      cities: () => const <City>[muenchen],
      facts: () => Completer<List<Fact>>().future,
    );
    expect(value.hasValue, isFalse);
    expect(value.hasError, isFalse);
  });
}
