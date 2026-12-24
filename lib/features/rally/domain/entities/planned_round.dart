/// Was eine geplante Runde mehr hat als eine aus dem Schnellstart: Termin,
/// Handys, Einteilung und Gästeliste (`nv1-rallye.md` 6.10).
library;

import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';

/// Wer ein Handy braucht (J241).
enum RoundNaming {
  /// Eins je Team. Die Handys haben keine Namen, die Gäste stehen nur auf der
  /// Liste der Spielleitung.
  teams,

  /// Jede Person spielt mit ihrem eigenen und unter ihrem Namen.
  people,
}

/// Wie die Leute in ihre Teams kommen.
enum TeamAssignment {
  /// Das Los entscheidet.
  draw,

  /// Jede Person sucht sich eins aus. Nur mit eigenen Handys.
  choose,

  /// Die Spielleitung teilt ein.
  fixed,
}

/// Ein Termin, wie er in der Stadt auf Kalender und Uhr steht.
///
/// Er wird nie in UTC umgerechnet. So rutscht nichts über Mitternacht, und eine
/// Zeitumstellung ändert nichts (E-399).
final class RoundAppointment implements Comparable<RoundAppointment> {
  /// Am [day], von dem nur Jahr, Monat und Tag zählen. Ohne [minuteOfDay]
  /// steht die Uhrzeit noch nicht fest.
  RoundAppointment(DateTime day, {this.minuteOfDay})
    : assert(
        minuteOfDay == null || minuteOfDay >= 0 && minuteOfDay < 24 * 60,
        'Ein Tag hat 1440 Minuten',
      ),
      day = DateTime.utc(day.year, day.month, day.day);

  /// Der Kalendertag, als Mitternacht in UTC, nur zum Rechnen.
  final DateTime day;

  /// Minuten seit Mitternacht auf der Uhr der Stadt.
  final int? minuteOfDay;

  /// Die Stunde, wenn es eine gibt.
  int? get hour => minuteOfDay == null ? null : minuteOfDay! ~/ 60;

  /// Die Minute dazu.
  int? get minute => minuteOfDay == null ? null : minuteOfDay! % 60;

  /// Wie viele Tage es bis dahin sind, wenn in der Stadt [today] ist. Negativ:
  /// vorbei.
  int daysFrom(DateTime today) =>
      day.difference(RoundAppointment(today).day).inDays;

  /// Ist er vorbei, wenn die Uhr der Stadt [cityTime] zeigt? Eine Uhrzeit,
  /// sobald sie schlägt, ein Tag ohne Uhrzeit erst am nächsten.
  bool isPast(DateTime cityTime) {
    final int days = daysFrom(cityTime);
    final int? minute = minuteOfDay;
    return days < 0 ||
        days == 0 &&
            minute != null &&
            minute <= cityTime.hour * 60 + cityTime.minute;
  }

  /// Der frühere zuerst. Ohne Uhrzeit steht er hinter denen am selben Tag.
  @override
  int compareTo(RoundAppointment other) {
    final int byDay = day.compareTo(other.day);
    return byDay != 0
        ? byDay
        : (minuteOfDay ?? 24 * 60).compareTo(other.minuteOfDay ?? 24 * 60);
  }

  @override
  bool operator ==(Object other) =>
      other is RoundAppointment &&
      other.day == day &&
      other.minuteOfDay == minuteOfDay;

  @override
  int get hashCode => Object.hash(day, minuteOfDay);

  @override
  String toString() =>
      'RoundAppointment(${day.year}-${day.month}-${day.day}, $minuteOfDay)';
}

/// Was die Spielleitung bis zum Start ändern kann. Tempo und „erst vor Ort
/// öffnen“ nimmt die Runde aus dem Plan.
final class RoundSettings {
  /// Erzeugt Einstellungen.
  const RoundSettings({
    required this.title,
    required this.teamCount,
    this.appointment,
    this.limit,
    this.naming = RoundNaming.teams,
    this.assignment = TeamAssignment.draw,
    this.onlyGuests = false,
  });

  /// Wie die Rallye heißt.
  final String title;

  /// Wie viele Teams.
  final int teamCount;

  /// Wann, `null` heißt: steht noch nicht fest.
  final RoundAppointment? appointment;

  /// Das Zeitlimit, `null` heißt ohne.
  final Duration? limit;

  /// Wer ein Handy braucht.
  final RoundNaming naming;

  /// Wie die Teams entstehen.
  final TeamAssignment assignment;

  /// Kommt nur herein, wer auf der Gästeliste steht? Nur mit eigenen Handys.
  final bool onlyGuests;

  /// Dieselben mit anderem Termin. `null` nimmt ihn weg.
  RoundSettings at(RoundAppointment? appointment) => RoundSettings(
    title: title,
    teamCount: teamCount,
    appointment: appointment,
    limit: limit,
    naming: naming,
    assignment: assignment,
    onlyGuests: onlyGuests,
  );

  /// Dieselben, wo nicht anders angegeben.
  RoundSettings copyWith({
    String? title,
    int? teamCount,
    RoundNaming? naming,
    TeamAssignment? assignment,
    bool? onlyGuests,
  }) => RoundSettings(
    title: title ?? this.title,
    teamCount: teamCount ?? this.teamCount,
    appointment: appointment,
    limit: limit,
    naming: naming ?? this.naming,
    assignment: assignment ?? this.assignment,
    onlyGuests: onlyGuests ?? this.onlyGuests,
  );

