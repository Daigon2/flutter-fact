/// Die Zeitzone des Kontos für den Daily-Tag (P64).
///
/// Der Server rechnet den Tag selbst: `private.daily_context` nimmt die Zone
/// aus `app.daily_account_settings`, ohne Eintrag `Europe/Berlin`, und zieht
/// von der Ortszeit vier Stunden ab (`20261209120552_daily_content.sql:105-107`).
/// Die App rechnet den Tag deshalb nie selbst nach, sie sagt dem Server nur,
/// in welcher Zone das Gerät steht, und nimmt `server_day` aus jeder Antwort.
/// So stimmt die Grenze auch in den Nächten der Zeitumstellung, denn die
/// Regeln dafür kennt die Zonen-Datenbank des Servers.
library;

/// Die Zone, die `set_daily_timezone` bekommen soll, oder `null`, wenn nichts
/// zu tun ist.
///
/// Nur ein Name, den der Server annimmt (`daily_valid_timezone`, `:87-89`):
/// mit Schrägstrich oder `UTC`, nicht aus `posix/` oder `right/`. Eine
/// Abkürzung wie `CET` oder `GMT+01:00` lehnt er ab, ein Aufruf damit wäre
/// sicher vergeblich.
String? dailyZoneToSet({
  required String? deviceZone,
  required String? serverZone,
}) {
  final String? zone = deviceZone;
  if (zone == null || zone == serverZone || !_looksValid(zone)) {
    return null;
  }
  return zone;
}

bool _looksValid(String zone) =>
    RegExp(r'^[A-Za-z0-9_+\-/]+$').hasMatch(zone) &&
    (zone == 'UTC' || zone.contains('/')) &&
    !zone.startsWith('posix/') &&
    !zone.startsWith('right/');

/// Welche Fassung der Zone der Server für ein Konto zuletzt bestätigt hat.
///
/// `set_daily_timezone` will die erwartete Fassung, keine Funktion liefert
/// sie zum Lesen (D26). Gemerkt wird sie am Gerät je Konto und beim Abmelden
/// gelöscht.
abstract interface class DailyZoneVersionStore {
  /// Die gemerkte Fassung für [account], `null` ohne.
  int? read(String account);

  /// Merkt [version] für [account].
  Future<void> write(String account, int version);
}

/// Ein Speicher im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryDailyZoneVersionStore implements DailyZoneVersionStore {
  final Map<String, int> _versions = <String, int>{};

  @override
  int? read(String account) => _versions[account];

  @override
  Future<void> write(String account, int version) async {
    _versions[account] = version;
  }
}
