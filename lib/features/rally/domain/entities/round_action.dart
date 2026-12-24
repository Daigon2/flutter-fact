/// Alles, was jemand in einer Runde tun kann.
library;

import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Woher das Team weiß, dass es da ist.
enum ArrivalKind {
  /// Die Ortung hat es bestätigt.
  located,

  /// Jemand hat „Wir sind da“ getippt.
  reported,
}

/// Eine Aktion. Zwei gleiche sind gleich: Daran erkennt man, ob eine
/// Vorgangskennung zum zweiten Mal mit demselben Inhalt kommt.
sealed class RoundAction {
  const RoundAction();

  /// Der Inhalt, als Record vergleichbar.
  Object get _content;

  /// Zählt sie jedes Mal neu, wenn sie ankommt? Nach einer verlorenen Antwort
  /// braucht sie dann unbedingt dieselbe Vorgangskennung (T132).
  bool get addsUp => false;

  @override
  bool operator ==(Object other) =>
      other is RoundAction &&
      other.runtimeType == runtimeType &&
      other._content == _content;

  @override
  int get hashCode => Object.hash(runtimeType, _content);

  @override
  String toString() => '$runtimeType$_content';
}

/// Losgehen.
final class StartRound extends RoundAction {
  /// Erzeugt die Aktion.
  const StartRound({this.withoutEmpty = false});

  /// Lässt Teams weg, für die niemand da ist, statt [TeamEmpty] zu melden. Nur
  /// in einer geplanten Runde, und zwei müssen bleiben.
  final bool withoutEmpty;

  @override
  Object get _content => (withoutEmpty,);
}

/// Eine Aktion an einer Station.
sealed class StationAction extends RoundAction {
  const StationAction(this.station);

  /// Die Nummer der Station.
  final int station;
}

/// Wir sind an [station]. Öffnet die Frage.
///
/// Ist die Station davor noch offen, ist sie damit erledigt: Der zweite Versuch
/// verfällt, eine unbeantwortete Frage gilt als ausgelassen. Sonst hinge ein
/// Team ohne Empfang für den Rest der Runde fest (E-461).
final class ReportArrival extends StationAction {
  /// Erzeugt die Aktion.
  const ReportArrival(super.station, this.kind);

  /// Geortet oder gemeldet.
  final ArrivalKind kind;

  @override
  Object get _content => (station, kind);
}

/// Den Hinweis aufdecken. Kostet das Team ein Viertel der Punkte.
final class TakeHint extends StationAction {
  /// Erzeugt die Aktion.
  const TakeHint(super.station);

  @override
  Object get _content => (station,);
}

/// Für das Team antworten.
final class AnswerStation extends StationAction {
  /// Erzeugt die Aktion.
  const AnswerStation(
    super.station, {
    required this.attempt,
    required this.languageCode,
    required this.answer,
  });

  /// Der Versuch, den die Person vor sich sieht, 1 oder 2. Ohne ihn verbrauchte
  /// die langsamere von zwei gleichzeitigen Antworten den zweiten.
  final int attempt;

  /// Die Sprache, in der die Frage dastand. „1.5“ ist auf Deutsch etwas
  /// anderes als auf Englisch.
  final String languageCode;

  /// Die Eingabe, bei einer Auswahl die Kennung der Antwort.
  final String answer;

  @override
  Object get _content => (station, attempt, languageCode, answer);
}

/// Auslassen, oder auf den zweiten Versuch verzichten. Schließt wie
/// [ReportArrival] die Station davor.
final class SkipStation extends StationAction {
  /// Erzeugt die Aktion.
  const SkipStation(super.station);

  @override
  Object get _content => (station,);
}

/// Gehen. Mit dem Code kommt man bis zum Ende zurück.
final class LeaveRound extends RoundAction {
  /// Erzeugt die Aktion.
  const LeaveRound();

  @override
  Object get _content => ();
}

/// Das Ergebnis für diese Person schließen, auf allen ihren Handys.
final class DismissResult extends RoundAction {
  /// Erzeugt die Aktion.
  const DismissResult();

  @override
  Object get _content => ();
}

/// Den Bonus abrufen. Zahlt höchstens einmal, egal wie oft man fragt.
final class ClaimReward extends RoundAction {
  /// Erzeugt die Aktion.
  const ClaimReward();

  @override
  Object get _content => ();
}

/// Den Namen einer Person melden.
final class ReportMember extends RoundAction {
  /// Erzeugt die Aktion.
  const ReportMember(this.member, this.reason);

  /// Wen.
  final MemberId member;

  /// Der Grund, wie ihn das Melden (P84) an den Server schickt, etwa
  /// `offensive`. Die Liste gehört `moderation`, die Komposition reicht den
  /// Wert durch.
  final String reason;

  @override
  Object get _content => (member, reason);
}

/// Melden, was die Leitung an [station] geschrieben hat. Darf jede Person, auch
/// ein Gast, sobald sie es sehen kann.
///
/// Kein [StationAction]: Es ändert nichts am Spiel und wartet nicht in der
/// Reihe.
final class ReportStation extends RoundAction {
  /// Erzeugt die Aktion.
  const ReportStation(this.station, this.reason);

