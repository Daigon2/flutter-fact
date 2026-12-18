import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/data/key_value_map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ohne Eintrag ist noch nichts gesagt', () {
    expect(
      KeyValueMapDailySpeechStore(InMemoryKeyValueStore()).read(),
      const MapDailySpeech(),
    );
  });

  test('übersteht einen Neustart unter den Schlüsseln der PWA', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final MapDailySpeech said = MapDailySpeech(
      introSeen: true,
      saidOn: DateTime.utc(2026, 12, 18),
    );
    await KeyValueMapDailySpeechStore(device).write(said);

    expect(KeyValueMapDailySpeechStore(device).read(), said);
    expect(device.readBool('fact_daily_intro_seen'), isTrue);
    expect(device.readString('fact_daily_bubble_day'), '2026-12-18');
  });

  test('ein kaputter Tag liest sich wie keiner', () {
    final KeyValueMapDailySpeechStore store = KeyValueMapDailySpeechStore(
      InMemoryKeyValueStore(<String, Object>{
        'fact_daily_intro_seen': true,
        'fact_daily_bubble_day': '20581',
      }),
    );
    expect(store.read(), const MapDailySpeech(introSeen: true));
  });
}
