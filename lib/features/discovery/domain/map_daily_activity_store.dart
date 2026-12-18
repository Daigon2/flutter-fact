/// Wann die App zuletzt im Vordergrund war, `fact_daily_last_active`
/// (`daily-story.jsx:269-282`). Daran misst der Ballon die Pause (P54).
abstract interface class MapDailyActivityStore {
  /// Der letzte gemerkte Zeitpunkt, `null` beim ersten Mal.
  DateTime? read();

  /// Merkt [at].
  Future<void> write(DateTime at);
}

/// Flüchtig, für Tests und den Standard ohne Gerät.
final class InMemoryMapDailyActivityStore implements MapDailyActivityStore {
  /// Erzeugt den Speicher mit [initial].
  InMemoryMapDailyActivityStore([this._at]);

  DateTime? _at;

  @override
  DateTime? read() => _at;

  @override
  Future<void> write(DateTime at) async => _at = at;
}
