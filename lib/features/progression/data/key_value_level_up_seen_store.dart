import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';

/// [LevelUpSeenStore] auf dem Gerätespeicher (P44b).
///
/// Ein Schlüssel je Konto mit dem höchsten gemeldeten Level. Die PWA merkt
/// `level_paid` je Browser und löscht es beim Abmelden nicht; der Nächste am
/// Gerät bekam dort keine Meldung, und die Münzen zahlte der Browser (E-179).
/// Hier löscht `accountScopedKeys` den Schlüssel beim Abmelden, und wer sich
/// wieder anmeldet, beginnt still beim dann gültigen Stand.
final class KeyValueLevelUpSeenStore implements LevelUpSeenStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueLevelUpSeenStore(this._store);

  /// Schlüssel im Gerätespeicher für [account].
  static String storageKeyFor(String account) => 'fact_seen_level.$account';

  final KeyValueStore _store;

  @override
  int? read(String account) =>
      int.tryParse(_store.readString(storageKeyFor(account)) ?? '');

  @override
  Future<void> write(String account, int level) =>
      _store.writeString(storageKeyFor(account), '$level');
}
