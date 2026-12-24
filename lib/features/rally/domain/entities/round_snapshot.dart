/// Der Stand einer Runde, wie **eine** Person ihn sehen darf.
///
/// Der Server rechnet Punkte, Plätze und Coins, die App zeigt sie nur. Was man
/// nicht sehen darf, hat hier kein Feld: keine Lösung, keine Position, keine
/// Antwort eines anderen Teams.
library;

import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Wo eine Runde steht. Zurück geht es nie.
enum RoundState {
  /// Der Warteraum.
  open,

  /// Das Spiel läuft.
  running,

  /// Gespielt ist, die Leitung löst auf. Nur geplant, siehe `RoundReveal`.
  revealing,

  /// Gespielt, das Ergebnis steht.
  finished,

  /// Nie gestartet.
  cancelled,
}

/// Warum eine Runde zu ist.
enum RoundClosing {
  /// Jedes Team mit Leuten ist fertig.
  everyoneFinished,

  /// Die Zeit ist um.
  timeUp,

  /// Der Gastgeber hat sie beendet.
  endedByLead,

  /// Die letzte Person ist gegangen.
  everyoneLeft,

  /// Der Gastgeber hat sie abgesagt.
  cancelledByLead,

  /// Der Warteraum ist verfallen.
  expired,
}

/// Der Stand einer Runde.
final class RoundSnapshot {
  /// Erzeugt einen Stand.
  const RoundSnapshot({
    required this.id,
    required this.version,
    required this.serverNow,
    required this.state,
    required this.cityId,
    required this.startPoint,
    required this.limit,
    required this.teamCount,
    required this.stationCount,
    required this.createdAt,
    required this.members,
    this.code,
    this.startedAt,
    this.endsAt,
    this.closedAt,
    this.closedBecause,
    this.teams = const <RoundTeam>[],
    this.stations = const <RoundStation>[],
    this.ranking = const <RoundRank>[],
    this.reward,
    this.planned,
  });

  /// Die Runde.
  final RoundId id;

  /// Zählt jede sichtbare Änderung.
  final int version;

  /// Die Uhr des Servers beim Lesen. Restzeiten gehen durch `RoundClock`.
  final DateTime serverNow;

  /// Wo die Runde steht.
  final RoundState state;

  /// Zum Weitersagen. Leer, sobald das Spiel vorbei ist: dann ist der Code tot.
  final RoundCode? code;

  /// Die Stadt.
  final CityId cityId;

  /// Wo es losgeht.
  final RoundPoint startPoint;

  /// Die Spieldauer, `null` ohne Zeitlimit. Das gibt es nur geplant.
  final Duration? limit;

  /// Ein Team oder zwei, geplant bis zu acht.
  final int teamCount;

  /// Wie viele Stationen es gibt, auch bevor man sie sieht. Geschlossene
  /// zählen nicht.
  final int stationCount;

  /// Wann der Warteraum aufging.
  final DateTime createdAt;

  /// Wann gestartet wurde.
  final DateTime? startedAt;

  /// Wann die Zeit um ist.
  final DateTime? endsAt;

  /// Wann die Runde zuging, bei Fristen die fällige Zeit.
  final DateTime? closedAt;

  /// Warum sie zu ist. In einer Auflösung schon, warum das Spiel vorbei ist.
  final RoundClosing? closedBecause;

  /// Alle, die je dabei waren, nach Beitritt. Für Listen [present] nehmen.
  final List<RoundMember> members;

  /// Der Fortschritt der Teams, erst nach dem Start.
  final List<RoundTeam> teams;

  /// Die Stationen des eigenen Teams in seiner Reihenfolge, erst nach dem
  /// Start.
  final List<RoundStation> stations;

  /// Die Rangliste, bester zuerst. Nur in einer beendeten Runde.
  final List<RoundRank> ranking;

  /// Der Bonus. Nur in einer beendeten Runde.
  final RoundReward? reward;

  /// Der geplante Teil, `null` beim Schnellstart.
  final PlannedRound? planned;

