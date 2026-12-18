/// Was der Tagesballon schon gesagt hat (P56), je Gerät wie in der PWA:
/// `fact_daily_intro_seen` und `fact_daily_bubble_day`
/// (`daily-story.jsx:19-20`, `:350-360`).
library;

/// Der gemerkte Stand der Sprechblasen.
final class MapDailySpeech {
  /// Erzeugt den Stand. Ohne Eintrag ist noch nichts gesagt.
  const MapDailySpeech({this.introSeen = false, this.saidOn});

  /// Ob die einmalige Erklärung schon zu sehen war.
  final bool introSeen;

  /// Der Tag, an dem zuletzt eine Blase kam, nur Jahr, Monat und Tag.
  ///
  /// Die PWA zählte Tage nach der Uhr des Geräts ab vier Uhr. Hier ist es der
  /// Daily-Tag des Servers, an dem auch die Geschichte wechselt; nur ohne ihn
  /// gilt der Tag des Geräts.
  final DateTime? saidOn;

  @override
  bool operator ==(Object other) =>
      other is MapDailySpeech &&
      other.introSeen == introSeen &&
      other.saidOn == saidOn;

  @override
  int get hashCode => Object.hash(introSeen, saidOn);
}

/// Wo [MapDailySpeech] liegt. Lesen ist synchron, weil `bootstrap()` den
/// Gerätespeicher vor dem Start lädt.
abstract interface class MapDailySpeechStore {
  /// Der gespeicherte Stand.
  MapDailySpeech read();

  /// Speichert [speech].
  Future<void> write(MapDailySpeech speech);
}

/// Flüchtig, für Tests und den Standard ohne Gerät.
final class InMemoryMapDailySpeechStore implements MapDailySpeechStore {
  /// Erzeugt den Speicher mit [initial].
  InMemoryMapDailySpeechStore([MapDailySpeech initial = const MapDailySpeech()])
    : _speech = initial;

  MapDailySpeech _speech;

  @override
  MapDailySpeech read() => _speech;

  @override
  Future<void> write(MapDailySpeech speech) async => _speech = speech;
}
