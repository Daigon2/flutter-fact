import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/data/key_value_medal_seen_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Merkzettel für den Aufstiegs-Hinweis am Gerät (P62).
void main() {
  test('je Konto ein Schlüssel, ohne Eintrag null', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final KeyValueMedalSeenStore store = KeyValueMedalSeenStore(device);
    expect(store.read('a'), isNull);

    await store.write('a', <String, int>{'medal:collector': 2, 'city:rom': 0});
    expect(store.read('a'), <String, int>{'medal:collector': 2, 'city:rom': 0});
    expect(store.read('b'), isNull);
    expect(
      device.readString(KeyValueMedalSeenStore.storageKeyFor('a')),
      isNotNull,
    );
  });

  test('ein leerer Merkzettel ist ein Merkzettel, nicht null', () async {
    final KeyValueMedalSeenStore store = KeyValueMedalSeenStore(
      InMemoryKeyValueStore(),
    );
    await store.write('a', const <String, int>{});
    expect(store.read('a'), isEmpty);
  });

  test('unlesbare Teile fallen weg, der Rest bleibt', () {
    final KeyValueMedalSeenStore store = KeyValueMedalSeenStore(
      InMemoryKeyValueStore(<String, Object>{
        KeyValueMedalSeenStore.storageKeyFor('a'):
            'medal:a=1,kaputt,medal:b=x,=2,city:c=3',
      }),
    );
    expect(store.read('a'), <String, int>{'medal:a': 1, 'city:c': 3});
  });
}
