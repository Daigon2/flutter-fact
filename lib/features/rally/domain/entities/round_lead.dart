/// Die geplante Runde unterwegs (R17, `nv1-rallye.md` 6.11): was die
/// Spielleitung sieht und was sie den Teams mitteilt.
library;

import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Die fertigen Sätze der Leitung (J243). Jedes Handy zeigt sie in seiner
/// eigenen Sprache.
enum LeadPhrase {
  /// „Kommt jetzt bitte zum Ziel“.
  toFinish,

  /// „Der Treffpunkt hat sich geändert, ruft mich an“.
  meetingPointMoved,

  /// „Macht ruhig Pause, die Zeit reicht“.
  takeBreak,

  /// „Bitte beeilt euch ein bisschen“.
  hurryUp,
}

/// Etwas, das die Leitung getan hat und das jemand noch nicht gelesen hat.
///
/// Der Server hält sie bereit, bis die Person sie wegtippt. Eine App, die
/// solange zu war, zeigt sie also beim nächsten Öffnen.
sealed class RoundNews {
  const RoundNews({required this.no, required this.at, required this.by});

  /// Zählt ab 1 hoch, für die ganze Runde. `ReadNews` nennt sie.
  final int no;

  /// Wann, in Serverzeit.
  final DateTime at;

  /// Welche Leitung.
  final MemberId by;
}

/// Eine Nachricht an alle. Entweder [phrase] oder [text].
final class LeadMessage extends RoundNews {
  /// Erzeugt sie.
  const LeadMessage({
    required super.no,
    required super.at,
    required super.by,
    this.phrase,
    this.text,
  });

  /// Ein fertiger Satz. Beide leer: Ein Satz, den diese App noch nicht kennt.
  final LeadPhrase? phrase;

  /// Eigene Worte, höchstens [PlanRules.maxMessage] Zeichen.
  final String? text;
}

/// Es gibt mehr Zeit, Schluss ist jetzt um [endsAt].
final class TimeExtended extends RoundNews {
  /// Erzeugt es.
  const TimeExtended({
    required super.no,
    required super.at,
    required super.by,
    required this.endsAt,
  });

  /// Das neue Ende in Serverzeit.
  final DateTime endsAt;
}

/// Eine Station ist zu und zählt für niemanden.
final class StationWasClosed extends RoundNews {
  /// Erzeugt es.
  const StationWasClosed({
    required super.no,
    required super.at,
    required super.by,
    required this.station,
    required this.place,
  });

  /// Ihre Nummer.
  final int station;

  /// Ihr Ort.
  final String place;
}

/// Ein Team hat Punkte bekommen oder verloren. Unterwegs erfährt es nur dieses
/// Team, alle anderen lesen es in der Auswertung.
final class PointsAdjusted extends RoundNews {
  /// Erzeugt es.
  const PointsAdjusted({
    required super.no,
    required super.at,
    required super.by,
    required this.team,
    required this.adjustment,
  });

  /// Welches.
  final int team;

  /// Wie viele und warum.
  final PointsAdjustment adjustment;
}

/// Ein Team spielt außer Wertung oder wieder in ihr. Unterwegs erfährt es nur
/// dieses Team.
final class ScoringChanged extends RoundNews {
  /// Erzeugt es.
  const ScoringChanged({
    required super.no,
    required super.at,
    required super.by,
    required this.team,
    required this.isExcluded,
  });

  /// Welches.
  final int team;

  /// Ab jetzt außer Wertung?
  final bool isExcluded;
}

/// Ein Eintrag der Leitung. Er bleibt stehen, zurücknehmen heißt gegenbuchen.
final class PointsAdjustment {
  /// Erzeugt ihn.
  const PointsAdjustment(this.points, this.reason);

  /// Gegeben oder, negativ, abgezogen.
  final int points;

  /// Warum. Das lesen alle in der Auswertung.
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is PointsAdjustment &&
      other.points == points &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(points, reason);

  @override
  String toString() => 'PointsAdjustment($points, $reason)';
}

/// Was nur eine Leitung sieht, solange die Rallye läuft.
///
/// Fortschritt und Lebenszeichen, keine Punkte und keine Antworten: Die gibt es
/// für alle zusammen im Finale (J245). Ein Standort kommt nirgends vor.
final class LeadSight {
  /// Erzeugt es.
  const LeadSight({
    required this.audience,
    required this.stations,
    required this.teams,
    this.message,
    this.extensions = 0,
  });

  /// Für wen die Rallye ist, für die Schätzung der Restzeit.
  final RallyAudience audience;

  /// Alle Stationen in der Reihenfolge des Plans.
  final List<LeadStation> stations;

  /// Alle Teams nach Nummer.
  final List<LeadTeam> teams;

  /// Die letzte Nachricht.
  final SentMessage? message;

  /// Wie oft schon verlängert wurde.
  final int extensions;

  /// Das Team Nummer [no].
  LeadTeam? team(int no) =>
      teams.where((LeadTeam team) => team.no == no).firstOrNull;

  /// Die Station Nummer [no].
  LeadStation? station(int no) =>
      stations.where((LeadStation station) => station.no == no).firstOrNull;

  /// Wäre die Rallye zu Ende, wenn [station] zugeht? Dann hat danach kein Team
  /// mehr etwas zu tun.
  bool wouldEnd(int station) =>
      teams.any((LeadTeam team) => team.open.isNotEmpty) &&
      teams.every(
        (LeadTeam team) => team.open.every((int each) => each == station),
      );
}

/// Eine Station für die Leitung.
final class LeadStation {
  /// Erzeugt sie.
  const LeadStation({
    required this.no,
    required this.place,
    required this.point,
    required this.isClosed,
  });

  /// Ihre Nummer.
  final int no;

  /// Ihr Ort.
  final String place;

  /// Wo sie liegt.
  final RoundPoint point;

  /// Ist sie zu?
  final bool isClosed;
}

/// Ein Team für die Leitung. Wie weit es ist, steht bei `RoundTeam`.
final class LeadTeam {
  /// Erzeugt es.
  const LeadTeam({
    required this.no,
    required this.open,
    this.lastSeen,
    this.isExcluded = false,
    this.adjustments = const <PointsAdjustment>[],
  });

  /// Seine Nummer.
  final int no;

  /// Was es noch vor sich hat, das Nächste zuerst.
  final List<int> open;

  /// Wann sich zuletzt eins seiner Handys gemeldet hat. Leer ohne Handy.
  final DateTime? lastSeen;

  /// Spielt es außer Wertung?
  final bool isExcluded;

  /// Was die Leitung ihm gegeben oder abgezogen hat.
  final List<PointsAdjustment> adjustments;

  /// Hat man um [now] schon so lange nichts gehört, dass die Leitung es wissen
  /// sollte? Wer fertig ist, darf das Handy weglegen.
  bool isSilentAt(DateTime now) =>
      open.isNotEmpty &&
      lastSeen != null &&
      now.difference(lastSeen!) >= PlanRules.teamSilence;
}

/// Eine Nachricht und welche Teams sie gelesen haben.
final class SentMessage {
  /// Erzeugt sie.
  const SentMessage(this.message, this.readBy);

  /// Die Nachricht.
  final LeadMessage message;

  /// Die Nummern der Teams.
  final Set<int> readBy;
}
