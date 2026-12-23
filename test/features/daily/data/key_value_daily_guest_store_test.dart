import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_guest_store.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Verlauf eines Gastes am Gerät.
void main() {
  test('die Kennung des Fakts übersteht einen Neustart (P131e)', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await KeyValueDailyGuestStore(device).replace(<DailyRecord>[
      DailyRecord(
        storyId: 'h',
        versionId: 'v',
        action: DailyAction.answer,
        day: DateTime.utc(2026, 12, 23),
        correct: true,
        factId: 41,
      ),
    ]);
    final DailyRecord back = KeyValueDailyGuestStore(device).read().single;
    expect(back.factId, 41);
    expect(back.correct, isTrue);
  });

  test('ein Eintrag von vorher hat keine und bleibt lesbar', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await device.writeString(
      KeyValueDailyGuestStore.storageKey,
      '[{"story_id":"h","version_id":"v","action":"${DailyAction.answer.code}",'
      '"day":"2026-12-22T00:00:00.000Z"}]',
    );
    expect(KeyValueDailyGuestStore(device).read().single.factId, isNull);
  });
}
