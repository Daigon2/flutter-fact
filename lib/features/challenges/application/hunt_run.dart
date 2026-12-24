/// Der Ablauf einer laufenden Solo-Jagd, `app.jsx:1473-1540`.
///
/// Rein und unveränderlich: jeder Übergang gibt einen neuen [HuntRun] zurück,
/// die Uhrzeit kommt von außen.
///
/// ## Coins, keine Punkte (E-44)
///
/// Die PWA rechnet je Station eigene Punkte aus und zieht Hinweise davon ab.
/// Gebucht hat die nie jemand. Hier steht nur, was der Server für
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
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';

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
    this.unlockedHintIndices = const <int>[],
  });

  /// Ort und Rätsel.
  final HuntStop stop;

  /// Der Ausgang.
  final HuntStopStatus status;

  /// Die Coins, die der Server hier gebucht hat, für Rätsel und Fakt.
  final int coinsEarned;

  /// Die hier aufgedeckten Weg-Hinweise, als Indizes, sortiert und ohne
  /// Duplikate (D17, ADR-007). Sie überstehen einen Neustart (P21b).
  ///
  /// Der erste Hinweis ist in der Quelle kostenlos und sofort offen
  /// (`screen-map.jsx:1672`), er braucht also keinen Eintrag. Die Hinweise
  /// zwei und drei warten auf Preis und Buchung vom Server (E-44, D17); bis
  /// dahin bleibt diese Liste leer, der Weg über [HuntRun.unlockHint] und die
  /// Nutzlast steht aber schon.
  final List<int> unlockedHintIndices;

  /// Ob die Jagd von hier aus die Geschichte des Orts öffnet (E-520).
  ///
  /// Nie, solange das Rätsel offen ist, sie verrät oft die Antwort. Das gilt
  /// auch für eine übersprungene Station. Nach einer verpassten steht sie
  /// ohnehin im Reisebuch, wenn der Fakt gesammelt ist; sonst bleibt sie zu,
  /// denn das Rätsel kommt am nächsten Tag wieder (J25).
  bool opensStory({required bool isCollected}) => switch (status) {
    HuntStopStatus.solved => true,
    HuntStopStatus.missed => isCollected,
    HuntStopStatus.pending || HuntStopStatus.skipped => false,
  };

  HuntRunStop _copyWith({
    HuntStopStatus? status,
    int? coinsEarned,
    List<int>? unlockedHintIndices,
  }) => HuntRunStop._(
    stop: stop,
    status: status ?? this.status,
    coinsEarned: coinsEarned ?? this.coinsEarned,
    unlockedHintIndices: unlockedHintIndices ?? this.unlockedHintIndices,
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

  /// Deckt an Station [index] den Weg-Hinweis [hintIndex] auf (D17).
  ///
  /// Ein schon offener Hinweis ändert nichts; dann kommt dieser Lauf selbst
  /// zurück, damit der Aufrufer nicht ohne Anlass speichert.
  HuntRun unlockHint(int index, int hintIndex) {
    RangeError.checkValidIndex(index, stops, 'index');
    RangeError.checkNotNegative(hintIndex, 'hintIndex');
    final HuntRunStop stop = stops[index];
    if (stop.unlockedHintIndices.contains(hintIndex)) {
      return this;
    }
    return _with(
      stops: <HuntRunStop>[
        for (final (int i, HuntRunStop each) in stops.indexed)
          i == index
              ? each._copyWith(
                  unlockedHintIndices: List<int>.unmodifiable(
                    <int>[...each.unlockedHintIndices, hintIndex]..sort(),
                  ),
                )
              : each,
      ],
    );
  }

  /// Baut einen Lauf aus der gespeicherten Jagd [saved] und dem aktuellen
  /// Bestand [facts] neu auf (P21b, E-65).
  ///
  /// `null`, wenn die Jagd nicht mehr spielbar ist: ein Fakt fehlt, hat keine
  /// Koordinate mehr, sein Rätsel fehlt, oder die Stufe ist unbekannt. ADR-007:
  /// „Restoring validates", geprüft wird gegen den Bestand und nicht gegen
  /// die Nutzlast, und eine halb passende Route wird nicht repariert. Fakt und
  /// Rätsel kommen in ihrer **heutigen** Fassung, so wie sie auch ein neuer
  /// Plan bekäme.
  static HuntRun? resume(ActiveHunt saved, Iterable<Fact> facts) {
    final PuzzleDifficulty? difficulty = saved.difficulty;
    if (difficulty == null) {
      return null;
    }
    final Map<int, Fact> byId = <int, Fact>{
      for (final Fact fact in facts) fact.id.value: fact,
    };
    final List<HuntStop> planStops = <HuntStop>[];
    final List<HuntRunStop> runStops = <HuntRunStop>[];
    for (final ActiveHuntStation station in saved.stations) {
      final Fact? fact = byId[station.factId];
      if (fact == null || fact.coordinates == null) {
        return null;
      }
      FactPuzzle? puzzle;
      for (final FactPuzzle candidate in fact.puzzles) {
        if (candidate.id == station.puzzleId) {
          puzzle = candidate;
          break;
        }
      }
      if (puzzle == null) {
        return null;
      }
      final HuntStop stop = HuntStop(fact: fact, puzzle: puzzle);
      planStops.add(stop);
      runStops.add(
        HuntRunStop._(
          stop: stop,
          status: _statusOf(station.outcome),
          coinsEarned: station.coins,
          unlockedHintIndices: station.unlockedHintIndices,
        ),
      );
    }
    return HuntRun._(
      plan: HuntPlan(
        stops: List<HuntStop>.unmodifiable(planStops),
        difficulty: difficulty,
        duration: saved.duration,
      ),
      stops: List<HuntRunStop>.unmodifiable(runStops),
      currentStopIndex: saved.stationOrdinal - 1,
      startedAt: saved.startedAt,
      finishedAt: saved.finishedAt,
    );
  }

  /// Das, was davon gespeichert wird (ADR-007), seit Fassung 3 mit der ganzen
  /// Route.
  ///
  /// `null` heißt: eine Station ist so nicht speicherbar, weil am Fakt keine
  /// brauchbare Koordinate steht oder das Rätsel keine Kennung hat. Beides
  /// ist ein Datenfehler von weiter vorn (`public.facts` liefert die Kennung
  /// immer); der Aufrufer speichert dann nichts.
  ActiveHunt? toActiveHunt() {
    final List<ActiveHuntStation> stations = <ActiveHuntStation>[];
    for (final HuntRunStop each in stops) {
      final String? puzzleId = each.stop.puzzle.id;
      if (puzzleId == null) {
        return null;
      }
      final ActiveHuntStation? station = ActiveHuntStation.tryFrom(
        factId: each.stop.fact.id.value,
        puzzleId: puzzleId,
        outcome: _outcomeOf(each.status),
        coins: each.coinsEarned,
        unlockedHintIndices: each.unlockedHintIndices,
      );
      if (station == null) {
        return null;
      }
      stations.add(station);
    }
    final HuntStop stop = currentStop.stop;
    return ActiveHunt.tryFrom(
      stationOrdinal: currentStopIndex + 1,
      stationCount: stops.length,
      stationTitle: stop.fact.canonicalTitle,
      stationLatitude: stop.position.latitude,
      stationLongitude: stop.position.longitude,
      stations: stations,
      startedAt: startedAt,
      finishedAt: finishedAt,
      difficulty: plan.difficulty,
      duration: plan.duration,
    );
  }

  static HuntStationOutcome _outcomeOf(HuntStopStatus status) =>
      switch (status) {
        HuntStopStatus.pending => HuntStationOutcome.pending,
        HuntStopStatus.solved => HuntStationOutcome.solved,
        HuntStopStatus.missed => HuntStationOutcome.missed,
        HuntStopStatus.skipped => HuntStationOutcome.skipped,
      };

  static HuntStopStatus _statusOf(HuntStationOutcome outcome) =>
      switch (outcome) {
        HuntStationOutcome.pending => HuntStopStatus.pending,
        HuntStationOutcome.solved => HuntStopStatus.solved,
        HuntStationOutcome.missed => HuntStopStatus.missed,
        HuntStationOutcome.skipped => HuntStopStatus.skipped,
      };
}
