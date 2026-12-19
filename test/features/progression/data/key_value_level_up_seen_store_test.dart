import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/data/key_value_level_up_seen_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das höchste schon gemeldete Level, je Konto am Gerät (P44b).
void main() {
  test('je Konto ein Schlüssel, ohne Eintrag null', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final KeyValueLevelUpSeenStore store = KeyValueLevelUpSeenStore(device);
    expect(store.read('a'), isNull);

    await store.write('a', 4);

    expect(store.read('a'), 4);
    expect(store.read('b'), isNull);
    expect(device.readString(KeyValueLevelUpSeenStore.storageKeyFor('a')), '4');
  });

  test('ein unlesbarer Eintrag zählt wie keiner', () {
    final KeyValueLevelUpSeenStore store = KeyValueLevelUpSeenStore(
      InMemoryKeyValueStore(<String, Object>{
        KeyValueLevelUpSeenStore.storageKeyFor('a'): 'vier',
      }),
    );
    expect(store.read('a'), isNull);
  });
}
