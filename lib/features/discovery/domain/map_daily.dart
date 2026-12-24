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

import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';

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
    this.duringTutorial = false,
    this.day,
    this.pictureAsset,
    this.gradientStart = 0xFF3B2A1E,
    this.gradientEnd = 0xFF8A6A4A,
  });

  /// Das Stadtbild im Bundle für die Karte unten, `null` ohne Bild oder
  /// solange die Stadt nicht verraten ist (P123).
  final String? pictureAsset;

  /// Der Verlauf hinter dem Bild, ARGB. Vorgabe ist der braune für eine
  /// Stadt, die noch nicht verraten ist (`DAILY_MYSTERY_GRAD`).
  final int gradientStart;

  /// Das Ende des Verlaufs, ARGB.
  final int gradientEnd;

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
  final bool duringTutorial;

  /// Der Daily-Tag des Servers, an dem die Geschichte gilt. Danach richtet
  /// sich, ob die Blase „Heute“ heute schon kam (P56).
  final DateTime? day;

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
      other.duringTutorial == duringTutorial &&
      other.day == day &&
      other.pictureAsset == pictureAsset &&
      other.gradientStart == gradientStart &&
      other.gradientEnd == gradientEnd;

  @override
  int get hashCode => Object.hash(
    headline,
    cityName,
    hidesCity,
    answered,
    allRead,
    eligible,
    hiddenToday,
    duringTutorial,
    day,
    pictureAsset,
    gradientStart,
    gradientEnd,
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

/// So lange wartet die Karte unten auf Standort und Fakten, bevor statt des
/// nächsten Fakts die Geschichte des Tages kommt (E-546).
///
/// Draußen reicht das für die erste Ortung meistens. Drinnen kommt oft gar
/// keine, und dort lesen die Leute die Geschichte.
const Duration mapDailySearchPatience = Duration(seconds: 4);

/// Erst wer so weit gegangen ist, kommt an einem Fakt an und braucht die Karte
/// unten dafür (E-546). Dieselben 35 m, bis zu denen eine Ortung zählt: was
/// darunter liegt, kann die Ungenauigkeit sein.
const double mapDailyArrivalMeters = 35;

/// Der Ballon steht so viele Meter nördlich und östlich der Figur, rund
/// 25 m schräg daneben (`daily-story.jsx:325`).
const double mapDailyAnchorOffsetMeters = 18;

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

/// Ob eine offene Jagd den Ballon verdrängt (P121, E-632).
///
/// [startedAt] ist ihr Beginn, [momentAt] der Augenblick, in dem die App
/// zuletzt nach einer Pause zurückkam, `null` ohne Pause seit dem Start. Eine
/// Jagd von vor der Pause ruht: wer sie abends offen lässt, sah am Morgen sonst
/// keine Geschichte des Tages. Spielt er weiter, geht der Ballon wie immer nach
/// 150 m.
bool mapDailyHuntHides({
  required DateTime? startedAt,
  required DateTime? momentAt,
}) => startedAt != null && (momentAt == null || !startedAt.isBefore(momentAt));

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
    !invite.duringTutorial &&
    !huntActive &&
    inMoment;

/// Was der Ballon über sich sagt (P56, `daily-story.jsx:350-360`).
enum MapDailyBubble {
  /// „Jeden Morgen schwebt hier eine neue Geschichte. Tipp drauf!“, einmal
  /// je Gerät, 6,5 s.
  intro(Duration(milliseconds: 6500)),

  /// „Heute: {Stadt}“, einmal je Tag der Geschichte, 3,5 s.
  today(Duration(milliseconds: 3500));

  const MapDailyBubble(this.shownFor);

  /// So lange steht die Blase.
  final Duration shownFor;
}

/// So lange nach dem Erscheinen des Ballons spricht er (`daily-story.jsx:355`).
const Duration mapDailyBubbleDelay = Duration(milliseconds: 1200);

/// Welche Blase der stehende Ballon zeigt, oder `null`.
///
/// Nach dem Beantworten keine. Beim allerersten Mal die Erklärung, danach
/// einmal am Tag „Heute“. Fragt die Geschichte nach der Stadt, heißt sie
/// dort „Rätselstadt“; ist kein Name bekannt, schweigt er. Die PWA zeigte
/// dann die Kennung der Stadt (`dailyCityName`, `daily-story.jsx:111-115`).
///
/// Der Tag ist [MapDailyInvite.day], ohne ihn der Tag am Gerät ab vier Uhr
/// zu [now].
MapDailyBubble? mapDailyBubbleFor(
  MapDailyInvite invite, {
  required MapDailySpeech said,
  required DateTime now,
}) {
  if (invite.answered) {
    return null;
  }
  if (!said.introSeen) {
    return MapDailyBubble.intro;
  }
  if (!invite.hidesCity && invite.cityName == null) {
    return null;
  }
  final DateTime? last = said.saidOn;
  final DateTime today = mapDailyBubbleDay(invite, now: now);
  final bool saidToday =
      last != null &&
      last.year == today.year &&
      last.month == today.month &&
      last.day == today.day;
  return saidToday ? null : MapDailyBubble.today;
}

/// Der Tag, unter dem eine Blase gemerkt wird: [MapDailyInvite.day] oder
/// der Tag am Gerät ab vier Uhr.
DateTime mapDailyBubbleDay(MapDailyInvite invite, {required DateTime now}) {
  final DateTime? server = invite.day;
  if (server != null) {
    return DateTime.utc(server.year, server.month, server.day);
  }
  final DateTime device = _dayOf(now);
  return DateTime.utc(device.year, device.month, device.day);
}

/// Ob unten auf der Karte die Geschichte des Tages steht, dort, wo sonst der
/// nächste Fakt steht.
///
/// Nur, wenn es keinen gibt ([hasPick]). Die PWA zeigte sie auch weit draußen
/// und ohne Schritttempo (`screen-map.jsx:5934-5938`), aber nur bei
/// aufgeklappter Karte. Die startet eingeklappt, also kam man dorthin allein
/// mit einem Tipp auf die Pille des nächsten Fakts und bekam eine andere
/// Geschichte, als die Pille nannte (P121, E-511).
///
/// [searching]: Standort oder Fakten sind noch unterwegs. Dann weiß die App
/// noch nicht, ob es einen nächsten Fakt gibt, und eine Karte stünde nur kurz
/// da (E-513). Nach [mapDailySearchPatience] gilt das nicht mehr. [tapped]: ein Ballon ist angetippt oder ein Weg festgehalten.
/// [near]: der Fakt unten ist im Sammelradius.
bool showsDailyCard(
  MapDailyInvite? invite, {
  required bool tapped,
  required bool near,
  required bool hasPick,
  required bool searching,
}) =>
    invite != null &&
    invite.eligible &&
    !invite.hiddenToday &&
    !tapped &&
    !near &&
    !hasPick &&
    !searching;

/// Ob die Geschichte des Tages unten stehen bleibt, obwohl inzwischen ein
/// nächster Fakt da ist (E-546).
///
/// Sonst zöge eine späte Ortung sie unter dem Finger weg. Weichen muss sie
/// erst, wenn der Mensch den Platz braucht: er tippt einen Ballon an
/// ([tapped]), kommt an einem Fakt an ([near]) oder läuft los.
/// [movedInMeters] zählt ab der ersten Ortung, seit sie steht.
bool keepsDailyCard(
  MapDailyInvite? invite, {
  required bool tapped,
  required bool near,
  required double movedInMeters,
}) =>
    invite != null &&
    invite.eligible &&
    !invite.hiddenToday &&
    !tapped &&
    movedInMeters <= mapDailyWalkAwayMeters &&
    !(near && movedInMeters > mapDailyArrivalMeters);