  /// Steht die Person hier nur im Kalender? Eine geplante Runde ist erst dann
  /// ihre laufende, wenn sie gestartet ist und die Person ein Team hat.
  /// Vorher darf sie nebenher alles andere spielen.
  bool get isAppointment =>
      planned != null &&
      switch (state) {
        RoundState.open => true,
        RoundState.running || RoundState.revealing => me.team == null,
        RoundState.finished || RoundState.cancelled => false,
      };

  /// Ist die Person gerade in dieser Runde und in keiner anderen?
  bool get isActive =>
      !isAppointment &&
      switch (state) {
        RoundState.open || RoundState.running || RoundState.revealing => true,
        RoundState.finished || RoundState.cancelled => false,
      };

  /// Für welches Team dieses Handy spielt oder spielen soll, und wer sonst.
  RoundMember? phoneOf(int team) {
    for (final RoundMember member in present) {
      if (member.team == team) {
        return member;
      }
    }
    return null;
  }

  /// Die Person an diesem Handy.
  RoundMember get me => members.firstWhere((RoundMember m) => m.isMe);

  /// Wer gerade dabei ist.
  List<RoundMember> get present => <RoundMember>[
    for (final RoundMember member in members)
      if (member.isPresent) member,
  ];

  /// Das eigene Team. Leer vor dem Start im Schnellstart, und geplant, solange
  /// jemand keins hat, etwa eine Leitung, die nicht mitspielt.
  int? get myTeam => me.team;

  /// Die Stationen, die zählen, in der Reihenfolge des Teams. Was die Leitung
  /// geschlossen hat, zählt nirgends mit.
  List<RoundStation> get countingStations => <RoundStation>[
    for (final RoundStation station in stations)
      if (station.state != StationState.closed) station,
  ];

  /// Die erste nicht erledigte Station, oder `null`, wenn es keine gibt.
  RoundStation? get currentStation {
    for (final RoundStation station in stations) {
      if (!station.state.isSettled) {
        return station;
      }
    }
    return null;
  }

  /// Die Person zu [id], etwa für „Lea war schneller“.
  RoundMember? memberOf(MemberId? id) {
    for (final RoundMember member in members) {
      if (member.id == id) {
        return member;
      }
    }
    return null;
  }

  /// Darf die Person an diesem Handy starten und die Zahl der Teams ändern?
  ///
  /// Der Gastgeber immer, alle anderen, wenn es keinen gibt oder er sich
  /// [RoundRules.leadSilence] lang nicht gemeldet hat. [now] ist Serverzeit.
  /// Eine Verabredung startet nur die Leitung: Die hat FACT vorher tagelang zu,
  /// und sonst ginge es am Abend davor los (J294).
  bool mayStart(DateTime now) =>
      state == RoundState.open &&
      (me.isLead ||
          planned == null &&
              !present.any(
                (RoundMember m) =>
                    m.isLead &&
                    now.difference(m.lastSeen) < RoundRules.leadSilence,
              ));

  /// Darf die Person an diesem Handy in der Auflösung weiterblättern?
  ///
  /// Jede Leitung, und alle anderen, wenn sich seit
  /// [PlanRules.revealSilence] keine mehr gemeldet hat: Das Finale soll nie an
  /// einem leeren Akku hängen. Liegt alles offen, darf jede Person
  /// abschließen (J318). [now] ist Serverzeit.
  bool mayReveal(DateTime now) =>
      state == RoundState.revealing &&
      (me.isLead ||
          (planned?.reveal?.isComplete ?? false) ||
          !present.any(
            (RoundMember m) =>
                m.isLead &&
                now.difference(m.lastSeen) < PlanRules.revealSilence,
          ));

  /// Wann der Server das nächste Mal von selbst etwas ändert. Wer die Runde
  /// zeigt, liest eine Sekunde danach neu.
  DateTime? get dueAt => switch (state) {
    RoundState.open =>
      planned == null ? createdAt.add(RoundRules.waitingRoomLife) : null,
    RoundState.running =>
      endsAt?.add(RoundRules.overtime) ?? startedAt?.add(PlanRules.longestRun),
    RoundState.revealing => startedAt?.add(PlanRules.longestRun),
    RoundState.finished || RoundState.cancelled => null,
  };

