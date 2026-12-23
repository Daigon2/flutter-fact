/// Was am Gerät über die Geschichte auf der Karte liegt (P54).
///
/// Drei Schlüssel der PWA, alle je Gerät und nicht je Konto, wie dort im
/// `localStorage` (`daily-story.jsx:14-21`): der Schalter im Profil
/// (`fact_daily_balloon`), die Zahl der App-Starts (`fact_daily_sessions`)
/// und der Tag, an dem die Karte unten weggetippt wurde
/// (`fact_daily_hidden`).
library;

/// Der Stand am Gerät.
final class DailyMapSettings {
  /// Erzeugt den Stand. Ohne Eintrag ist der Ballon an.
  const DailyMapSettings({
    this.balloonOn = true,
    this.appStarts = 0,
    this.hiddenOn,
  });

  /// Der Schalter „Geschichte des Tages auf der Karte“ im Profil.
  final bool balloonOn;

  /// Wie oft die App gestartet wurde, dieser Start mitgezählt.
  final int appStarts;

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
  DailyMapSettings copyWith({
    bool? balloonOn,
    int? appStarts,
    DateTime? hiddenOn,
  }) => DailyMapSettings(
    balloonOn: balloonOn ?? this.balloonOn,
    appStarts: appStarts ?? this.appStarts,
    hiddenOn: hiddenOn ?? this.hiddenOn,
  );

  @override
  bool operator ==(Object other) =>
      other is DailyMapSettings &&
      other.balloonOn == balloonOn &&
      other.appStarts == appStarts &&
      other.hiddenOn == hiddenOn;

  @override
  int get hashCode => Object.hash(balloonOn, appStarts, hiddenOn);
}

/// Wo [DailyMapSettings] liegt. Lesen ist synchron, weil `bootstrap()` den
/// Gerätespeicher vor dem Start lädt.
abstract interface class DailyMapSettingsStore {
  /// Der gespeicherte Stand.
  DailyMapSettings read();

  /// Speichert [settings].
  Future<void> write(DailyMapSettings settings);

  /// Zählt einen App-Start, einmal je Start (`daily-story.jsx:43-46`).
  Future<void> countAppStart();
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

  @override
  Future<void> countAppStart() async =>
      _settings = _settings.copyWith(appStarts: _settings.appStarts + 1);
}

/// Wer Ballon und Karte überhaupt sieht, `dailyBalloonEligible`
/// (`daily-story.jsx:88-93`, E96 und E99 der PWA).
///
/// Nie mit Schalter aus. Ohne gesehenes Tutorial erst ab dem dritten Start.
/// Sonst ab dem zweiten Start oder sobald ein Fakt gesammelt ist.
bool dailyBalloonEligible({
  required bool balloonOn,
  required int appStarts,
  required bool tutorialShown,
  required int collectedCount,
}) {
  if (!balloonOn) {
    return false;
  }
  if (!tutorialShown && appStarts < 3) {
    return false;
  }
  return appStarts >= 2 || collectedCount > 0;
}
