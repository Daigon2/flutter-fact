import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/identity/domain/signed_in_account_store.dart';

/// [SignedInAccountStore] auf dem Gerätespeicher.
final class KeyValueSignedInAccountStore implements SignedInAccountStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueSignedInAccountStore(this._store);

  /// Schlüssel im Gerätespeicher. Der Wert ist die Kennung, kein Token.
  static const String storageKey = 'fact_signed_in_account';

  final KeyValueStore _store;

  @override
  String? read() => _store.readString(storageKey);

  @override
  Future<void> write(String userId) => _store.writeString(storageKey, userId);

  @override
  Future<void> clear() => _store.remove(storageKey);
}
