/// Der Vorschlag und der laufende Rundgang, `nv1-rundgang.md` 4b.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/walked_step.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So nah am Startpunkt ist jemand angekommen, die Grenze zählt mit.
const double tourArrivalRadiusInMeters = 50;

/// Wer angemeldet ist, `null` für Gäste. Die App-Komposition verbindet ihn
/// mit der Sitzung, wie `huntAccountProvider`.
final Provider<String?> tourAccountProvider = Provider<String?>(
  (Ref ref) => null,
);

/// Der Speicher je Konto. `bootstrap()` setzt den Gerätespeicher ein.
final activeTourStoreForAccountProvider =
    Provider.family<ActiveTourStore, String?>(
      (Ref ref, String? account) => InMemoryActiveTourStore(),
    );

/// Die Uhr des Rundgangs, in Tests fest.
final Provider<DateTime Function()> tourClockProvider =
    Provider<DateTime Function()>((Ref ref) => DateTime.now);

/// Was gerade da ist. Ohne Vorschlag und ohne Rundgang ist es `null`.
sealed class ActiveTour {
  const ActiveTour();
}

/// Etwas ist gespeichert, aber die Fakten sind noch nicht geladen. Ohne Netz
/// bleibt es dabei: „Dein Rundgang wartet auf eine Verbindung.“
final class TourWaiting extends ActiveTour {
  /// Erzeugt den Zustand.
  const TourWaiting(this.saved);

  /// Der gespeicherte Stand.
  final SavedTour saved;
}

/// Ein Vorschlag, mit dem noch niemand losgegangen ist.
final class TourProposed extends ActiveTour {
  /// Erzeugt den Zustand.
  const TourProposed(
    this.plan, {
    required this.changedAt,
    this.hasLostStops = false,
  });

  /// Der Vorschlag.
  final TourPlan plan;

  /// Wann ihn jemand zuletzt geändert hat. Nach 24 Stunden verfällt er.
  final DateTime changedAt;

  /// Ob seit der letzten Änderung Stopps verschwunden sind, weil es ihre
  /// Geschichten nicht mehr gibt. Die Vorschau sagt es (K6).
  final bool hasLostStops;
}

/// Ein laufender oder gerade beendeter Rundgang, siehe [TourRun.phase].
final class TourRunning extends ActiveTour {
  /// Erzeugt den Zustand.
  const TourRunning(this.run, {this.isResumed = false, this.isAsking = false});

  /// Der Rundgang.
  final TourRun run;

  /// Ob er aus dem Speicher kommt und seitdem kein Stopp dran war. Dann steht
  /// „Weiter bei Stopp 4“ da (U5).
  final bool isResumed;

  /// Ob die Frage offen ist, ob es nach über einem Tag weitergeht. Bis zur
  /// Antwort zählt keine Ortung, sonst wäre sie nach einer Sekunde weg (U10).
  final bool isAsking;
}

/// Was [ActiveTourNotifier.setOff] bewirkt hat. Nicht losgegangen heißt neu
/// planen. `alreadyCollected` Stopps fehlen in der Route, weil sie seit dem
/// Planen gesammelt wurden.
typedef TourSetOff = ({bool started, int alreadyCollected});

/// Besitzer von Vorschlag und Rundgang.
///
/// Der Zustand ändert sich sofort, das Schreiben läuft hinterher: Scheitert
/// es, geht der Rundgang im Arbeitsspeicher weiter (L22). Der Speicher ordnet
/// die Aufträge selbst (L21).
class ActiveTourNotifier extends Notifier<ActiveTour?> {
  String? _account;
  bool _isBuilt = false;
  late ActiveTourStore _store;

  /// Die letzte gezählte Ortung. Sie wird nie gespeichert, sonst wäre ein
  /// Neustart zu Hause ein Weg.
  MapPosition? _anchor;

  /// Liest den Stand des Kontos.
  ///
  /// Meldet sich ein **Gast** an, geht sein Stand mit und der Gastschlüssel
  /// wird leer. Verlässt jemand ein Konto, ist dessen Stand hier sofort weg;
  /// den Speicher räumt [forgetAccount].
  @override
  ActiveTour? build() {
    final String? account = ref.watch(tourAccountProvider);
    final ActiveTourStore store = ref.watch(
      activeTourStoreForAccountProvider(account),
    );
    final String? before = _account;
    final ActiveTour? kept = _isBuilt && (before == null || before == account)
        ? stateOrNull
        : null;
    _isBuilt = true;
    _account = account;
    _store = store;
    ref
      ..listen(allFactsProvider, (_, AsyncValue<List<Fact>> next) {
        _onFacts(next);
      })
      ..listen(collectedFactsProvider, (_, List<FactId> next) {
        _onCollection(next);
      })
      ..listen(appForegroundProvider, (_, bool isShown) {
        if (isShown) {
          _checkDeadlines();
        }
      });

    if (kept != null) {
      if (before != account) {
        reportDetached(
          _takeOver(kept, from: before, to: store),
          origin: 'tours.move_to_account',
        );
      }
      return kept;
    }
    _anchor = null;
    final SavedTour? saved = store.read();
    if (saved == null) {
      return null;
    }
    if (saved.isExpiredAt(_now)) {
      _run(store.clear());
      return null;
    }
    // Sind die Fakten schon da, meldet sie niemand mehr. In [build] selbst
    // darf der Zustand nicht gesetzt werden.
    scheduleMicrotask(() {
      if (ref.mounted) {
        _onFacts(ref.read(allFactsProvider));
      }
    });
    return TourWaiting(saved);
  }

