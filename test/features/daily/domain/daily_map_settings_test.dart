import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_map_settings_store.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    test('ohne Eintrag: Schalter an, nichts ausgeblendet', () {
      final DailyMapSettings settings = KeyValueDailyMapSettingsStore(
        _MemoryKeyValueStore(),
      ).read();
      expect(settings.isOn, isTrue);
      expect(settings.hiddenOn, isNull);
    });

    test('Schalter und Tag überleben einen neuen Speicher', () async {
      final _MemoryKeyValueStore device = _MemoryKeyValueStore();
      final KeyValueDailyMapSettingsStore first = KeyValueDailyMapSettingsStore(
        device,
      );
      await first.write(
        first.read().copyWith(
          isOn: false,
          hiddenOn: DateTime.utc(2026, 12, 18),
        ),
      );

      final DailyMapSettings again = KeyValueDailyMapSettingsStore(
        device,
      ).read();
      expect(again.isOn, isFalse);
      expect(again.hiddenOn, DateTime.utc(2026, 12, 18));
      // Die Schlüssel der PWA, je Gerät.
      expect(
        device.values.keys,
        containsAll(<String>['fact_daily_balloon', 'fact_daily_hidden']),
      );
    });

    test('ein kaputter Eintrag liest sich wie keiner', () {
      final _MemoryKeyValueStore device = _MemoryKeyValueStore()
        ..values['fact_daily_hidden'] = 'gestern';
      final DailyMapSettings settings = KeyValueDailyMapSettingsStore(
        device,
      ).read();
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
