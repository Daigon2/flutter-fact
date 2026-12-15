import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';

/// Speichert die Ausrichtung der Karte unter demselben Schlüssel wie die PWA.
final class KeyValueMapOrientationStore implements MapOrientationStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueMapOrientationStore(this._store);

  /// `storage.jsx:242-243`.
  static const String storageKey = 'fact_map_orient';

  final KeyValueStore _store;

  @override
  MapOrientation read() =>
      MapOrientation.fromStorage(_store.readString(storageKey));

  @override
  Future<void> write(MapOrientation orientation) =>
      _store.writeString(storageKey, orientation.storageValue);
}