  /// Die Nummer der Station.
  final int station;

  /// Der Grund, wie bei [ReportMember].
  final String reason;

  @override
  Object get _content => (station, reason);
}

/// Ein Team oder zwei. Darf, wer starten darf.
final class SetTeamCount extends RoundAction {
  /// Erzeugt die Aktion.
  const SetTeamCount(this.count);

  /// 1 oder 2.
  final int count;

  @override
  Object get _content => (count,);
}

/// Jemanden entfernen. Diese Person kommt nicht zurück.
final class RemoveMember extends RoundAction {
  /// Erzeugt die Aktion.
  const RemoveMember(this.member);

  /// Wen.
  final MemberId member;

  @override
  Object get _content => (member,);
}

/// Jemanden ins andere Team setzen, solange er noch nicht geantwortet hat. In
/// einer geplanten Runde geht das auch vor dem Start.
final class MoveMember extends RoundAction {
  /// Erzeugt die Aktion.
  const MoveMember(this.member, this.team);

  /// Wen.
  final MemberId member;

  /// Wohin. `null` nimmt das Team weg: vor dem Start, oder um ein Teamhandy zu
  /// trennen, damit ein anderes übernehmen kann.
  final int? team;

  @override
  Object get _content => (member, team);
}

/// Ein neuer Code, der alte ist sofort tot.
final class RenewCode extends RoundAction {
  /// Erzeugt die Aktion.
  const RenewCode();

  @override
  Object get _content => ();
}

/// Absagen, nur vor dem Start.
final class CancelRound extends RoundAction {
  /// Erzeugt die Aktion.
  const CancelRound();

  @override
  Object get _content => ();
}

/// Etwas, das es nur in einer geplanten Runde gibt (Stufe 2).
sealed class PlannedAction extends RoundAction {
  const PlannedAction();
}

/// „Ich bin da“, beim Öffnen einer Verabredung. Läuft die Runde schon, gibt es
/// damit ein Team, außer bei einem Handy je Team: Das wählt man.
final class EnterRound extends PlannedAction {
  /// Erzeugt die Aktion.
  const EnterRound();

  @override
  Object get _content => ();
}

/// Das eigene Team wählen oder mit `null` wieder freigeben.
final class ChooseTeam extends PlannedAction {
  /// Erzeugt die Aktion.
  const ChooseTeam(this.team, {this.takeOver = false});

  /// Welches.
  final int? team;

  /// Übernimmt das Team von einem Handy, das sich nicht mehr meldet.
  final bool takeOver;

  @override
  Object get _content => (team, takeOver);
}

/// Die Einstellungen ändern, nur vor dem Start.
final class ChangeSettings extends PlannedAction {
  /// Erzeugt die Aktion.
  const ChangeSettings(this.settings);

  /// Alle, auch die unveränderten.
  final RoundSettings settings;

  @override
  Object get _content => (settings,);
}

/// Die Gästeliste ersetzen. Wer auf der alten schon stand, behält sein Team.
final class SetGuests extends PlannedAction {
  /// Erzeugt die Aktion.
  const SetGuests(this.names);

  /// Die Namen, keiner doppelt.
  final List<String> names;

  // Eine Liste im Record vergliche nur, ob es dieselbe ist.
  @override
  Object get _content => (names.join('\n'),);
}

/// Einen Namen der Liste als da oder fehlend abhaken. Nur bei einem Handy je
/// Team, sonst siehe [MarkMember].
final class MarkGuest extends PlannedAction {
  /// Erzeugt die Aktion.
  const MarkGuest(this.name, {required this.isThere});

  /// Wen.
  final String name;

  /// Da?
  final bool isThere;

  @override
  Object get _content => (name, isThere);
}

/// Einen Namen der Liste in ein Team setzen, mit `null` in keins.
final class PlaceGuest extends PlannedAction {
  /// Erzeugt die Aktion.
  const PlaceGuest(this.name, this.team);

  /// Wen.
  final String name;

  /// Wohin.
  final int? team;

  @override
  Object get _content => (name, team);
}

/// Jemanden mit eigenem Handy als da oder fehlend setzen. Öffnet die Person die
/// Runde danach, ist sie wieder da.
final class MarkMember extends PlannedAction {
  /// Erzeugt die Aktion.
  const MarkMember(this.member, {required this.isThere});

  /// Wen.
  final MemberId member;

  /// Da?
  final bool isThere;

  @override
  Object get _content => (member, isThere);
}

/// Alle, die da sind, neu auf die Teams verteilen.
final class DrawTeams extends PlannedAction {
  /// Erzeugt die Aktion.
  const DrawTeams();

  @override
  Object get _content => ();
}

/// Ob die Spielleitung beim Start ein Team bekommt. Nur mit eigenen Handys.
final class SetLeadPlays extends PlannedAction {
  /// Erzeugt die Aktion.
  const SetLeadPlays({required this.plays});

  /// Spielt sie mit?
  final bool plays;

