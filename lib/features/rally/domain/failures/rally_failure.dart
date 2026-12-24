import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Warum ein Aufruf der Runde nicht durchging (`nv1-rallye-faelle.md` 1.9).
///
/// Der Adapter übersetzt die Codes des Servers, kein Widget sieht einen. Hinter
/// jedem Fall steht die Meldung, an der er ihn erkennt.
sealed class RallyFailure implements Exception {
  const RallyFailure();

  @override
  String toString() => '$runtimeType';
}

/// `P0002 round not found`. Falscher Code, beendet, abgesagt, blockiert oder
/// nicht dabei: Der Server verrät nicht, welcher Fall es ist.
final class RoundNotFound extends RallyFailure {
  /// Erzeugt den Fehler.
  const RoundNotFound();
}

/// `54000 round full`.
final class RoundFull extends RallyFailure {
  /// Mehr als [most] passen nicht hinein.
  const RoundFull([this.most = RoundRules.maxPeople]);

  /// Wie viele Plätze es gibt.
  final int most;
}

/// `55000 round half over`. Neue kommen nicht mehr dazu.
final class RoundHalfOver extends RallyFailure {
  /// Erzeugt den Fehler.
  const RoundHalfOver();
}

/// `55000 already in a round`.
final class AlreadyInRound extends RallyFailure {
  /// Mit der eigenen [round].
  const AlreadyInRound(this.round);

  /// Die Runde, in der die Person steckt. Wer wechseln will, verlässt sie mit
  /// `LeaveRound`.
  final RoundId round;
}

/// `42501 removed from round`. Diese Person kommt nicht zurück.
final class RemovedFromRound extends RallyFailure {
  /// Erzeugt den Fehler.
  const RemovedFromRound();
}

/// `42501 registered account required`.
final class AccountRequired extends RallyFailure {
  /// Erzeugt den Fehler.
  const AccountRequired();
}

/// `42501 lead required`.
final class LeadRequired extends RallyFailure {
  /// Erzeugt den Fehler.
  const LeadRequired();
}

/// `22023 name not allowed`.
final class NameNotAllowed extends RallyFailure {
  /// Erzeugt den Fehler.
  const NameNotAllowed();
}

/// `55000 team empty`. Für so viele Teams sind zu wenige da.
final class TeamEmpty extends RallyFailure {
  /// Es fehlen [missing] Personen oder Teamhandys.
  const TeamEmpty(this.missing, {this.teams = const <int>[]});

  /// Wie viele fehlen.
  final int missing;

  /// Welche Teams leer stehen, nur in einer geplanten Runde.
  final List<int> teams;
}

/// `22023 station not eligible`. Ohne diese Fassungen neu bauen.
final class StationsNotEligible extends RallyFailure {
  /// Mit den abgelehnten [puzzleVersionIds].
  const StationsNotEligible(this.puzzleVersionIds);

  /// Was nicht geht.
  final List<String> puzzleVersionIds;

  @override
  String toString() => 'StationsNotEligible($puzzleVersionIds)';
}

/// `55000 not the current station`. Stand neu zeichnen.
final class NotTheCurrentStation extends RallyFailure {
  /// Erzeugt den Fehler.
  const NotTheCurrentStation();
}

/// `22023 answer does not fit`. Etwa ein Wort, wo eine Zahl hingehört. Kostet
/// keinen Versuch.
final class AnswerDoesNotFit extends RallyFailure {
  /// Erzeugt den Fehler.
  const AnswerDoesNotFit();
}

/// `P0002 no hint`.
final class HintNotAvailable extends RallyFailure {
  /// Erzeugt den Fehler.
  const HintNotAvailable();
}

/// `55000 move not possible`. Die Person hat schon geantwortet, oder ihr Team
/// stünde leer.
final class MoveNotPossible extends RallyFailure {
  /// Erzeugt den Fehler.
  const MoveNotPossible();
}

/// `55000 round is over`.
final class RoundOver extends RallyFailure {
  /// Erzeugt den Fehler.
  const RoundOver();
}

/// `55000 round not started`.
final class NotStarted extends RallyFailure {
  /// Erzeugt den Fehler.
  const NotStarted();
}

/// `55000 round already running`.
final class AlreadyRunning extends RallyFailure {
  /// Erzeugt den Fehler.
  const AlreadyRunning();
}

/// `54000`: zu viele falsche Codes, neue Runden oder Meldungen.
final class TooManyAttempts extends RallyFailure {
  /// Wieder möglich ab [until].
  const TooManyAttempts(this.until);

  /// Ab wann es weitergeht, in Serverzeit.
  final DateTime until;
}

/// `P0002 plan not found`. Gelöscht, nie da gewesen oder von jemand anderem:
/// Der Server verrät nicht, welcher Fall es ist.
final class PlanNotFound extends RallyFailure {
  /// Erzeugt den Fehler.
  const PlanNotFound();
}

