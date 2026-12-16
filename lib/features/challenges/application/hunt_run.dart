/// Der Ablauf einer laufenden Solo-Jagd, `app.jsx:1473-1540`.
///
/// Rein und unveränderlich: jeder Übergang gibt einen neuen [HuntRun] zurück,
/// die Uhrzeit kommt von außen.
///
/// ## Coins, keine Punkte (E-44)
///
/// Die PWA rechnet je Station eigene Punkte aus und zieht Hinweise davon ab.
/// Gebucht hat die nie jemand. Seit P21 steht hier nur, was der Server für
/// Rätsel und Fakt an dieser Station wirklich gutgeschrieben hat.
///
/// ## Weiterschalten
///
/// Nach jeder erledigten Station kommt die nächste offene **dahinter**
/// (`findIndex((s, i) => i > stopIdx && …)`). Eine übersprungene wird also
/// nicht noch einmal angelaufen, und nach der letzten bleibt der Zeiger stehen.
///
/// ## Zeit
///
/// [HuntRun.duration] ist reine Anzeige im Ergebnis. An ihr hängt keine
/// Belohnung, sonst gehörte sie auf den Server (E-19).
///
/// In `application/` und nicht in `domain/`, weil [HuntPlan] Wertobjekte aus
/// `facts` trägt, siehe dort.
library;

import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';

/// Wie es an einer Station ausgegangen ist.
enum HuntStopStatus {
  /// Noch offen.
  pending,

  /// Rätsel gelöst.
  solved,

  /// Alle Versuche verbraucht.
  missed,

  /// Übersprungen.
  skipped,
}

/// Eine Station und was dort passiert ist.
final class HuntRunStop {
  const HuntRunStop._({
    required this.stop,
    required this.status,
    required this.coinsEarned,
  });

  /// Ort und Rätsel.
  final HuntStop stop;

  /// Der Ausgang.
  final HuntStopStatus status;

  /// Die Coins, die der Server hier gebucht hat, für Rätsel und Fakt.
  final int coinsEarned;

  HuntRunStop _copyWith({HuntStopStatus? status, int? coinsEarned}) =>
      HuntRunStop._(
        stop: stop,
        status: status ?? this.status,
        coinsEarned: coinsEarned ?? this.coinsEarned,
      );
}

/// Eine laufende oder beendete Solo-Jagd.
final class HuntRun {
  const HuntRun._({
    required this.plan,
    required this.stops,
    required this.currentStopIndex,
    required this.startedAt,
    required this.finishedAt,
  });

  /// Beginnt eine Jagd an der ersten Station.
  static HuntRun start(HuntPlan plan, {required DateTime startedAt}) =>
      HuntRun._(
        plan: plan,
        stops: List<HuntRunStop>.unmodifiable(<HuntRunStop>[
          for (final HuntStop stop in plan.stops)
            HuntRunStop._(
              stop: stop,
              status: HuntStopStatus.pending,
              coinsEarned: 0,
            ),
        ]),
        currentStopIndex: 0,
        startedAt: startedAt,
        finishedAt: null,
      );

  /// Die Route, zu der dieser Lauf gehört.
  final HuntPlan plan;

  /// Die Stationen in Laufreihenfolge.
  final List<HuntRunStop> stops;

  /// Die Station, die dran ist, ab 0.
  final int currentStopIndex;

  /// Wann es losging.
  final DateTime startedAt;

  /// Wann die letzte Station erledigt war.
  final DateTime? finishedAt;

  /// Ist keine Station mehr offen?
  bool get isFinished =>
      stops.every((HuntRunStop stop) => stop.status != HuntStopStatus.pending);

  /// Wie lange die Jagd gedauert hat, sobald sie zu Ende ist.
  Duration? get duration => finishedAt?.difference(startedAt);

  /// Die Station, die dran ist.
  HuntRunStop get currentStop => stops[currentStopIndex];

  /// Die Coins aller Stationen.
  int get coinsEarned =>
      stops.fold(0, (int sum, HuntRunStop stop) => sum + stop.coinsEarned);

  /// Wie viele Stationen [status] haben.
  int countOf(HuntStopStatus status) =>
      stops.where((HuntRunStop stop) => stop.status == status).length;

  /// Das Rätsel an [index] ist gelöst, der Server hat [coins] gebucht.
  HuntRun solveStop(int index, {required int coins, required DateTime at}) =>
      _settle(index, HuntStopStatus.solved, at, coins: coins);

  /// Die Versuche an [index] sind aufgebraucht.
  HuntRun missStop(int index, {required DateTime at}) =>
      _settle(index, HuntStopStatus.missed, at);

  /// Die Station an [index] wird ausgelassen.
  HuntRun skipStop(int index, {required DateTime at}) =>
      _settle(index, HuntStopStatus.skipped, at);

  /// Für den Fakt [factId] hat der Server [coins] gebucht.
  ///
  /// Über die Kennung und nicht über den Platz: kommt die Antwort erst, wenn
  /// schon eine andere Jagd läuft, zählt sie dort nicht mit.
  HuntRun addFactCoins(int factId, int coins) => _with(
    stops: <HuntRunStop>[
      for (final HuntRunStop stop in stops)
        stop.stop.fact.id.value == factId
            ? stop._copyWith(coinsEarned: stop.coinsEarned + coins)
            : stop,
    ],
  );

  /// Trägt den Ausgang ein und rückt weiter. Eine erledigte Station bleibt, wie
  /// sie ist: dieselbe Antwort zweimal gemeldet zählt einmal.
  HuntRun _settle(
    int index,
    HuntStopStatus status,
    DateTime at, {
    int coins = 0,
  }) {
    RangeError.checkValidIndex(index, stops, 'index');
    if (stops[index].status != HuntStopStatus.pending) {
      return this;
    }
    final List<HuntRunStop> settled = <HuntRunStop>[
      for (final (int i, HuntRunStop stop) in stops.indexed)
        i == index
            ? stop._copyWith(
                status: status,
                coinsEarned: stop.coinsEarned + coins,
              )
            : stop,
    ];
    final int next = settled.indexWhere(
      (HuntRunStop stop) => stop.status == HuntStopStatus.pending,
      index + 1,
    );
    final bool allDone = settled.every(
      (HuntRunStop stop) => stop.status != HuntStopStatus.pending,
    );
    return _with(
      stops: settled,
      currentStopIndex: next >= 0 ? next : currentStopIndex,
      finishedAt: allDone ? at : null,
    );
  }

  HuntRun _with({
    required List<HuntRunStop> stops,
    int? currentStopIndex,
    DateTime? finishedAt,
  }) => HuntRun._(
    plan: plan,
    stops: List<HuntRunStop>.unmodifiable(stops),
    currentStopIndex: currentStopIndex ?? this.currentStopIndex,
    startedAt: startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
  );

  /// Das, was davon gespeichert wird (ADR-007).
  ///
  /// `null` heißt: am Fakt steht keine brauchbare Koordinate. Das ist ein
  /// Datenfehler von weiter vorn; der Aufrufer speichert dann nichts.
  ActiveHunt? toActiveHunt() {
    final HuntStop stop = currentStop.stop;
    return ActiveHunt.tryFrom(
      stationOrdinal: currentStopIndex + 1,
      stationCount: stops.length,
      stationTitle: stop.fact.canonicalTitle,
      stationLatitude: stop.position.latitude,
      stationLongitude: stop.position.longitude,
      // Bezahlte Weghinweise bietet die App noch nicht an (P21b).
      unlockedHintIndices: const <int>[],
      difficulty: plan.difficulty,
      duration: plan.duration,
    );
  }
}
