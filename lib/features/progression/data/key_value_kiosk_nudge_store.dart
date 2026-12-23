import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_nudge_store.dart';

/// [KioskNudgeStore] auf dem Gerätespeicher (P131e).
final class KeyValueKioskNudgeStore implements KioskNudgeStore {
  /// [_store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueKioskNudgeStore(this._store);

  /// Der Schlüssel eines Kontos.
  static String storageKeyFor(String account) => 'fact_kiosk_nudged.$account';

  final KeyValueStore _store;

  @override
  bool wasShown(String account) =>
      _store.readString(storageKeyFor(account)) != null;

  @override
  Future<void> markShown(String account) =>
      _store.writeString(storageKeyFor(account), '1');
}
