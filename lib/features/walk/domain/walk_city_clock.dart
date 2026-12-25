/// Wann in der Stadt des Spaziergangs Mitternacht und Abend ist (P147).
///
/// Es zählt die Uhr der Stadt und nicht die des Handys: Wer aus London nach
/// München kommt, sammelt bis Mitternacht in München ein.
library;

/// Die Uhr einer Stadt.
///
/// Dart kennt nur die Zone des Handys. Für Europa reicht aber der Abstand zu
/// UTC: Alle Länder, die umstellen, tun es im selben Augenblick, um ein Uhr UTC
/// am letzten Sonntag im März und im Oktober. **Städte außerhalb Europas
/// brauchen eine andere Regel.** Heute trägt keine Stadt eine Zone.
final class WalkCityClock {
  /// Erzeugt die Uhr.
  const WalkCityClock({
    required this.standardOffset,
    required this.hasSummerTime,
  });

  /// Der Abstand zu UTC im Winter.
  final Duration standardOffset;

  /// Ob im Sommer eine Stunde dazukommt.
  final bool hasSummerTime;

  /// Wann der Ortstag von [at] begonnen hat.
  DateTime midnightBefore(DateTime at) => hourOfDay(at, 0);

  /// Die nächste Mitternacht nach [at]. Genau um Mitternacht ist es die
  /// folgende.
  DateTime midnightAfter(DateTime at) {
    final DateTime today = _localTime(at);
    return _utc(DateTime.utc(today.year, today.month, today.day + 1));
  }

  /// Wann es am Ortstag von [at] [hour] Uhr ist.
  DateTime hourOfDay(DateTime at, int hour) {
    final DateTime today = _localTime(at);
    return _utc(DateTime.utc(today.year, today.month, today.day, hour));
  }

  /// Die Ortszeit, in die Felder eines UTC-Werts geschrieben.
  DateTime _localTime(DateTime at) => at.toUtc().add(_offsetAt(at.toUtc()));

  /// Der erste Augenblick, in dem es am Ort [local] ist.
  ///
  /// Auf den Azoren trifft die Umstellung Mitternacht: Im Oktober gibt es sie
  /// zweimal, dann zählt die erste. Im März fehlt sie, dann zählt der
  /// Augenblick der Umstellung.
  DateTime _utc(DateTime local) {
    final DateTime inSummer = local.subtract(_summerOffset);
    return _offsetAt(inSummer) == _summerOffset
        ? inSummer
        : local.subtract(standardOffset);
  }

  Duration get _summerOffset => standardOffset + const Duration(hours: 1);

  Duration _offsetAt(DateTime utc) =>
      hasSummerTime &&
          !utc.isBefore(_changeIn(utc.year, DateTime.march)) &&
          utc.isBefore(_changeIn(utc.year, DateTime.october))
      ? _summerOffset
      : standardOffset;

  static DateTime _changeIn(int year, int month) {
    final DateTime last = DateTime.utc(year, month + 1, 0, 1);
    return last.subtract(Duration(days: last.weekday % DateTime.daysPerWeek));
  }
}
