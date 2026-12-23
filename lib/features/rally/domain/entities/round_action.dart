/// Alles, was jemand in einer Runde tun kann.
library;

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
  const StartRound();

  @override
  Object get _content => ();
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

/// Jemanden ins andere Team setzen, solange er noch nicht geantwortet hat.
final class MoveMember extends RoundAction {
  /// Erzeugt die Aktion.
  const MoveMember(this.member, this.team);

  /// Wen.
  final MemberId member;

  /// Wohin.
  final int team;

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

/// Beenden, nur nach dem Start. Führt zum Ergebnis.
final class EndRound extends RoundAction {
  /// Erzeugt die Aktion.
  const EndRound();

  @override
  Object get _content => ();
}