  /// Soll dieser Stand den gezeigten [other] ersetzen? Ein älterer, der später
  /// ankommt, nicht. Bei gleicher Fassung zählt die spätere Uhrzeit: nur dann
  /// stimmen die Lebenszeichen.
  bool replaces(RoundSnapshot? other) =>
      other == null ||
      other.id != id ||
      version > other.version ||
      (version == other.version && !serverNow.isBefore(other.serverNow));

  @override
  String toString() => 'RoundSnapshot($id, $version, ${state.name})';
}

/// Eine Person in der Runde.
final class RoundMember {
  /// Erzeugt eine Person.
  const RoundMember({
    required this.id,
    required this.name,
    required this.team,
    required this.isLead,
    required this.isMe,
    required this.isPresent,
    required this.lastSeen,
    this.isThere = true,
    bool? isHost,
  }) : isHost = isHost ?? isLead;

  /// Ihre Kennung in dieser Runde.
  final MemberId id;

  /// Ihr Name. Leer heißt „Mitspieler“: das Konto ist gelöscht, oder der
  /// Gastgeber hat die Person entfernt. Bei einem Handy je Team hat niemand
  /// einen.
  final String? name;

  /// Ihr Team, ab 1. In einer Verabredung das vorgesehene.
  final int? team;

  /// Darf sie die Runde leiten?
  final bool isLead;

  /// Ist sie die erste Leitung? Sie hat die Runde angelegt oder geerbt, und
  /// niemand setzt sie ab. Im Schnellstart gibt es nur sie.
  final bool isHost;

  /// Ist es die Person an diesem Handy?
  final bool isMe;

  /// Ist sie noch dabei?
  final bool isPresent;

  /// Ihr letztes Lebenszeichen in Serverzeit.
  final DateTime lastSeen;

  /// Bekommt sie beim Start ein Team? In einer Verabredung, wer in den letzten
  /// Stunden geöffnet hat und nicht woanders spielt, oder wen die Leitung von
  /// Hand abgehakt hat.
  final bool isThere;
}

/// Wie weit ein Team ist. Mehr erfährt das andere nicht.
final class RoundTeam {
  /// Erzeugt den Fortschritt.
  const RoundTeam({
    required this.no,
    required this.done,
    required this.total,
    required this.points,
  });

  /// Die Nummer, ab 1.
  final int no;

  /// Erledigte Stationen, ohne geschlossene.
  final int done;

  /// Alle Stationen, ohne geschlossene.
  final int total;

  /// Punkte aus Stationen und Korrekturen, ohne Tempo. In einer geplanten Runde
  /// bis zum Ende nur beim eigenen Team, sonst leer, auch für die Leitung
  /// (J245).
  final int? points;

  /// Hat das Team alles erledigt?
  bool get isFinished => done >= total;
}

/// Wo ein Team an einer Station steht.
enum StationState {
  /// Noch nicht angekommen.
  ahead,

  /// Angekommen, die Frage ist offen.
  open,

  /// Einmal falsch, ein Versuch bleibt.
  secondTry,

  /// Richtig beantwortet.
  right,

  /// Falsch beantwortet.
  wrong,

  /// Eine Schätzung ist abgegeben. Wie gut sie war, zeigt erst das Finale.
  guessed,

  /// Dort gewesen, an einer Station ohne Frage.
  visited,

  /// Ausgelassen.
  skipped,

  /// Von der Leitung geschlossen. Zählt für niemanden, auch wenn das Team sie
  /// schon beantwortet hatte.
  closed;

  /// Ist sie für dieses Team erledigt?
  bool get isSettled => switch (this) {
    ahead || open || secondTry => false,
    right || wrong || guessed || visited || skipped || closed => true,
  };
}

/// Eine Station des eigenen Teams.
final class RoundStation {
  /// Erzeugt eine Station.
  const RoundStation({
    required this.no,
    required this.place,
    required this.point,
    required this.state,
    this.factId,
    this.question,
    this.answers = const <TeamAnswer>[],
    this.points = 0,
    this.explanation,
    this.text = '',
    this.note,
    this.writtenIn,
  });

