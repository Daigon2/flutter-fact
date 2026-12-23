import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_map_settings_store.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('dailyBalloonEligible (daily-story.jsx:88-93)', () {
    bool eligible({
      bool on = true,
      int starts = 2,
      bool tutorialShown = true,
      int collected = 0,
    }) => dailyBalloonEligible(
      balloonOn: on,
      appStarts: starts,
      tutorialShown: tutorialShown,
      collectedCount: collected,
    );

    test('ab dem zweiten Start', () {
      expect(eligible(starts: 1), isFalse);
      expect(eligible(starts: 2), isTrue);
    });

    test('beim ersten Start nur mit einem gesammelten Fakt', () {
      expect(eligible(starts: 1, collected: 1), isTrue);
    });

    test('Schalter aus schlägt alles', () {
      expect(eligible(on: false, starts: 9, collected: 3), isFalse);
    });

    test('ohne gesehenes Tutorial erst ab dem dritten Start', () {
      expect(eligible(tutorialShown: false, starts: 2), isFalse);
      expect(eligible(tutorialShown: false, starts: 1, collected: 4), isFalse);
      expect(eligible(tutorialShown: false, starts: 3), isTrue);
    });
  });

  group('DailyMapSettings.hiddenFor', () {
    test('gilt nur für den gemerkten Server-Tag', () {
      final DailyMapSettings settings = DailyMapSettings(
        hiddenOn: DateTime.utc(2026, 12, 18),
      );
      expect(settings.hiddenFor(DateTime.utc(2026, 12, 18)), isTrue);
      expect(settings.hiddenFor(DateTime.utc(2026, 12, 19)), isFalse);
      expect(const DailyMapSettings().hiddenFor(DateTime.utc(2026)), isFalse);
    });
  });

  group('KeyValueDailyMapSettingsStore', () {
    test('ohne Eintrag: Ballon an, kein Start, nichts ausgeblendet', () {
      final DailyMapSettings settings = KeyValueDailyMapSettingsStore(
        _MemoryKeyValueStore(),
      ).read();
      expect(settings.balloonOn, isTrue);
      expect(settings.appStarts, 0);
      expect(settings.hiddenOn, isNull);
    });

    test('Schalter, Starts und Tag überleben einen neuen Speicher', () async {
      final _MemoryKeyValueStore device = _MemoryKeyValueStore();
      final KeyValueDailyMapSettingsStore first = KeyValueDailyMapSettingsStore(
        device,
      );
      await first.countAppStart();
      await first.countAppStart();
      await first.write(
        first.read().copyWith(
          balloonOn: false,
          hiddenOn: DateTime.utc(2026, 12, 18),
        ),
      );

      final DailyMapSettings again = KeyValueDailyMapSettingsStore(
        device,
      ).read();
      expect(again.balloonOn, isFalse);
      expect(again.appStarts, 2);
      expect(again.hiddenOn, DateTime.utc(2026, 12, 18));
      // Die Schlüssel der PWA, je Gerät.
      expect(
        device.values.keys,
        containsAll(<String>[
          'fact_daily_balloon',
          'fact_daily_sessions',
          'fact_daily_hidden',
        ]),
      );
    });

    test('kaputte Einträge lesen sich wie keine', () {
      final _MemoryKeyValueStore device = _MemoryKeyValueStore()
        ..values['fact_daily_sessions'] = 'viele'
        ..values['fact_daily_hidden'] = 'gestern';
      final DailyMapSettings settings = KeyValueDailyMapSettingsStore(
        device,
      ).read();
      expect(settings.appStarts, 0);
      expect(settings.hiddenOn, isNull);
    });
  });
}

class _MemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object> values = <String, Object>{};

  @override
  bool? readBool(String key) => values[key] as bool?;

  @override
  String? readString(String key) => values[key] as String?;

  @override
  Future<void> writeBool(String key, bool value) async => values[key] = value;

  @override
  Future<void> writeString(String key, String value) async =>
      values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}
