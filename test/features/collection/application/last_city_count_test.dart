import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_city_count_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// E-330: die Zahl der Städte im Kopf des Reisebuchs ohne Netz (P117).
void main() {
  late InMemoryKeyValueStore device;

  setUp(() => device = InMemoryKeyValueStore());

  ProviderContainer start({
    required List<int> collected,
    bool offline = true,
    String? account = 'a',
  }) {
    final container = ProviderContainer(
      overrides: [
        travelBookFactsProvider.overrideWith(
          (ref) async => offline ? throw StateError('offline') : const <Fact>[],
        ),
        collectedFactsAccountProvider.overrideWithValue(account),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              InMemoryCollectedFactsStore(collected.map(FactId.new).toList()),
        ),
        lastCityCountStoreProvider.overrideWithValue(
          KeyValueLastCityCountStore(device),
        ),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    container.listen(knownCityCountProvider, (_, _) {});
    return container;
  }

  test('ohne Netz gilt die letzte Zahl dieses Kontos', () async {
    await KeyValueLastCityCountStore(device).write('a', 3);

    final ProviderContainer own = start(collected: <int>[1, 2]);
    final ProviderContainer other = start(collected: <int>[1, 2], account: 'b');
    await pumpEventQueue();

    expect(own.read(knownCityCountProvider), 3);
    expect(other.read(knownCityCountProvider), isNull);
  });

  test('ohne Netz und ohne frühere Zahl ist sie unbekannt', () async {
    final ProviderContainer container = start(collected: <int>[1]);
    await pumpEventQueue();
    expect(container.read(knownCityCountProvider), isNull);
  });

  test('wer nichts gesammelt hat, hat sicher keine Stadt', () async {
    final ProviderContainer container = start(collected: <int>[]);
    await pumpEventQueue();
    expect(container.read(knownCityCountProvider), 0);
  });

  test('ein geladenes Regal schreibt seine Städtezahl ans Gerät', () async {
    await KeyValueLastCityCountStore(device).write('a', 3);
    final ProviderContainer container = start(
      collected: <int>[],
      offline: false,
    );
    await container.read(libraryShelfProvider.future);
    await pumpEventQueue();

    expect(container.read(knownCityCountProvider), 0);
    expect(KeyValueLastCityCountStore(device).read('a'), 0);
  });

  test('das geladene Regal zählt, nicht die gemerkte Zahl', () async {
    await KeyValueLastCityCountStore(device).write('a', 9);
    final container = ProviderContainer(
      overrides: [
        collectedFactsAccountProvider.overrideWithValue('a'),
        libraryShelfProvider.overrideWith(
          (ref) async => <LibraryVolume>[
            const LibraryVolume(
              cityKey: 'muenchen',
              name: 'München',
              palette: walletCityDefault,
              hasOwnPalette: false,
              collected: 1,
              total: 2,
            ),
            // Zählt nicht: dort ist noch nichts gesammelt.
            const LibraryVolume(
              cityKey: 'rom',
              name: 'Rom',
              palette: walletCityDefault,
              hasOwnPalette: false,
              collected: 0,
              total: 2,
            ),
          ],
        ),
        lastCityCountStoreProvider.overrideWithValue(
          KeyValueLastCityCountStore(device),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(knownCityCountProvider, (_, _) {});
    await container.read(libraryShelfProvider.future);
    expect(container.read(knownCityCountProvider), 1);
  });
}
