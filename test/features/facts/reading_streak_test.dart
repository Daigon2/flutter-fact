import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/data/key_value_read_days_store.dart';
import 'package:fact_app/features/facts/domain/reading_streak.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Lese-Serie im Pass (P60): Tage in Folge mit mindestens einer
/// gelesenen Geschichte, `screen-profil.jsx:1467-1479`.
void main() {
  final DateTime morning = DateTime(2026, 12, 19, 8);

  Set<ReadDay> days(List<int> daysBeforeToday) => <ReadDay>{
    for (final int back in daysBeforeToday)
      ReadDay.of(DateTime(2026, 12, 19 - back, 12)),
  };

  group('readingStreak', () {
    test('ohne gelesene Tage ist sie 0', () {
      expect(readingStreak(const <ReadDay>{}, now: morning), 0);
    });

    test('heute gelesen und die drei Tage davor: 4', () {
      expect(readingStreak(days(<int>[0, 1, 2, 3]), now: morning), 4);
    });

    test('eine Lücke beendet die Zählung', () {
      expect(readingStreak(days(<int>[0, 1, 3, 4]), now: morning), 2);
    });

    test('heute noch nicht gelesen: die Serie von gestern steht noch', () {
      // Fund: die PWA zeigt hier 0 (`if (!days.has(today)) return 0`), obwohl
      // der Satz darunter erst einen ausgelassenen Tag als Ende nennt.
      expect(readingStreak(days(<int>[1, 2, 3]), now: morning), 3);
    });

    test('gestern und heute nicht gelesen: 0', () {
      expect(readingStreak(days(<int>[2, 3, 4]), now: morning), 0);
    });

    test('über einen Monatswechsel', () {
      final Set<ReadDay> read = <ReadDay>{
        ReadDay.of(DateTime(2026, 12, 1, 9)),
        ReadDay.of(DateTime(2026, 11, 30, 23, 59)),
        ReadDay.of(DateTime(2026, 11, 29)),
      };
      expect(readingStreak(read, now: DateTime(2026, 12, 1, 20)), 3);
    });

    test('die Tageszeit zählt nicht, nur der Kalendertag', () {
      final Set<ReadDay> read = <ReadDay>{
        ReadDay.of(DateTime(2026, 12, 18, 23, 59)),
        ReadDay.of(DateTime(2026, 12, 19, 0, 1)),
      };
      expect(readingStreak(read, now: DateTime(2026, 12, 19, 0, 2)), 2);
    });
  });

  test('ReadDay schreibt und liest sich als JJJJ-MM-TT', () {
    final ReadDay day = ReadDay.of(DateTime(2026, 3, 7, 18));
    expect(day.storageValue, '2026-03-07');
    expect(ReadDay.fromStorage('2026-03-07'), day);
    for (final String bad in <String>[
      '',
      '2026-3-7',
      'gestern',
      '2026-13-01',
    ]) {
      expect(ReadDay.fromStorage(bad), isNull, reason: bad);
    }
  });

  group('gelesene Tage am Gerät', () {
    late InMemoryKeyValueStore device;
    late DateTime now;

    ProviderContainer start() {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          readDaysStoreProvider.overrideWithValue(
            KeyValueReadDaysStore(device),
          ),
          readClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    setUp(() {
      device = InMemoryKeyValueStore();
      now = DateTime(2026, 12, 17, 10);
    });

    test('drei Tage gelesen ergeben 3 und überleben den Neustart', () async {
      final ProviderContainer first = start();
      expect(first.read(readingStreakProvider), 0);
      for (int day = 17; day <= 19; day++) {
        now = DateTime(2026, 12, day, 10);
        await first.read(readDaysProvider.notifier).markRead();
      }
      expect(first.read(readingStreakProvider), 3);
      expect(KeyValueReadDaysStore.storageKey, 'fact_read_days');

      expect(start().read(readingStreakProvider), 3);
    });

    test('zweimal am selben Tag ist ein Tag', () async {
      final ProviderContainer container = start();
      await container.read(readDaysProvider.notifier).markRead();
      now = now.add(const Duration(hours: 5));
      await container.read(readDaysProvider.notifier).markRead();
      expect(container.read(readDaysProvider), hasLength(1));
    });

    test('ein Tag Pause setzt sie auf 0', () async {
      final ProviderContainer container = start();
      await container.read(readDaysProvider.notifier).markRead();
      now = DateTime(2026, 12, 19, 10);
      expect(container.read(readingStreakProvider), 0);
    });

    test('es bleiben die letzten 400 Tage, nicht mehr', () async {
      final ProviderContainer container = start();
      for (int i = 0; i < 405; i++) {
        now = DateTime(2025, 1, 1 + i, 10);
        await container.read(readDaysProvider.notifier).markRead();
      }
      final Set<ReadDay> kept = start().read(readDaysProvider);
      expect(kept, hasLength(KeyValueReadDaysStore.maxDays));
      expect(kept, contains(ReadDay.of(now)));
      expect(kept, isNot(contains(ReadDay.of(DateTime(2025, 1, 1)))));
    });

    test('Sammeln zählt als gelesen, wie `app.jsx:1219`', () async {
      final ProviderContainer container = start();
      await container
          .read(collectedFactsProvider.notifier)
          .collect(const FactId(7));
      expect(container.read(readDaysProvider), <ReadDay>{ReadDay.of(now)});
    });

    test('ein Abgleich mit dem Server zählt nicht als gelesen', () async {
      final ProviderContainer container = start();
      await container.read(collectedFactsProvider.notifier).replaceAll(
        const <FactId>[FactId(1), FactId(2)],
      );
      expect(container.read(readDaysProvider), isEmpty);
    });

    test('ein kaputter Eintrag verwirft nicht die anderen', () async {
      await device.writeString(
        KeyValueReadDaysStore.storageKey,
        '2026-12-16,quatsch,2026-12-17',
      );
      expect(start().read(readDaysProvider), <ReadDay>{
        ReadDay.of(DateTime(2026, 12, 16)),
        ReadDay.of(DateTime(2026, 12, 17)),
      });
    });
  });
}
