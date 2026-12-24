/// Die Geschichte des Tages auf der Karte (P54): was die Karte über sie
/// wissen muss und wann Kreis und Karte unten sich zeigen.
///
/// Quelle der Karte unten: `screen-map.jsx:5926-5942`, Stand `e24d67d`. Der
/// Kreis ist neu (P134, `docs/rebuild/p134-tageskreis.md`).
///
/// Die Karte kennt das Feature `daily` nicht. Was sie braucht, steht in
/// [MapDailyInvite], und `lib/app/daily/` füllt es aus den Daily-Providern.
library;

import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';

/// Was die Karte über die Geschichte von heute weiß.
///
/// Gibt es keine Geschichte für heute, lädt der Feed noch oder ist er
/// gescheitert, gibt es gar kein [MapDailyInvite]: dann zeigt die Karte
/// weder Kreis noch Karte, statt einer halben.
final class MapDailyInvite {
  /// Erzeugt die Einladung.
  const MapDailyInvite({
    required this.headline,
    this.cityName,
    this.hidesCity = false,
    this.answered = false,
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

  /// Ob der Schalter im Profil an ist.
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
    eligible,
    hiddenToday,
    duringTutorial,
    day,
    pictureAsset,
    gradientStart,
    gradientEnd,
  );
}

/// Um diese Stunde beginnt ein neuer Tag (`DAILY_DAY_START_H`).
const int mapDailyDayStartHour = 4;

/// Wer so weit geht, ist unterwegs und braucht den Platz der Karte unten
/// (`DAILY_WALKAWAY_M`).
const double mapDailyWalkAwayMeters = 150;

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

/// Ob der goldene Kreis auf der Karte steht. Während eines Rundgangs baut die
/// Karte ihn gar nicht erst.
bool showsDailyCircle(MapDailyInvite invite, {required bool huntActive}) =>
    invite.eligible && !invite.duringTutorial && !huntActive;

/// Was der Kreis über sich sagt (P56, `daily-story.jsx:350-360`).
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

/// So lange nach seinem Erscheinen spricht er (`daily-story.jsx:355`).
const Duration mapDailyBubbleDelay = Duration(milliseconds: 1200);

/// Welche Blase der stehende Kreis zeigt, oder `null`.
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
