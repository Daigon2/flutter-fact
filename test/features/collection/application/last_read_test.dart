import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_read_store.dart';
import 'package:fact_app/features/collection/domain/entities/last_read.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wo zuletzt gelesen wurde, für „Weiterlesen“ (P123, E-80).
void main() {
  late InMemoryKeyValueStore device;

  setUp(() => device = InMemoryKeyValueStore());

  ProviderContainer start({
    String? account = 'a',
    List<int> collected = const <int>[1, 2],
  }) {
    final container = ProviderContainer(
      overrides: [
        travelBookFactsProvider.overrideWith(
          (ref) async => <Fact>[
            const Fact(
              id: FactId(1),
              content: FactText(title: 'Der Löwe'),
              city: FactCity('München'),
            ),
            const Fact(
              id: FactId(2),
              content: FactText(title: 'Ohne Stadt'),
            ),
          ],
        ),
        collectedFactsAccountProvider.overrideWithValue(account),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              InMemoryCollectedFactsStore(collected.map(FactId.new).toList()),
        ),
        lastReadStoreProvider.overrideWithValue(KeyValueLastReadStore(device)),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(lastReadProvider, (_, _) {})
      ..listen(lastReadFactProvider, (_, _) {});
    return container;
  }

  group('Speicher', () {
    test('Seite und Stelle kommen je Konto zurück', () async {
      final store = KeyValueLastReadStore(device);
      await store.write('a', const LastRead(7, offset: 119.6));
      await store.write(null, const LastRead(8));

      expect(store.read('a'), const LastRead(7, offset: 120));
      expect(store.read(null), const LastRead(8));
      expect(store.read('b'), isNull);
    });

    for (final (String stored, LastRead? expected) in <(String, LastRead?)>[
      ('', null),
      ('kaputt', null),
      ('7', LastRead(7)),
      ('7,quer', LastRead(7)),
      ('7,-20', LastRead(7)),
      ('7,NaN', LastRead(7)),
      ('7,Infinity', LastRead(7)),
    ]) {
      test('„$stored“ ergibt $expected', () async {
        await device.writeString(
          KeyValueLastReadStore.storageKeyFor('a'),
          stored,
        );
        expect(KeyValueLastReadStore(device).read('a'), expected);
      });
    }
  });

  test('eine neue Seite beginnt oben, dieselbe behält ihre Stelle', () async {
    final ProviderContainer container = start();
    final LastReadNotifier notifier = container.read(lastReadProvider.notifier);

    await notifier.remember(1);
    await notifier.remember(1, offset: 300);
    await notifier.remember(1);
    expect(container.read(lastReadProvider), const LastRead(1, offset: 300));
    expect(
      KeyValueLastReadStore(device).read('a'),
      const LastRead(1, offset: 300),
    );

    await notifier.remember(2);
    expect(container.read(lastReadProvider), const LastRead(2));
  });

  test('ein anderes Konto sieht nichts davon', () async {
    await start().read(lastReadProvider.notifier).remember(1);
    expect(start(account: 'b').read(lastReadProvider), isNull);
    expect(start(account: null).read(lastReadProvider), isNull);
  });

  test('„Weiterlesen“ gibt es nur für Gesammeltes in einem Band', () async {
    Future<Fact?> after(
      int factId, {
      List<int> collected = const [1, 2],
    }) async {
      final ProviderContainer container = start(collected: collected);
      await container.read(travelBookFactsProvider.future);
      await container.read(lastReadProvider.notifier).remember(factId);
      return container.read(lastReadFactProvider);
    }

    expect((await after(1))?.id, const FactId(1));
    expect(await after(1, collected: <int>[2]), isNull);
    expect(await after(2), isNull, reason: 'ohne Stadt kein Buch');
    expect(await after(99, collected: <int>[99]), isNull);
  });
}
