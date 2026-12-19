import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/domain/daily_time_zone.dart';

/// [DailyZoneVersionStore] im Gerätespeicher (P64), je Konto unter
/// `fact_daily_zone_version.<Konto>`. Die PWA kennt den Schlüssel nicht, sie
/// setzt die Zone nie. Das Abmelden löscht ihn (`accountScopedKeys`).
final class KeyValueDailyZoneVersionStore implements DailyZoneVersionStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueDailyZoneVersionStore(this._store);

  /// Der Schlüssel für [account].
  static String storageKeyFor(String account) =>
      'fact_daily_zone_version.$account';

  final KeyValueStore _store;

  @override
  int? read(String account) =>
      int.tryParse(_store.readString(storageKeyFor(account)) ?? '');

  @override
  Future<void> write(String account, int version) =>
      _store.writeString(storageKeyFor(account), '$version');
}
