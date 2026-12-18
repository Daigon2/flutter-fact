/// Die Geschichte des Tages auf der Karte (P54): was die Karte über sie
/// wissen muss und wann Ballon und Karte unten sich zeigen.
///
/// Quelle: `daily-story.jsx:86-93` (wer den Ballon sieht), `:265-347`
/// (Ballon), `screen-map.jsx:4994-4997` (Ballon), `:5926-5942` (Karte unten),
/// Stand `e24d67d`.
///
/// Die Karte kennt das Feature `daily` nicht. Was sie braucht, steht in
/// [MapDailyInvite], und `lib/app/daily/` füllt es aus den Daily-Providern.
library;

/// Was die Karte über die Geschichte von heute weiß.
///
/// Gibt es keine Geschichte für heute, lädt der Feed noch oder ist er
/// gescheitert, gibt es gar kein [MapDailyInvite]: dann zeigt die Karte
/// weder Ballon noch Karte, statt einer halben.
final class MapDailyInvite {
  /// Erzeugt die Einladung.
  const MapDailyInvite({
    required this.headline,
    this.cityName,
    this.hidesCity = false,
    this.answered = false,
    this.allRead = false,
    this.eligible = true,
    this.hiddenToday = false,
    this.duringTour = false,
  });

  /// Der Teaser, nach dem Beantworten der Titel (`daily-story.jsx:400`).
  final String headline;

  /// Name der Stadt in der Sprache der App, `null` wenn unbekannt.
  final String? cityName;

  /// Ob die Stadt das Rätsel ist und deshalb nicht genannt wird
  /// (`dailyHidesCity`).
  final bool hidesCity;

  /// Ob die Geschichte von heute beantwortet oder gelesen ist.
  final bool answered;

  /// Ob danach auch der Feed leer ist. Dann wird der Ballon klein und still.
  final bool allRead;

  /// `dailyBalloonEligible` (`daily-story.jsx:88-93`): Schalter im Profil an
  /// und nicht mehr ganz neu.
  final bool eligible;

  /// Ob die Karte unten für heute weggetippt ist (`fact_daily_hidden`).
  final bool hiddenToday;

  /// Ob das Tutorial noch kommt oder läuft (`tourReady && !tourAllDone`).
  final bool duringTour;

  @override
  bool operator ==(Object other) =>
      other is MapDailyInvite &&
      other.headline == headline &&
      other.cityName == cityName &&
      other.hidesCity == hidesCity &&
      other.answered == answered &&
      other.allRead == allRead &&
      other.eligible == eligible &&
      other.hiddenToday == hiddenToday &&
      other.duringTour == duringTour;

  @override
  int get hashCode => Object.hash(
    headline,
    cityName,
    hidesCity,
    answered,
    allRead,
    eligible,
    hiddenToday,
    duringTour,
  );
}

/// Ab dieser Pause gilt die Rückkehr als neuer Moment (`DAILY_BREAK_MS`).
const Duration mapDailyBreak = Duration(hours: 3);

/// Um diese Stunde beginnt ein neuer Tag (`DAILY_DAY_START_H`).
const int mapDailyDayStartHour = 4;

/// Wer sich so weit vom Anfang des Moments entfernt, ist unterwegs: der
/// Ballon geht bis zur nächsten Pause (`DAILY_WALKAWAY_M`).
const double mapDailyWalkAwayMeters = 150;

/// Erst ab dieser Strecke springt der Ballon an eine neue Stelle
/// (`DAILY_ANCHOR_MOVE_M`).
const double mapDailyAnchorMoveMeters = 250;

/// Der Ballon steht so viele Meter nördlich und östlich der Figur, rund
/// 25 m schräg daneben (`daily-story.jsx:325`).
const double mapDailyAnchorOffsetMeters = 18;

/// Ab dieser Entfernung zum nächsten Fakt darf die Karte unten die
/// Geschichte zeigen (`MAP_DAILY_FAR_M`, `screen-map.jsx:1018`).
const double mapDailyFarMeters = 600;

/// Ob eine Rückkehr zur App nach [lastActive] ein neuer Moment ist
/// (`dailyCheckReturn`, `daily-story.jsx:273-277`).
///
/// Ja, wenn die App noch nie aktiv war, die Pause länger als drei Stunden
/// dauerte oder seitdem um vier Uhr ein neuer Tag begonnen hat.
bool mapDailyIsReturn({required DateTime? lastActive, required DateTime now}) {
  if (lastActive == null) {
    return true;
  }
  if (now.difference(lastActive) > mapDailyBreak) {
    return true;
  }
  return _dayOf(lastActive) != _dayOf(now);
}

DateTime _dayOf(DateTime moment) {
  final DateTime local = moment.toLocal();
  final DateTime shifted = DateTime(
    local.year,
    local.month,
    local.day,
    local.hour - mapDailyDayStartHour,
  );
  return DateTime(shifted.year, shifted.month, shifted.day);
}

/// Ob der goldene Ballon neben der Figur steht (`screen-map.jsx:4995-4996`
/// und `daily-story.jsx:345`).
///
/// [inMoment]: die App ist nach einer Pause zurück und niemand ist seitdem
/// losgelaufen.
bool showsDailyBalloon(
  MapDailyInvite? invite, {
  required bool huntActive,
  required bool inMoment,
}) =>
    invite != null &&
    invite.eligible &&
    !invite.duringTour &&
    !huntActive &&
    inMoment;

/// Ob unten auf der Karte die Geschichte des Tages statt der Fakten-Karte
/// steht (`screen-map.jsx:5934-5938`).
///
/// [tapped]: ein Ballon ist angetippt oder ein Weg festgehalten.
/// [near]: der Fakt unten ist im Sammelradius. [hasPick]: es gibt einen
/// Fakt für die Karte unten. [collapsed]: die Fakten-Karte ist zur Pille
/// eingeklappt. [pickDistance]: Meter bis zu diesem Fakt. [walking]:
/// Schritttempo oder unbekannt.
bool showsDailyCard(
  MapDailyInvite? invite, {
  required bool tapped,
  required bool near,
  required bool hasPick,
  required bool collapsed,
  required bool located,
  required double? pickDistance,
  required bool walking,
}) {
  if (invite == null || tapped || near || invite.hiddenToday) {
    return false;
  }
  if (!invite.eligible) {
    return false;
  }
  if (hasPick && (collapsed || invite.answered)) {
    return false;
  }
  return !hasPick ||
      !located ||
      (pickDistance != null && pickDistance > mapDailyFarMeters) ||
      !walking;
}
