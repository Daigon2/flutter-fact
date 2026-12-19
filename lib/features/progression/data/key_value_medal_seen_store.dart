import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_seen_store.dart';

/// [MedalSeenStore] auf dem Gerätespeicher (P62).
///
/// Ein Schlüssel je Konto, gespeichert als `medal:collector=2,city:rom=0`.
/// Gehört zum Konto wie `seen_medals` in `clearUserScope`
/// (`storage.jsx:102`): `accountScopedKeys` löscht ihn beim Abmelden. Wer
/// sich wieder anmeldet, beginnt still beim dann gültigen Stand.
final class KeyValueMedalSeenStore implements MedalSeenStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueMedalSeenStore(this._store);

  /// Schlüssel im Gerätespeicher für [account].
  static String storageKeyFor(String account) => 'fact_seen_medals.$account';

  final KeyValueStore _store;

  @override
  Map<String, int>? read(String account) {
    final String? raw = _store.readString(storageKeyFor(account));
    if (raw == null) {
      return null;
    }
    final Map<String, int> marks = <String, int>{};
    for (final String part in raw.split(',')) {
      final int at = part.lastIndexOf('=');
      if (at <= 0) {
        continue;
      }
      final int? tier = int.tryParse(part.substring(at + 1));
      if (tier != null) {
        marks[part.substring(0, at)] = tier;
      }
    }
    return marks;
  }

  @override
  Future<void> write(String account, Map<String, int> marks) =>
      _store.writeString(
        storageKeyFor(account),
        <String>[
          for (final MapEntry<String, int> mark in marks.entries)
            '${mark.key}=${mark.value}',
        ].join(','),
      );
}