  DateTime get _now => ref.read(tourClockProvider)();

  /// Die App ist wieder da. Ohne diese Prüfung bliebe ein alter Stand mit
  /// seinem Ort liegen, bis jemand die App ganz beendet.
  void _checkDeadlines() {
    final ActiveTour? tour = stateOrNull;
    if (tour == null) {
      return;
    }
    if (_toSaved(tour).isExpiredAt(_now)) {
      finish();
    } else if (tour is TourRunning) {
      state = _asked(tour);
    }
  }

  /// [tour] mit der Frage, ob es weitergeht, wenn sie fällig ist.
  TourRunning _asked(TourRunning tour) =>
      !tour.isAsking && tour.run.needsConfirmationAt(_now)
      ? TourRunning(tour.run, isResumed: tour.isResumed, isAsking: true)
      : tour;

  /// Zeigt [plan] als Vorschlag und merkt ihn. Während eines Rundgangs
  /// passiert nichts, der muss erst beendet sein.
  void propose(TourPlan plan) {
    if (state case TourRunning(
      :final TourRun run,
    ) when run.phase != TourPhase.ended) {
      return;
    }
    _set(TourProposed(plan, changedAt: _now.toUtc()));
  }

  /// Geht mit dem Vorschlag los. Was seit dem Planen gesammelt wurde, fällt
  /// vorher heraus.
  TourSetOff setOff() {
    final ActiveTour? current = state;
    if (current is! TourProposed) {
      return (started: false, alreadyCollected: 0);
    }
    final TourPlan plan = current.plan;
    final Set<FactId> collected = ref.read(collectedFactsProvider).toSet();
    final TourPlan rest = _withStops(
      plan,
      plan.stops.where((Fact stop) => !collected.contains(stop.id)),
    );
    final int dropped = plan.stops.length - rest.stops.length;
    if (rest.stops.isEmpty) {
      return (started: false, alreadyCollected: dropped);
    }
    _anchor = null;
    _set(
      TourRunning(
        TourRun.start(
          start: rest.start,
          plannedMinutes: rest.minutes,
          plannedMeters: rest.walkInMeters,
          factIds: <int>[for (final Fact stop in rest.stops) stop.id.value],
          at: _now,
        ),
      ),
    );
    return (started: true, alreadyCollected: dropped);
  }

  /// Geht mit einer fertigen Tour los (P170), ohne Vorschlag davor. Läuft schon
  /// etwas, passiert nichts: Danach fragt die Oberfläche vorher.
  bool startCurated({
    required String curatedId,
    required TourStart start,
    required TourGoal goal,
    required List<int> factIds,
    required int minutes,
    required double meters,
  }) {
    if (isBusy || !isTourStopList(factIds)) {
      return false;
    }
    _anchor = null;
    _set(
      TourRunning(
        TourRun.start(
          start: start,
          goal: goal,
          curatedId: curatedId,
          plannedMinutes: minutes,
          plannedMeters: meters,
          factIds: factIds,
          at: _now,
        ),
      ),
    );
    // Sind die Fakten schon da, meldet sie niemand mehr.
    _onFacts(ref.read(allFactsProvider));
    return true;
  }

  /// Ob jemand unterwegs ist, auch wenn die Fakten noch fehlen. Ein Vorschlag
  /// und ein Ergebnis zählen nicht.
  bool get isBusy => switch (state) {
    TourRunning(:final TourRun run) ||
    TourWaiting(
      saved: SavedTourRun(:final TourRun run),
    ) => run.phase != TourPhase.ended,
    _ => false,
  };

  /// [factId] wurde gerade an diesem Gerät eingesammelt, auch vorgemerkt ohne
  /// Netz. Was ein anderes Gerät sammelt, kommt von selbst über die Sammlung.
  void collectedHere(FactId factId) => _apply(TourFactCollected(factId.value));

  /// Lässt den Stopp [factId] aus.
  void skip(FactId factId) => _apply(TourStopSkipped(factId.value));

