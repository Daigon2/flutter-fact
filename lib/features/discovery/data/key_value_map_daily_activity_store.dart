import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_activity_store.dart';

/// [MapDailyActivityStore] im Gerätespeicher, als UTC-Zeitstempel.
final class KeyValueMapDailyActivityStore implements MapDailyActivityStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueMapDailyActivityStore(this._store);

  /// Der Schlüssel der PWA.
  static const String storageKey = 'fact_daily_last_active';

  final KeyValueStore _store;

  @override
  DateTime? read() => DateTime.tryParse(_store.readString(storageKey) ?? '');

  @override
  Future<void> write(DateTime at) =>
      _store.writeString(storageKey, at.toUtc().toIso8601String());
}
