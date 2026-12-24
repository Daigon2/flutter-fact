/// Was am Gerät über die Geschichte auf der Karte liegt (P54).
///
/// Zwei Schlüssel der PWA, je Gerät und nicht je Konto, wie dort im
/// `localStorage` (`daily-story.jsx:14-21`): der Schalter im Profil
/// (`fact_daily_balloon`) und der Tag, an dem die Karte unten weggetippt wurde
/// (`fact_daily_hidden`).
library;

/// Der Stand am Gerät.
final class DailyMapSettings {
  /// Erzeugt den Stand. Ohne Eintrag ist der Schalter an.
  const DailyMapSettings({this.isOn = true, this.hiddenOn});

  /// Der Schalter „Geschichte des Tages auf der Karte“ im Profil.
  final bool isOn;

  /// Der Server-Tag, an dem die Karte unten ausgeblendet wurde.
  ///
  /// Die PWA merkte sich den Tag nach der Uhr des Geräts. Hier ist es der
  /// Daily-Tag des Servers, derselbe, der die Geschichte wechselt (P22).
  final DateTime? hiddenOn;

  /// Ob die Karte unten am Server-Tag [serverDay] ausgeblendet ist.
  bool hiddenFor(DateTime serverDay) {
    final DateTime? day = hiddenOn;
    return day != null &&
        day.year == serverDay.year &&
        day.month == serverDay.month &&
        day.day == serverDay.day;
  }

  /// Kopie mit geänderten Werten.
  DailyMapSettings copyWith({bool? isOn, DateTime? hiddenOn}) =>
      DailyMapSettings(
        isOn: isOn ?? this.isOn,
        hiddenOn: hiddenOn ?? this.hiddenOn,
      );

  @override
  bool operator ==(Object other) =>
      other is DailyMapSettings &&
      other.isOn == isOn &&
      other.hiddenOn == hiddenOn;

  @override
  int get hashCode => Object.hash(isOn, hiddenOn);
}

/// Wo [DailyMapSettings] liegt. Lesen ist synchron, weil `bootstrap()` den
/// Gerätespeicher vor dem Start lädt.
abstract interface class DailyMapSettingsStore {
  /// Der gespeicherte Stand.
  DailyMapSettings read();

  /// Speichert [settings].
  Future<void> write(DailyMapSettings settings);
}

/// Ein flüchtiger Speicher für Tests und den Standard ohne Gerät.
final class InMemoryDailyMapSettingsStore implements DailyMapSettingsStore {
  /// Erzeugt den Speicher mit [initial].
  InMemoryDailyMapSettingsStore([
    DailyMapSettings initial = const DailyMapSettings(),
  ]) : _settings = initial;

  DailyMapSettings _settings;

  @override
  DailyMapSettings read() => _settings;

  @override
  Future<void> write(DailyMapSettings settings) async => _settings = settings;
}