  /// Holt den ausgelassenen Stopp [factId] zurück.
  void restore(FactId factId) => _apply(TourStopRestored(factId.value));

  /// Eine neue Ortung. [isWalking] sagt, ob das Tempo zu Fuß möglich ist;
  /// unbekanntes Tempo gilt als Gehen, wie beim Sammeln (`isWalkingSpeed`).
  void locate(
    MapPosition at, {
    required double accuracyInMeters,
    required bool isWalking,
  }) {
    final ActiveTour? current = state;
    if (current is! TourRunning || !isUsableForWalking(accuracyInMeters)) {
      return;
    }
    final TourRunning asked = _asked(current);
    if (asked.isAsking) {
      state = asked;
      return;
    }
    final MapPosition? anchor = _anchor;
    final WalkedStep step = walkedStep(
      anchor: anchor,
      at: at,
      accuracyInMeters: accuracyInMeters,
      factor: walkedCountingFactor,
      isWalking: isWalking,
    );
    if (step != WalkedStep.ignored) {
      _anchor = at;
    }
    final MapPosition end = switch (current.run.goal) {
      final TourGoal goal => MapPosition(
        latitude: goal.latitude,
        longitude: goal.longitude,
      ),
      null => current.run.start.position,
    };
    _apply(
      TourLocated(
        walkedInMeters: step == WalkedStep.walked
            ? anchor!.distanceInMetersTo(at)
            : 0,
        isAtStart: end.distanceInMetersTo(at) <= tourArrivalRadiusInMeters,
      ),
    );
    // Erst danach: Wer am letzten Halt schon am Ziel steht, ist angekommen.
    _visitStops(at, accuracyInMeters);
  }

  /// Die Halte, an denen jemand gerade steht, gehen auf; gesammelte sind damit
  /// erreicht (P170).
  void _visitStops(MapPosition at, double accuracyInMeters) {
    final ActiveTour? current = state;
    if (current is! TourRunning || !current.run.isCurated) {
      return;
    }
    final TourRun run = current.run;
    final TourIsAtStop isAtStop = ref.read(tourIsAtStopProvider);
    final Set<int> stops = <int>{
      for (final TourRunStop stop in run.stops) stop.factId,
    };
    final Set<FactId> collected = ref.read(collectedFactsProvider).toSet();
    for (final Fact fact in tourCandidates(
      ref.read(allFactsProvider).value ?? const <Fact>[],
      collected: const <FactId>{},
    )) {
      if (stops.contains(fact.id.value) &&
          isAtStop(at, accuracyInMeters, tourStopPosition(fact))) {
        ref.read(tourOpenedStopsProvider.notifier).visit(run, fact.id.value);
        if (collected.contains(fact.id)) {
          _apply(TourStopVisited(fact.id.value));
        }
      }
    }
  }

  /// „Weitergehen“ nach der Frage, ob es weitergeht.
  void continueWalking() => _apply(const TourContinued());

  /// Beendet den Rundgang, das Ergebnis bleibt bis [finish]. Wer keinen Stopp
  /// erreicht hat, bekommt keines (U13). Geht auch ohne Verbindung, solange der
  /// Rundgang noch auf Fakten wartet.
  void end() {
    final TourRun? run = switch (state) {
      TourWaiting(saved: SavedTourRun(:final TourRun run)) => run,
      TourRunning(:final TourRun run) => run,
      _ => null,
    };
    if (run == null) {
      return;
    }
    if (run.reachedCount == 0) {
      finish();
    } else {
      _set(TourRunning(run.apply(const TourEnded(), _now)));
    }
  }

  /// „Fertig“, oder ein Vorschlag wird verworfen: nichts bleibt liegen.
  void finish() {
    state = null;
    _run(_store.clear());
  }

  /// Vergisst alles von [account], im Zustand und im Speicher. Für das
  /// Abmelden und das Löschen eines Kontos.
  ///
  /// Nicht [finish]: Beim Abmelden ist die Sitzung schon gewechselt, und das
  /// träfe den Stand des Gastes.
  Future<void> forgetAccount(String account) {
    if (_account == account) {
      state = null;
    }
    return ref.read(activeTourStoreForAccountProvider(account)).clear();
  }

