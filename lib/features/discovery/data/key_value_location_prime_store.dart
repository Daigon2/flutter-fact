import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';

/// [LocationPrimeStore] auf dem Gerätespeicher (P36).
final class KeyValueLocationPrimeStore implements LocationPrimeStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueLocationPrimeStore(this._store);

  /// `screen-map.jsx:4152`, `:5874`, `:5884`.
  static const String storageKey = 'fact_loc_primed';

  final KeyValueStore _store;

  @override
  LocationPrimeChoice read() =>
      LocationPrimeChoice.fromStorage(_store.readString(storageKey));

  @override
  Future<void> write(LocationPrimeChoice choice) {
    final String? value = choice.storageValue;
    return value == null
        ? _store.remove(storageKey)
        : _store.writeString(storageKey, value);
  }
}