/// `40001 plan version conflict`. Ein anderes Gerät hat inzwischen gespeichert.
/// Nichts ist überschrieben; `RallyPlans.read` liefert die andere Fassung.
final class PlanConflict extends RallyFailure {
  /// Erzeugt den Fehler.
  const PlanConflict();
}

/// `54000 plan limit`. Erst einen Plan löschen.
final class PlanLimit extends RallyFailure {
  /// Erzeugt den Fehler.
  const PlanLimit();
}

/// `22023 plan not playable`. Aus diesem Plan lässt sich keine Runde machen.
final class PlanHasErrors extends RallyFailure {
  /// Mit den Meldungen [issues], nur Fehler.
  const PlanHasErrors(this.issues);

  /// Was fehlt, je Station.
  final List<PlanIssue> issues;
}

/// `54000 open round limit`. Erst eine Verabredung absagen.
final class RoundLimit extends RallyFailure {
  /// Erzeugt den Fehler.
  const RoundLimit();
}

/// `22023 appointment in the past`. In der Stadt ist der Termin schon vorbei. Das
/// Handy kann das anders sehen, wenn es weit weg ist oder seine Uhr falsch geht.
final class AppointmentPast extends RallyFailure {
  /// Erzeugt den Fehler.
  const AppointmentPast();
}

/// `22023 not on guest list`. Der Name fehlt oder ist vergeben, welches von
/// beiden verrät der Server nicht. Zählt wie ein falscher Code.
final class NotOnGuestList extends RallyFailure {
  /// Erzeugt den Fehler.
  const NotOnGuestList();
}

/// `55000 team taken`. Für dieses Team spielt schon ein anderes Handy.
final class TeamTaken extends RallyFailure {
  /// Erzeugt den Fehler.
  const TeamTaken({this.isSilent = false});

  /// Meldet sich das andere nicht mehr? Dann darf dieses übernehmen
  /// (`ChooseTeam.takeOver`).
  final bool isSilent;
}

/// `54000 lead limit`. Mehr Leitungen gibt es nicht.
final class LeadLimit extends RallyFailure {
  /// Erzeugt den Fehler.
  const LeadLimit();
}

/// `42501 lead needs account`. Wer leiten soll, spielt ohne Konto.
final class LeadNeedsAccount extends RallyFailure {
  /// Erzeugt den Fehler.
  const LeadNeedsAccount();
}

/// `55000 result is final`. Punkte ändern sich nach dem Ende nicht mehr.
final class ResultIsFinal extends RallyFailure {
  /// Erzeugt den Fehler.
  const ResultIsFinal();
}

/// `54000 entry limit`. So viele Nachrichten oder Korrekturen nimmt eine Runde
/// nicht an.
final class EntryLimit extends RallyFailure {
  /// Erzeugt den Fehler.
  const EntryLimit();
}

/// `22023 text not allowed`. Die Nachricht oder der Grund enthält ein Wort,
/// das hier nicht geht.
final class TextNotAllowed extends RallyFailure {
  /// Erzeugt den Fehler.
  const TextNotAllowed();
}

/// `22023 operation_id payload conflict`. Ein Programmfehler der App.
final class OperationConflict extends RallyFailure {
  /// Erzeugt den Fehler.
  const OperationConflict();
}

/// Jedes andere `22023`: Die App hat etwas geschickt, das ihre Oberfläche nicht
/// anbietet, etwa drei Teams. Ein Programmfehler, wird gemeldet.
final class RoundRequestRejected extends RallyFailure {
  /// Aus dem Grund [what].
  const RoundRequestRejected(this.what);

  /// Was nicht passte, nur für die Diagnose.
  final String what;

  @override
  String toString() => 'RoundRequestRejected($what)';
}

/// `0A000 client too old`, oder eine Antwort, die diese App nicht versteht.
final class RallyUpdateRequired extends RallyFailure {
  /// Erzeugt den Fehler.
  const RallyUpdateRequired();
}

/// Kein Netz. **Ob der Server gebucht hat, ist offen**, die Wiederholung trägt
/// deshalb dieselbe Vorgangskennung.
final class RallyOffline extends RallyFailure {
  /// Erzeugt den Fehler.
  const RallyOffline();
}

/// Der Server ist da und antwortet nicht brauchbar, etwa bei einer Wartung.
/// Sonst wie [RallyOffline].
final class RallyUnavailable extends RallyFailure {
  /// Erzeugt den Fehler.
  const RallyUnavailable();
}

/// `55000 rally disabled`. Der Betreiber hat die Rallye ausgeschaltet. Von
/// selbst wieder zu fragen bringt nichts, erst ein Tipp oder das nächste Öffnen
/// der App (E-497). Sonst wie [RallyUnavailable].
final class RallySwitchedOff extends RallyUnavailable {
  /// Erzeugt den Fehler.
  const RallySwitchedOff();
}
