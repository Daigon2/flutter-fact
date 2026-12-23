import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/domain/repositories/last_city_count_store.dart';

/// [LastCityCountStore] auf dem Gerätespeicher (P117).
///
/// Ein Schlüssel je Konto, den `accountScopedKeys` beim Abmelden löscht. Der
/// des Gastes gehört wie dessen Sammlung dem Gerät.
final class KeyValueLastCityCountStore implements LastCityCountStore {
  /// Baut auf dem Gerätespeicher aus `bootstrap()` auf.
  const KeyValueLastCityCountStore(this._store);

  /// Schlüssel für [account], `null` ist der Gast.
  static String storageKeyFor(String? account) =>
      account == null ? 'fact_last_cities' : 'fact_last_cities.$account';

  final KeyValueStore _store;

  @override
  int? read(String? account) {
    final int? count = int.tryParse(
      _store.readString(storageKeyFor(account)) ?? '',
    );
    return count == null || count < 0 ? null : count;
  }

  @override
  Future<void> write(String? account, int count) =>
      _store.writeString(storageKeyFor(account), '$count');
}
