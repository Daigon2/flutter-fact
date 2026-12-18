import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/facts/domain/reading_streak.dart';

/// [ReadDaysStore] auf dem Gerätespeicher, P60.
///
/// Ein eigener Schlüssel und nicht `fact_read_history` der PWA: die Quelle
/// merkt Geschichten mit Zeitpunkt, hier stehen Tage (siehe
/// `reading_streak.dart`). Gespeichert als Komma-Liste `JJJJ-MM-TT`.
///
/// Gehört zum Konto wie `read_history` in `clearUserScope`
/// (`storage.jsx:100`): `accountScopedKeys` löscht ihn beim Abmelden. Ein
/// Gast, der sich anmeldet, behält seine Serie, wie in der PWA.
final class KeyValueReadDaysStore implements ReadDaysStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueReadDaysStore(this._store);

  /// Schlüssel im Gerätespeicher.
  static const String storageKey = 'fact_read_days';

  /// So viele Tage bleiben, die jüngsten. Mehr als ein Jahr, damit eine
  /// lange Serie nie an der Grenze abbricht; die PWA hält 200 Geschichten.
  static const int maxDays = 400;

  final KeyValueStore _store;

  @override
  Set<ReadDay> read() {
    final String? raw = _store.readString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const <ReadDay>{};
    }
    return <ReadDay>{
      for (final String part in raw.split(','))
        if (ReadDay.fromStorage(part) case final ReadDay day) day,
    };
  }

  @override
  Future<void> write(Set<ReadDay> days) {
    final List<String> values =
        days.map((ReadDay day) => day.storageValue).toList()..sort();
    final List<String> kept = values.length > maxDays
        ? values.sublist(values.length - maxDays)
        : values;
    return _store.writeString(storageKey, kept.join(','));
  }
}