  void _onFacts(AsyncValue<List<Fact>> loaded) {
    // Nach einem Kontowechsel trägt der ladende Zustand noch die Liste des
    // vorigen Kontos. Sie zählt nicht (L26).
    if (loaded is! AsyncData<List<Fact>> || loaded.value.isEmpty) {
      return;
    }
    final Map<int, Fact> stops = <int, Fact>{
      for (final Fact fact in tourCandidates(
        loaded.value,
        collected: const <FactId>{},
      ))
        fact.id.value: fact,
    };
    switch (state) {
      case null:
        return;
      case TourWaiting(saved: final SavedTourProposal saved):
        _refreshProposal(
          TourPlan(
            start: saved.start,
            minutes: saved.minutes,
            topics: <FactTopic>{
              for (final FactTopic topic in FactTopic.values)
                if (saved.topics.contains(topic.name)) topic,
            },
            highlights: saved.hasHighlights
                // Nicht aus dem Provider der Kennungen: Der steht, während die
                // Fakten eintreffen, womöglich noch auf dem alten Stand.
                ? tourHighlightsIn(
                    loaded.value,
                    ref.read(tourHighlightRecordsProvider),
                  )
                : const <FactId>{},
            stops: <Fact>[for (final int id in saved.stops) ?stops[id]],
            removed: saved.removed.map(FactId.new).toSet(),
          ),
          changedAt: saved.changedAt,
          isChanged: saved.stops.any((int id) => !stops.containsKey(id)),
        );
      case TourProposed(
        :final TourPlan plan,
        :final DateTime changedAt,
        :final bool hasLostStops,
      ):
        _refreshProposal(
          _withStops(plan, <Fact>[
            for (final Fact stop in plan.stops) ?stops[stop.id.value],
          ]),
          changedAt: changedAt,
          hadLostStops: hasLostStops,
          isChanged: plan.stops.any(
            (Fact stop) => !stops.containsKey(stop.id.value),
          ),
        );
      case TourWaiting(saved: SavedTourRun(:final TourRun run)):
        state = _asked(TourRunning(run, isResumed: true));
        _apply(TourFactsLoaded(stops.keys.toSet()));
        _onCollection(ref.read(collectedFactsProvider));
      case TourRunning():
        _apply(TourFactsLoaded(stops.keys.toSet()));
    }
  }

  /// Zeigt [plan] mit frischen Fakten, geschrieben wird nur bei fehlenden
  /// Stopps. Die Frist läuft in beiden Fällen weiter.
  void _refreshProposal(
    TourPlan plan, {
    required DateTime changedAt,
    required bool isChanged,
    bool hadLostStops = false,
  }) {
    final TourProposed fresh = TourProposed(
      plan,
      changedAt: changedAt,
      hasLostStops: hadLostStops || isChanged,
    );
    if (plan.stops.isEmpty) {
      finish();
    } else if (isChanged) {
      _set(fresh);
    } else {
      state = fresh;
    }
  }

  void _onCollection(List<FactId> collected) => _apply(
    TourCollectionSynced(<int>{for (final FactId id in collected) id.value}),
  );

  void _apply(TourEvent event) {
    if (state case TourRunning(
      :final TourRun run,
      :final bool isResumed,
      :final bool isAsking,
    )) {
      final TourRun next = run.apply(event, _now);
      if (!identical(next, run)) {
        _set(
          TourRunning(
            next,
            isResumed: isResumed && next.nextStopIndex == run.nextStopIndex,
            isAsking: isAsking && event is! TourContinued,
          ),
        );
      }
    }
  }

  void _set(ActiveTour tour) {
    state = tour;
    _run(_store.write(_toSaved(tour)));
  }

  Future<void> _takeOver(
    ActiveTour tour, {
    required String? from,
    required ActiveTourStore to,
  }) async {
    await to.write(_toSaved(tour));
    await ref.read(activeTourStoreForAccountProvider(from)).clear();
  }

  SavedTour _toSaved(ActiveTour tour) => switch (tour) {
    TourWaiting(:final SavedTour saved) => saved,
    TourRunning(:final TourRun run) => SavedTourRun(run),
    TourProposed(:final TourPlan plan, :final DateTime changedAt) =>
      SavedTourProposal(
        start: plan.start,
        minutes: plan.minutes,
        topics: <String>[for (final FactTopic topic in plan.topics) topic.name],
        hasHighlights: plan.highlights.isNotEmpty,
        stops: <int>[for (final Fact stop in plan.stops) stop.id.value],
        removed: <int>[for (final FactId id in plan.removed) id.value],
        changedAt: changedAt,
      ),
  };

  static TourPlan _withStops(TourPlan plan, Iterable<Fact> stops) => TourPlan(
    start: plan.start,
    minutes: plan.minutes,
    topics: plan.topics,
    highlights: plan.highlights,
    stops: stops.toList(),
    removed: plan.removed,
  );

  static void _run(Future<void> work) =>
      reportDetached(work, origin: 'tours.active_tour_store');
}

/// Vorschlag oder Rundgang, siehe [ActiveTourNotifier].
///
/// Wer ihn liest, lädt die Fakten. Das Abmelden fragt deshalb vorher mit
/// `ref.exists`, ob es ihn überhaupt gibt.
final NotifierProvider<ActiveTourNotifier, ActiveTour?> activeTourProvider =
    NotifierProvider<ActiveTourNotifier, ActiveTour?>(ActiveTourNotifier.new);