  /// Ihre Nummer in der Runde, für alle Teams dieselbe. Aktionen nennen sie.
  /// Die Reihenfolge steht in [RoundSnapshot.stations].
  final int no;

  /// Der Ort. Die Überschrift des Fakts verriete oft schon die Antwort.
  final String place;

  /// Wo sie liegt.
  final RoundPoint point;

  /// Wo das Team hier steht.
  final StationState state;

  /// Der Fakt an diesem Ort. Leer an einem Punkt, den die Leitung gesetzt hat.
  final int? factId;

  /// Die Frage, `null` an einer Station ohne.
  final RoundQuestion? question;

  /// Was die Leitung zu dieser Station geschrieben hat, oft leer. Es ist schon
  /// vor der Ankunft da, damit es auch ohne Netz erscheint. Gezeigt wird es
  /// erst dort.
  final String text;

  /// Ihre Nachricht für danach. Kommt erst, wenn die Station erledigt ist
  /// (T114).
  final String? note;

  /// Die Sprache der Texte, die die Leitung für diese Station geschrieben hat,
  /// `null` ohne welche. FACT übersetzt sie nicht (T111).
  final String? writtenIn;

  /// Was das Team geantwortet hat, je Versuch eine.
  final List<TeamAnswer> answers;

  /// Was die Station eingebracht hat, eine Schätzung erst nach dem Finale.
  final int points;

  /// Die Erklärung, nur nach einer richtigen Antwort (E-440).
  final String? explanation;

  /// Steht hier etwas, das die Leitung geschrieben hat? Nur das kann man melden.
  bool get hasOwnTexts => writtenIn != null;
}

/// Die Frage einer Station, ohne Lösung.
final class RoundQuestion {
  /// Erzeugt eine Frage.
  const RoundQuestion({
    required this.text,
    required this.hasHint,
    this.type,
    this.choices = const <RoundChoice>[],
    this.hint,
    this.isEstimate = false,
    this.isOwn = false,
  });

  /// Die Aufgabe.
  final String text;

  /// Hat sie die Leitung geschrieben? Dann bringt sie Punkte, aber keine Coins.
  final bool isOwn;

  /// Eine Schätzfrage: ein Tipp, kein Hinweis, aufgelöst wird im Finale.
  final bool isEstimate;

  /// Der rohe Typ des Rätsels, etwa `kompass`. Er bestimmt das Eingabefeld.
  final String? type;

  /// Der Typ einer eigenen Frage, auf die eine Zahl gehört.
  static const String numberType = 'zahl';

  /// Will sie eine Zahl, die stimmen muss?
  bool get isNumber => isOwn && type == numberType;

  /// Die vorgegebenen Antworten, sonst leer.
  final List<RoundChoice> choices;

  /// Gibt es einen Hinweis?
  final bool hasHint;

  /// Der Hinweis, sobald ihn jemand im Team genommen hat.
  final String? hint;
}

/// Eine vorgegebene Antwort.
final class RoundChoice {
  /// Erzeugt eine Antwort.
  const RoundChoice({required this.id, required this.label});

  /// Was an den Server geht. In jeder Sprache gleich.
  final String id;

  /// Was man liest.
  final String label;
}

/// Eine Antwort des eigenen Teams.
final class TeamAnswer {
  /// Erzeugt eine Antwort.
  const TeamAnswer({
    required this.attempt,
    required this.value,
    required this.by,
    required this.isRight,
  });

  /// Der Versuch, 1 oder 2.
  final int attempt;

  /// Die Eingabe, bei einer Auswahl die Kennung der Antwort.
  final String value;

  /// Wer sie gab.
  final MemberId by;

  /// Stimmte sie? Bei einer Schätzung leer: Da gibt es kein Richtig.
  final bool? isRight;
}

