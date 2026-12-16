import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Merkt am Gerät, für welches Konto ein Löschen unterwegs ist, P14.
///
/// Zwischen der Antwort des Servers und dem Aufräumen am Gerät kann die App
/// enden oder das Netz wegfallen. Ohne diese Merkung bliebe dann die Sammlung
/// eines gelöschten Kontos liegen, samt unbestätigter Funde.
///
/// Sie steht **vor** dem Aufruf und verschwindet erst, wenn klar ist, dass das
/// Konto noch besteht, oder wenn am Gerät aufgeräumt ist.
abstract interface class AccountDeletionMarker {
  /// Das Konto, dessen Löschen noch nicht abgeschlossen ist.
  String? read();

  /// Merkt [userId].
  Future<void> write(String userId);

  /// Vergisst die Merkung.
  Future<void> clear();
}

/// Die Merkung im Gerätespeicher.
class KeyValueAccountDeletionMarker implements AccountDeletionMarker {
  /// Liegt in [_store] unter [storageKey].
  const KeyValueAccountDeletionMarker(this._store);

  /// Der Schlüssel am Gerät. Die PWA hat keinen.
  static const String storageKey = 'fact_account_deletion_pending';

  final KeyValueStore _store;

  @override
  String? read() => _store.readString(storageKey);

  @override
  Future<void> write(String userId) => _store.writeString(storageKey, userId);

  @override
  Future<void> clear() => _store.remove(storageKey);
}

/// Der Standard merkt nur im Speicher; `bootstrap()` setzt
/// [KeyValueAccountDeletionMarker] ein.
final accountDeletionMarkerProvider = Provider<AccountDeletionMarker>(
  (ref) => KeyValueAccountDeletionMarker(InMemoryKeyValueStore()),
);
