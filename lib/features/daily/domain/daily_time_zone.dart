/// Die Zeitzone des Kontos für den Daily-Tag (P64).
///
/// Der Server rechnet den Tag selbst: `private.daily_context` nimmt die Zone
/// aus `app.daily_account_settings`, ohne Eintrag `Europe/Berlin`, und zieht
/// von der Ortszeit vier Stunden ab (`20261209120552_daily_content.sql:105-107`).
/// Die App rechnet den Tag deshalb nie selbst nach, sie sagt dem Server nur,
/// in welcher Zone das Gerät steht, und nimmt `server_day` aus jeder Antwort.
/// So stimmt die Grenze auch in den Nächten der Zeitumstellung, denn die
/// Regeln dafür kennt die Zonen-Datenbank des Servers.
///
/// Ausgerechnet wird hier nur, wann es sich lohnt, wieder zu fragen
/// ([dailyDayEnd]). Welcher Tag dann ist, sagt weiter der Server.
library;

/// Die Zone, in der der Server für Gäste rechnet und für jedes Konto ohne
/// eigene.
const String dailyDefaultZone = 'Europe/Berlin';

/// Um diese Stunde beginnt der nächste Daily-Tag.
const int _dayStartHour = 4;

/// Wann [serverDay] endet, also der nächste Tag beginnt.
///
/// Dart kennt nur die Zone des Handys. Steht der Server in einer anderen, geht
/// es nur für Berlin, dessen Zeitumstellung hier nachgerechnet wird; sonst
/// `null`. Das ist der Rest, bei dem ein Konto seine Zone nicht setzen konnte.
DateTime? dailyDayEnd({
  required DateTime serverDay,
  required String? serverZone,
  required String? deviceZone,
}) {
  final String zone = serverZone ?? dailyDefaultZone;
  final int year = serverDay.year;
  final int month = serverDay.month;
  final int day = serverDay.day + 1;
  if (zone == dailyDefaultZone) {
    final DateTime next = DateTime.utc(year, month, day);
    // Umgestellt wird zwischen zwei und drei Uhr, um vier gilt schon das Neue.
    final bool isSummer =
        !next.isBefore(_lastSunday(next.year, DateTime.march)) &&
        next.isBefore(_lastSunday(next.year, DateTime.october));
    return next.add(Duration(hours: _dayStartHour - (isSummer ? 2 : 1)));
  }
  return zone == deviceZone ? DateTime(year, month, day, _dayStartHour) : null;
}

DateTime _lastSunday(int year, int month) {
  final DateTime last = DateTime.utc(year, month + 1, 0);
  return last.subtract(Duration(days: last.weekday % DateTime.daysPerWeek));
}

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
