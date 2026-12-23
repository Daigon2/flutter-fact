import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/domain/entities/last_read.dart';
import 'package:fact_app/features/collection/domain/repositories/last_read_store.dart';

/// [LastReadStore] auf dem Gerätespeicher (P123).
///
/// Ein Schlüssel je Konto, den `accountScopedKeys` beim Abmelden löscht. Der
/// des Gastes gehört wie dessen Sammlung dem Gerät. Der Wert ist
/// `Kennung,Pixel`, etwa `41,120`.
final class KeyValueLastReadStore implements LastReadStore {
  /// Baut auf dem Gerätespeicher aus `bootstrap()` auf.
  const KeyValueLastReadStore(this._store);

  /// Schlüssel für [account], `null` ist der Gast.
  static String storageKeyFor(String? account) =>
      account == null ? 'fact_last_read' : 'fact_last_read.$account';

  final KeyValueStore _store;

  @override
  LastRead? read(String? account) {
    final List<String> parts = (_store.readString(storageKeyFor(account)) ?? '')
        .split(',');
    final int? factId = int.tryParse(parts.first);
    if (factId == null) {
      return null;
    }
    final double offset = parts.length > 1 ? double.tryParse(parts[1]) ?? 0 : 0;
    return LastRead(factId, offset: offset.isFinite && offset > 0 ? offset : 0);
  }

  @override
  Future<void> write(String? account, LastRead lastRead) => _store.writeString(
    storageKeyFor(account),
    '${lastRead.factId},${lastRead.offset.round()}',
  );
}