  Object get _content =>
      (title, teamCount, appointment, limit, naming, assignment, onlyGuests);

  @override
  bool operator ==(Object other) =>
      other is RoundSettings && other._content == _content;

  @override
  int get hashCode => _content.hashCode;

  @override
  String toString() => 'RoundSettings$_content';
}

/// Ein Name auf der Gästeliste.
final class RoundGuest {
  /// Erzeugt den Eintrag.
  const RoundGuest(
    this.name, {
    this.team,
    this.isThere = true,
    this.hasJoined = false,
  });

  /// Vorname oder Spitzname, mehr nie.
  final String name;

  /// Sein Team, ab 1. `null`: noch keins.
  final int? team;

  /// Ist er am Treffpunkt? Bei einem Handy je Team, bis die Spielleitung ihn
  /// streicht, sonst sobald er selbst dabei ist.
  final bool isThere;

  /// Ist jemand mit diesem Namen beigetreten?
  final bool hasJoined;

  @override
  String toString() => 'RoundGuest($name, $team, $isThere, $hasJoined)';
}

/// Der geplante Teil eines Stands, wie **eine** Person ihn sehen darf.
final class PlannedRound {
  /// Erzeugt ihn.
  const PlannedRound({
    required this.settings,
    required this.place,
    required this.cityOffset,
    this.guests = const <RoundGuest>[],
    this.canChooseTeam = false,
    this.leadPlays = false,
    this.hidesNames = false,
    this.news = const <RoundNews>[],
    this.lead,
    this.reveal,
    this.summary = const <StationSummary>[],
    this.opensOnSite = true,
    this.plan,
  });

  /// Die Einstellungen.
  final RoundSettings settings;

  /// Öffnet sich eine Frage erst mit der Ankunft? Sonst darf das Team die
  /// nächste von überall beantworten.
  final bool opensOnSite;

  /// Aus welchem Plan sie entstand. Nur bei der Person, der er gehört: Ihr
  /// Planer sagt damit, dass die Verabredung ihre Fragen behält.
  final PlanId? plan;

  /// Wie der Treffpunkt heißt. Leer, wenn der Plan keinen Namen hat.
  final String place;

  /// So weit ist die Uhr der Stadt vor UTC.
  final Duration cityOffset;

  /// Die Gästeliste. Ganz sieht sie nur die Spielleitung. Ein Teamhandy sieht
  /// die Namen seines Teams, außer bei Kindern und Schulklassen (J293). Alle
  /// anderen sehen nichts.
  final List<RoundGuest> guests;

  /// Darf sich dieses Handy jetzt ein Team aussuchen? Bei einem Handy je Team
  /// erst, wenn die Namen verteilt sind, falls es welche gibt.
  final bool canChooseTeam;

  /// Bekommt die Spielleitung beim Start ein Team? Nur mit eigenen Handys, bei
  /// einem Handy je Team wählt sie sich eins oder keins.
  final bool leadPlays;

  /// Sieht nur die Leitung die Namen? So ist es bei Kindern und Klassen (J293).
  final bool hidesNames;

  /// Was die Leitung getan hat und diese Person noch nicht gelesen hat, das
  /// Älteste zuerst. Leer, sobald sie beendet ist, in der Auflösung nur noch,
  /// was sich an Punkten und Wertung geändert hat.
  final List<RoundNews> news;

  /// Der Blick der Leitung, solange gespielt oder aufgelöst wird, sonst leer.
  final LeadSight? lead;

  /// Der Schritt der Auflösung, nur solange sie läuft.
  final RoundReveal? reveal;

  /// Wie jede Station für alle ausging, in der Reihenfolge des Plans. Nur in
  /// einer beendeten Runde.
  final List<StationSummary> summary;

  /// Wer ein Handy braucht.
  RoundNaming get naming => settings.naming;

  /// Ein Handy je Team?
  bool get isTeamPhones => settings.naming == RoundNaming.teams;

  /// Was die Uhr der Stadt zeigt, wenn es auf dem Server [now] ist.
  DateTime cityTimeAt(DateTime now) => now.toUtc().add(cityOffset);

  /// Der Kalendertag dazu.
  DateTime todayAt(DateTime now) => RoundAppointment(cityTimeAt(now)).day;

  /// Wer von der Liste in [team] ist.
  List<RoundGuest> guestsOf(int? team) => <RoundGuest>[
    for (final RoundGuest guest in guests)
      if (guest.team == team) guest,
  ];
}

/// Was man vor dem Beitritt über eine geplante Runde weiß.
final class PlannedPreview {
  /// Erzeugt es.
  const PlannedPreview({
    required this.title,
    required this.place,
    required this.naming,
    required this.cityOffset,
    this.appointment,
  });

  /// Der Titel.
  final String title;

  /// Der Name des Treffpunkts, leer ohne einen.
  final String place;

  /// Tritt man mit einem Namen bei oder als Handy eines Teams?
  final RoundNaming naming;

  /// Siehe [PlannedRound.cityOffset].
  final Duration cityOffset;

  /// Der Termin.
  final RoundAppointment? appointment;
}

/// So viele Teams passen zu [people] Leuten, etwa vier in einem.
int teamsFor(int people) =>
    (people / 4).round().clamp(PlanRules.minTeams, PlanRules.maxTeams);
