import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/facts/domain/reading_streak.dart';

/// [ReadDaysStore] auf dem Gerätespeicher, P60.
///
/// Ein eigener Schlüssel und nicht `fact_read_history` der PWA: die Quelle
/// merkt Geschichten mit Zeitpunkt, hier stehen Tage (siehe
/// `reading_streak.dart`). Gespeichert als Komma-Liste `JJJJ-MM-TT`.
///
/// Gehört zum Konto wie `read_history` in `clearUserScope`
/// (`storage.jsx:100`): `accountScopedKeys` löscht ihn beim Abmelden. Seit
/// P121 (E-690) hat jedes Konto seinen eigenen Schlüssel, damit die Serie ein
/// Ende der Sitzung von außen übersteht, ohne dass ein Gast sie sieht.
final class KeyValueReadDaysStore implements ReadDaysStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueReadDaysStore(this._store);

  /// Schlüssel der Tage des Gastes.
  static const String storageKey = 'fact_read_days';

  /// Schlüssel der Tage von [account], `null` ist der Gast.
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  /// So viele Tage bleiben, die jüngsten. Mehr als ein Jahr, damit eine
  /// lange Serie nie an der Grenze abbricht; die PWA hält 200 Geschichten.
  static const int maxDays = 400;

  final KeyValueStore _store;

  @override
  Set<ReadDay> read(String? account) {
    final String? raw = _store.readString(storageKeyFor(account));
    if (raw == null || raw.isEmpty) {
      return const <ReadDay>{};
    }
    return <ReadDay>{
      for (final String part in raw.split(','))
        if (ReadDay.fromStorage(part) case final ReadDay day) day,
    };
  }

  @override
  Future<void> write(String? account, Set<ReadDay> days) {
    final String key = storageKeyFor(account);
    if (days.isEmpty) {
      return _store.remove(key);
    }
    final List<String> values =
        days.map((ReadDay day) => day.storageValue).toList()..sort();
    final List<String> kept = values.length > maxDays
        ? values.sublist(values.length - maxDays)
        : values;
    return _store.writeString(key, kept.join(','));
  }
}
