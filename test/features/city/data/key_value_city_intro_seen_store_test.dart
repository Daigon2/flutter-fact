import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/city/data/key_value_city_intro_seen_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const String key = KeyValueCityIntroSeenStore.storageKey;

  test('der Schlüssel heißt wie in der PWA', () {
    expect(key, 'fact_seen_city_intros');
  });

  test('geschrieben und wieder gelesen', () async {
    final InMemoryKeyValueStore preferences = InMemoryKeyValueStore();
    await KeyValueCityIntroSeenStore(
      preferences,
    ).writeSeen(<String>{'wien', 'rom'});

    expect(KeyValueCityIntroSeenStore(preferences).readSeen(), <String>{
      'rom',
      'wien',
    });
  });

  test('leer, kaputt oder fremd geformt heißt: noch nichts gesehen', () {
    for (final String? raw in <String?>[null, '', '{', '{"a":1}', '7']) {
      final InMemoryKeyValueStore preferences = InMemoryKeyValueStore(
        <String, Object>{key: ?raw},
      );
      expect(
        KeyValueCityIntroSeenStore(preferences).readSeen(),
        isEmpty,
        reason: '$raw',
      );
    }
  });

  test('fremde Einträge fallen heraus, die lesbaren bleiben', () {
    final InMemoryKeyValueStore preferences = InMemoryKeyValueStore(
      <String, Object>{key: '["rom", 3, null]'},
    );
    expect(KeyValueCityIntroSeenStore(preferences).readSeen(), <String>{'rom'});
  });
}
