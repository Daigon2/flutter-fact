import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/identity/domain/last_username_store.dart';

/// [LastUsernameStore] auf dem Gerätespeicher (P117).
///
/// Ein Schlüssel je Konto; `accountScopedKeys` löscht ihn beim Abmelden. Den
/// Namen hält das Gerät ohnehin schon: er steckt in der gespeicherten Sitzung.
final class KeyValueLastUsernameStore implements LastUsernameStore {
  /// Baut auf dem Gerätespeicher aus `bootstrap()` auf.
  const KeyValueLastUsernameStore(this._store);

  /// Schlüssel für [account].
  static String storageKeyFor(String account) => 'fact_last_username.$account';

  final KeyValueStore _store;

  @override
  String? read(String account) => _store.readString(storageKeyFor(account));

  @override
  Future<void> write(String account, String? username) => username == null
      ? _store.remove(storageKeyFor(account))
      : _store.writeString(storageKeyFor(account), username);
}
