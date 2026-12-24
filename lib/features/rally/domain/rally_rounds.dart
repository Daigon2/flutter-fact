/// Der Weg zu den Runden auf dem Server.
library;

import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Runden finden, spielen und zusehen.
///
/// * Jede Methode wirft nur [RallyFailure], [watch] meldet ihn im Stream.
/// * Wer hier „ich“ ist und welche Sprache er liest, weiß der Adapter. Bei
///   einem Wechsel von Konto oder Sprache baut die Komposition einen neuen.
/// * Eine Vorgangskennung (`newOperationId`) gehört zu einem Tipp der Person.
///   Kommt keine Antwort, geht dieselbe Aktion mit derselben Kennung noch
///   einmal hinaus. Der Server führt sie höchstens einmal aus.
abstract interface class RallyRounds {
  /// Was hinter einem Code steckt, vor dem Beitritt.
  ///
  /// Lehnt ab, was auch [join] ablehnte, außer am Namen und an einer vollen
  /// Runde. Falsche Codes zählen für beide zusammen.
  Future<RoundPreview> preview(RoundCode code);

  /// Legt eine Runde an und tritt ihr als Gastgeber bei.
  Future<RoundSnapshot> open(RoundRequest request, String operationId);

  /// Macht aus einem eigenen Plan eine Verabredung und leitet sie.
  ///
  /// Fremde und gelöschte Pläne sind [PlanNotFound], ein geänderter
  /// [PlanConflict], ein unfertiger [PlanHasErrors].
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  );

  /// Alle Verabredungen dieser Person, die nächste zuerst: geplante Runden, die
  /// noch offen sind oder ohne sie laufen. Zählt nicht als Lebenszeichen.
  Future<List<RoundSnapshot>> appointments();

  /// Tritt bei oder kommt wieder. Wer schon dabei ist, bekommt den Stand.
  ///
  /// Der Name im Stand kann anders lauten als [name]: Die zweite Lea heißt
  /// „Lea 2“. Bei einem Handy je Team zählt er nicht und wird nicht
  /// gespeichert.
  ///
  /// Wer in einer anderen Runde ist, bekommt [AlreadyInRound]. Mit
  /// [leaveOther] verlässt er sie im selben Schritt, mit allem, was
  /// `LeaveRound` bewirkt. Scheitert der Beitritt, bleibt er dort (E-472).
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  });

  /// Die eigene Runde: die laufende, sonst die offene, sonst das jüngste
  /// Ergebnis, das diese Person noch nicht geschlossen hat, sonst `null`.
  /// Verabredungen stehen in [appointments].
  ///
  /// Auf dem Gerät liegt keine Kennung einer Runde. Nach einem Neustart und auf
  /// dem zweiten Handy ist dies der Weg zurück (E-442).
  Future<RoundSnapshot?> current();

  /// Führt [action] aus und liefert den frischen Stand.
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId);

  /// Der Stand jetzt und nach jeder Änderung, dazu die Verbindung.
  ///
  /// Wer zuhört, gilt als da: Der Stream ist das Lebenszeichen. Also im
  /// Hintergrund abbestellen und beim Öffnen neu bestellen. Er endet, wenn die
  /// Runde für diese Person vorbei ist, bei einer Entfernung mit
  /// [RemovedFromRound].
  Stream<RoundUpdate> watch(RoundId id);
}

/// Die Voreinstellung ohne Server: Jeder Aufruf sagt [RallySwitchedOff].
const RallyRounds unavailableRallyRounds = _UnavailableRallyRounds();

class _UnavailableRallyRounds implements RallyRounds {
  const _UnavailableRallyRounds();

  @override
  Future<RoundPreview> preview(RoundCode code) async =>
      throw const RallySwitchedOff();

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) async =>
      throw const RallySwitchedOff();

  @override
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  ) async => throw const RallySwitchedOff();

  @override
  Future<List<RoundSnapshot>> appointments() async =>
      throw const RallySwitchedOff();

  @override
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  }) async => throw const RallySwitchedOff();

  @override
  Future<RoundSnapshot?> current() async => throw const RallySwitchedOff();

  @override
  Future<RoundReply> act(
    RoundId id,
    RoundAction action,
    String operationId,
  ) async => throw const RallySwitchedOff();

  @override
  Stream<RoundUpdate> watch(RoundId id) =>
      Stream<RoundUpdate>.error(const RallySwitchedOff());
}