/// Eine Zeile der Rangliste.
final class RoundRank {
  /// Erzeugt eine Zeile.
  const RoundRank({
    required this.team,
    required this.points,
    this.rank,
    this.speedRefused,
    this.isExcluded = false,
    this.adjustments = const <PointsAdjustment>[],
  });

  /// Das Team.
  final int team;

  /// Woraus sich die Punkte zusammensetzen.
  final RankPoints points;

  /// Der Platz, zwei Teams können sich einen teilen. Leer, wenn es nur ein
  /// Team gibt, und außer Wertung.
  final int? rank;

  /// Hat die Leitung es aus der Wertung genommen? Dann steht es am Schluss.
  final bool isExcluded;

  /// Was die Leitung gegeben und abgezogen hat, mit Grund. Das lesen alle.
  final List<PointsAdjustment> adjustments;

  /// Warum es keinen Tempo-Bonus gab. Leer mit Bonus, wenn es nur ein Team
  /// gibt und wenn der Server einen Grund nennt, den diese App nicht kennt.
  final SpeedRefusal? speedRefused;
}

/// Warum ein Team keinen Tempo-Bonus bekam. Der Server prüft in dieser
/// Reihenfolge und nennt den ersten Grund.
enum SpeedRefusal {
  /// Nicht alle Stationen erledigt.
  notFinished,

  /// Mehr als eine ausgelassen.
  skipped,

  /// Mehr als die Hälfte der Ankünfte war nur gemeldet.
  tooManyReported,

  /// Schneller, als man zu Fuß geht.
  tooFast,
}

/// Die Punkte einer Zeile in Teilen. Schätzungen und Korrekturen gibt es erst
/// in der geplanten Rallye.
final class RankPoints {
  /// Erzeugt die Teile.
  const RankPoints({
    required this.answers,
    this.speed = 0,
    this.estimates = 0,
    this.adjustment = 0,
  });

  /// Aus beantworteten Stationen.
  final int answers;

  /// Der Tempo-Bonus.
  final int speed;

  /// Aus Schätzfragen.
  final int estimates;

  /// Von der Leitung gegeben oder abgezogen.
  final int adjustment;

  /// Alles zusammen, nie unter 0. Erst zählen, dann enden: Sonst stimmte eine
  /// Rücknahme nicht (S29).
  int get total => math.max(0, answers + speed + estimates + adjustment);
}

/// Was die Runde dieser Person bringt. Den Betrag nennt der Server.
sealed class RoundReward {
  const RoundReward();
}

/// Wartet auf den Abruf mit `ClaimReward`.
final class RewardWaiting extends RoundReward {
  /// Mit dem Betrag [coins].
  const RewardWaiting(this.coins);

  /// So viele Coins.
  final int coins;
}

/// Ist gebucht.
final class RewardPaid extends RoundReward {
  /// Mit dem Betrag [coins].
  const RewardPaid(this.coins);

  /// So viele Coins.
  final int coins;
}

/// Gibt es nicht, und warum.
final class RewardRefused extends RoundReward {
  /// Aus dem Grund [reason].
  const RewardRefused(this.reason);

  /// Der erste Grund in der Reihenfolge von [RewardRefusal].
  final RewardRefusal reason;
}

/// Warum es keine Coins gibt (`nv1-rallye-faelle.md` 1.6 und 2.7). Der Server
/// prüft in dieser Reihenfolge und nennt den ersten Grund.
enum RewardRefusal {
  /// Ohne Konto gespielt.
  guest,

  /// Geleitet und nicht mitgespielt. Nur geplant.
  notPlaying,

  /// Vor dem Ende gegangen.
  left,

  /// Am Ende war niemand sonst mehr dabei.
  alone,

  /// Die Fragen ließen sich überall öffnen, es musste also niemand hin. Nur
  /// geplant.
  placesOpen,

  /// Das Team hat zu wenige FACT-Rätsel beantwortet.
  tooFewStations,

  /// Mehr als die Hälfte der Ankünfte war nur gemeldet.
  tooManyReported,

  /// Kam erst dazu, als das Team die Hälfte geschafft hatte.
  joinedLate,

  /// Heute gab es den Bonus schon.
  alreadyToday,
}