  @override
  Object get _content => (plays,);
}

/// Alles bis [no] gelesen. Danach steht es an diesem Handy nicht mehr da, und
/// die Leitung sieht, dass eine Nachricht das Team erreicht hat.
final class ReadNews extends PlannedAction {
  /// Erzeugt die Aktion.
  const ReadNews(this.no);

  /// Die Nummer der jüngsten gelesenen Neuigkeit.
  final int no;

  @override
  Object get _content => (no,);
}

/// Der nächste Schritt der Auflösung. Zurück geht es nicht.
///
/// Sie nennt den Schritt, den die Person vor sich hat: Drücken zwei zugleich
/// oder ging eine Antwort verloren, geht es trotzdem nur einen weiter. Ist die
/// Leitung lange still, darf es jede Person, siehe `RoundSnapshot.mayReveal`.
final class RevealNext extends PlannedAction {
  /// Erzeugt die Aktion.
  const RevealNext(this.from);

  /// `RoundReveal.step`, wie er gerade dasteht.
  final int from;

  @override
  Object get _content => (from,);
}

/// Etwas, das nur eine Leitung darf (R17). Ohne Netz geht es nicht, es wartet
/// auch nie in einer Reihe: Niemand soll glauben, eine Nachricht sei da.
sealed class LeadAction extends PlannedAction {
  const LeadAction();
}

/// Eine Nachricht an alle Teams. Antworten kann niemand (J243).
final class SendMessage extends LeadAction {
  /// Ein fertiger Satz.
  const SendMessage.phrase(LeadPhrase this.phrase) : text = null;

  /// Eigene Worte.
  const SendMessage.text(String this.text) : phrase = null;

  /// Der fertige Satz.
  final LeadPhrase? phrase;

  /// Die eigenen Worte.
  final String? text;

  @override
  bool get addsUp => true;

  @override
  Object get _content => (phrase, text);
}

/// Mehr Zeit für alle, jedes Mal `PlanRules.extension`.
///
/// Sie nennt, die wievielte Verlängerung sie meint: Drücken zwei Leitungen
/// zugleich, gibt es trotzdem nur eine.
final class ExtendTime extends LeadAction {
  /// Erzeugt die Aktion.
  const ExtendTime(this.number);

  /// Die wievielte, ab 1.
  final int number;

  @override
  Object get _content => (number,);
}

/// Eine Station für alle schließen. Auch erreichte Punkte fallen weg, und
/// zurück geht es nicht.
final class CloseStation extends LeadAction {
  /// Erzeugt die Aktion.
  const CloseStation(this.station);

  /// Ihre Nummer.
  final int station;

  @override
  Object get _content => (station,);
}

/// Einem Team Punkte geben oder abziehen. Zweimal gesendet zählt zweimal, außer
/// mit derselben Vorgangskennung.
final class AdjustPoints extends LeadAction {
  /// Erzeugt die Aktion.
  const AdjustPoints(this.team, this.adjustment);

  /// Welchem.
  final int team;

  /// Wie viele und warum.
  final PointsAdjustment adjustment;

  @override
  bool get addsUp => true;

  @override
  Object get _content => (team, adjustment);
}

/// Ein Team aus der Wertung nehmen oder zurückholen. Spielen darf es weiter,
/// und an seinen Coins ändert sich nichts.
final class SetExcluded extends LeadAction {
  /// Erzeugt die Aktion.
  const SetExcluded(this.team, {required this.isExcluded});

  /// Welches.
  final int team;

  /// Außer Wertung?
  final bool isExcluded;

  @override
  Object get _content => (team, isExcluded);
}

/// Das Spiel für alle beenden und auflösen. Was danach noch ankommt, ist zu
/// spät.
final class StartReveal extends LeadAction {
  /// Erzeugt die Aktion.
  const StartReveal();

  @override
  Object get _content => ();
}

/// Jemanden mit in die Leitung nehmen, auch schon vor dem Start (J244).
final class AppointLead extends LeadAction {
  /// Erzeugt die Aktion.
  const AppointLead(this.member);

  /// Wen. Braucht ein Konto.
  final MemberId member;

  @override
  Object get _content => (member,);
}

/// Jemanden aus der Leitung nehmen, auch sich selbst. Wer die Runde angelegt
/// hat, bleibt.
final class DismissLead extends LeadAction {
  /// Erzeugt die Aktion.
  const DismissLead(this.member);

  /// Wen.
  final MemberId member;

  @override
  Object get _content => (member,);
}

/// Eine beendete Runde sofort und für alle löschen, statt nach 30 Tagen.
/// Offene Coins bucht der Server vorher.
final class EraseRound extends LeadAction {
  /// Erzeugt die Aktion.
  const EraseRound();

  @override
  Object get _content => ();
}

/// Beenden, nur nach dem Start. Führt zum Ergebnis. Eine geplante Runde beendet
/// man erst in ihrer Auflösung, siehe [StartReveal].
final class EndRound extends RoundAction {
  /// Erzeugt die Aktion.
  const EndRound();

  @override
  Object get _content => ();
}
