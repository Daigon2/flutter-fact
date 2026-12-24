/// Vom Wunsch zum Vorschlag: was das Planungsblatt und die Vorschau wissen
/// (RG5, RG6; `docs/rebuild/nv1-rundgang.md` 4c).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_candidates.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_first_choice.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Regler geht von einer halben Stunde bis [tourLongestMinutes].
const int tourShortestMinutes = 30;

/// Die Schnellwahl.
const List<int> tourMinutesPresets = <int>[60, 90, 120, 180];

/// So nah liegen zwei eigene Standorte, dass „hier“ noch dasselbe heißt.
const double _sameSpotInMeters = 150;

/// Im Umkreis so vieler Meter zählen die Geschichten eines Startpunkts.
const double _spotReachInMeters = 500;

/// Wo jemand beim Planen steht.
enum TourStep {
  /// Zeit, Themen und Startpunkt.
  wish,

  /// Einen anderen Startpunkt wählen.
  start,

  /// Die Route auf der Karte.
  route,
}

/// Was die Vorschau einmal sagt.
enum TourPlanningNotice {
  /// „+ 1 Stopp“ fand nichts.
  nothingFits,

  /// Beim Losgehen war alles schon gesammelt, darum steht hier eine neue Route.
  allCollected,
}

/// Der Wunsch und der Schritt.
final class TourPlanning {
  /// Erzeugt den Zustand.
  const TourPlanning({
    this.step = TourStep.wish,
    this.minutes = 90,
    this.wantsHighlights = false,
    this.topics = const <FactTopic>{},
    this.start,
    this.startName,
    this.tooFew,
    this.notice,
    this.hasEdits = false,
    this.asked,
    this.focus,
    this.leftOut = 0,
  });

  /// Der Schritt.
  final TourStep step;

  /// Die gewünschte Zeit.
  final int minutes;

  /// Ob Highlights gewählt sind.
  final bool wantsHighlights;

  /// Die gewünschten Themen. Ist auch [wantsHighlights] aus, heißt leer alles.
  final Set<FactTopic> topics;

  /// Der gewählte Startpunkt. `null` heißt eigener Standort, und ohne
  /// brauchbare Ortung, dass noch nichts gewählt ist.
  final TourStart? start;

  /// Wie der gewählte Ort heißt. Lebt nur hier: der Suchtext wird nie
  /// gespeichert.
  final String? startName;

  /// Warum der letzte Versuch nichts ergab.
  final TooFewStories? tooFew;

  /// Ein einmaliger Satz.
  final TourPlanningNotice? notice;

  /// Ob jemand Stopps herausgenommen, dazugeholt oder eine Themenroute gewählt
  /// hat.
  final bool hasEdits;

  /// Der neue Wunsch, der auf ein Ja wartet, weil er [hasEdits] überschriebe.
  final TourPlanning? asked;

  /// Der Stopp, den die Karte gerade zeigt.
  final FactId? focus;

  /// So viele Stopps fielen beim Losgehen heraus, weil sie schon gesammelt
  /// waren.
  final int leftOut;

  /// Eine Kopie. [tooFew], [notice], [asked] und [focus] gelten nur bis zur
  /// nächsten Änderung.
  TourPlanning copyWith({
    TourStep? step,
    int? minutes,
    bool? wantsHighlights,
    Set<FactTopic>? topics,
    TooFewStories? tooFew,
    TourPlanningNotice? notice,
    bool? hasEdits,
    TourPlanning? asked,
    FactId? focus,
  }) => TourPlanning(
    step: step ?? this.step,
    minutes: minutes ?? this.minutes,
    wantsHighlights: wantsHighlights ?? this.wantsHighlights,
    topics: topics ?? this.topics,
    start: start,
    startName: startName,
    tooFew: tooFew,
    notice: notice,
    hasEdits: hasEdits ?? this.hasEdits,
    asked: asked,
    focus: focus,
  );

  /// Eine Kopie mit anderem Startpunkt, zurück auf dem Planungsblatt.
  TourPlanning startingAt(TourStart? start, {String? name}) => TourPlanning(
    minutes: minutes,
    wantsHighlights: wantsHighlights,
    topics: topics,
    start: start,
    startName: name,
    hasEdits: hasEdits,
  );
}

/// Wie der Vorschlag zum Wunsch steht. Davon hängt ab, was das Blatt anbietet.
enum TourProposalStand {
  /// Es gibt keinen.
  none,

  /// Neu geplant käme genau dieselbe Route heraus.
  current,

  /// Der Wunsch ist gleich, aber jemand hat Stopps geändert, oder die
  /// Geschichten sind andere.
  edited,

  /// Der Wunsch ist ein anderer.
  outdated,
}

/// Besitzer von [TourPlanning].
class TourPlanningNotifier extends Notifier<TourPlanning> {
  /// Ob Highlights und Themen noch von allein gewählt werden dürfen. Nach der
  /// ersten eigenen Wahl nicht mehr, bis der nächste Rundgang ansteht.
  bool _isFirstChoiceDue = true;

  /// Wartet auf die Fakten, um [_chooseFirst] nachzuholen.
  ProviderSubscription<AsyncValue<List<Fact>>>? _awaitedFacts;

  @override
  TourPlanning build() {
    // Ein anderes Konto fängt von vorn an.
    ref.watch(tourAccountProvider);
    _isFirstChoiceDue = true;
    _awaitedFacts = null;
    return const TourPlanning();
  }

  /// Das Blatt geht auf. Liegt schon ein Vorschlag da, gilt sein Wunsch, und
  /// er ist gleich zu sehen.
  void open() {
    if (ref.read(activeTourProvider) case TourProposed(:final TourPlan plan)) {
      final bool isKnown = state.start == plan.start;
      state = TourPlanning(
        step: TourStep.route,
        minutes: plan.minutes,
        wantsHighlights: plan.highlights.isNotEmpty,
        topics: plan.topics,
        start: plan.start.kind == TourStartKind.own ? null : plan.start,
        startName: isKnown ? state.startName : null,
        hasEdits: state.hasEdits || plan.removed.isNotEmpty,
      );
      _isFirstChoiceDue = false;
    } else {
      state = state.copyWith(step: TourStep.wish);
      _chooseFirst();
    }
  }

  /// Wählt vor, was [tourFirstChoice] sagt. Laden die Fakten noch, dann sobald
  /// sie da sind.
  void _chooseFirst() {
    if (!ref.read(allFactsProvider).hasValue) {
      _awaitedFacts ??= ref.listen(allFactsProvider, (
        _,
        AsyncValue<List<Fact>> next,
      ) {
        if (next.hasValue) {
          _awaitedFacts?.close();
          _awaitedFacts = null;
          _chooseFirst();
        }
      });
      return;
    }
    // Ein wiederhergestellter Vorschlag bringt seinen eigenen Wunsch mit.
    if (ref.read(activeTourProvider) is TourProposed) {
      return;
    }
    if (_isFirstChoiceDue) {
      _isFirstChoiceDue = false;
      final TourFirstChoice first = tourFirstChoice(ref);
      state = state.copyWith(
        wantsHighlights: first.wantsHighlights,
        topics: first.topics,
      );
    } else if (state.wantsHighlights &&
        !ref.read(tourOffersHighlightsProvider)) {
      // Das Feld ist weg, also ließe es sich nicht mehr abwählen.
      state = state.copyWith(wantsHighlights: false);
    }
  }

  /// Der Startpunkt, von dem jetzt geplant würde, sonst `null`.
  TourStart? get startNow => tourStartNow(
    state.start,
    fix: ref.read(tourFixProvider),
    now: ref.read(tourClockProvider)(),
  );

  /// Ein anderer Wunsch wirft geänderte Stopps weg, darum fragt das Blatt
  /// vorher (K12).
  void _wish(TourPlanning next) {
    final bool asks =
        state.hasEdits && ref.read(activeTourProvider) is TourProposed;
    state = asks ? state.copyWith(step: TourStep.wish, asked: next) : next;
  }

  /// „Neu planen“ auf die Frage aus [TourPlanning.asked].
  void acceptAsked() {
    if (state.asked case final TourPlanning next) {
      state = next;
      plan(stays: true);
    }
  }

  /// „Stopps behalten“: Stopps und alter Wunsch bleiben.
  void declineAsked() => state = state.copyWith();

  /// Stellt die Zeit.
  void setMinutes(int minutes) => _wish(
    state.copyWith(
      minutes: minutes.clamp(tourShortestMinutes, tourLongestMinutes),
    ),
  );

  /// Wählt Highlights an oder ab.
  void toggleHighlights() {
    _isFirstChoiceDue = false;
    _wish(state.copyWith(wantsHighlights: !state.wantsHighlights));
  }

  /// Wählt ein Thema an oder ab.
  void toggleTopic(FactTopic topic) {
    _isFirstChoiceDue = false;
    _wish(
      state.copyWith(
        topics: state.topics.contains(topic)
            ? state.topics.difference(<FactTopic>{topic})
            : <FactTopic>{...state.topics, topic},
      ),
    );
  }

  /// Beginnt am eigenen Standort.
  void chooseOwn() => _wish(state.startingAt(null));

  /// Beginnt bei [start].
  void choose(TourStart start, {String? name}) =>
      _wish(state.startingAt(start, name: name ?? _spotName(start)));

  /// Startpunkte vom Server kennt `tourStartSpotOf` nicht.
  String? _spotName(TourStart start) {
    final City? city = ref.read(tourCityProvider);
    if (start.spotId == null || city == null) {
      return null;
    }
    return ref
        .read(tourStartSpotsProvider(city.slug))
        .where((TourStartSpot spot) => spot.id == start.spotId)
        .firstOrNull
        ?.nameIn(ref.read(appLanguageProvider).code);
  }

  /// Nimmt die Themenroute [choice] als Vorschlag, in der Reihenfolge der
  /// Redaktion. Eine, die jemand schon kennt, ändert nichts.
  void takeRoute(ThemedRouteChoice choice) {
    if (choice.isKnown) {
      return;
    }
    // Die Zeit folgt der Route und nicht umgekehrt, gerundet für den Regler.
    TourPlan lasting(int minutes) =>
        TourPlan(start: choice.start, minutes: minutes, stops: choice.stops);
    final double needed = lasting(tourLongestMinutes).totalMinutes;
    final int minutes = ((needed / tourMinutesStep).ceil() * tourMinutesStep)
        .clamp(tourShortestMinutes, tourLongestMinutes);
    ref.read(activeTourProvider.notifier).propose(lasting(minutes));
    state = TourPlanning(
      step: TourStep.route,
      minutes: minutes,
      start: choice.start,
      startName: _spotName(choice.start),
      hasEdits: true,
    );
  }

  /// Öffnet die Wahl des Startpunkts.
  void openStart() => state = state.copyWith(step: TourStep.start);

  /// Zeigt die Route wieder.
  void openRoute() => state = state.copyWith(step: TourStep.route);

  /// Einen Schritt zurück, ohne etwas zu ändern.
  void back() => state = state.copyWith(step: TourStep.wish);

  /// Plant neu und zeigt die Route. [notice] steht dann dabei. Mit [stays]
  /// bleibt das Blatt, wie es ist.
  void plan({TourPlanningNotice? notice, bool stays = false}) {
    final TourStart? start = startNow;
    // Eine offene Frage geht vor, sonst entstünde der alte Wunsch noch einmal.
    if (state.asked != null ||
        start == null ||
        !ref.read(allFactsProvider).hasValue) {
      return;
    }
    switch (planTour(
      TourWish(
        start: start,
        minutes: state.minutes,
        topics: state.topics,
        highlights: state.wantsHighlights
            ? ref.read(tourHighlightIdsProvider)
            : const <FactId>{},
      ),
      ref.read(tourCandidatesProvider),
    )) {
      case TourPlanned(plan: final TourPlan plan):
        ref.read(activeTourProvider.notifier).propose(plan);
        _rememberChoice();
        state = state.copyWith(
          step: stays ? null : TourStep.route,
          notice: notice,
          hasEdits: false,
        );
      case final TooFewStories tooFew:
        state = state.copyWith(step: TourStep.wish, tooFew: tooFew);
    }
  }

  /// Die Wahl gilt beim nächsten Rundgang wieder.
  void _rememberChoice() => reportDetached(
    ref
        .read(tourChoiceStoreForAccountProvider(ref.read(tourAccountProvider)))
        .write(
          TourChoice(
            hasHighlights: state.wantsHighlights,
            topics: <String>{
              for (final FactTopic topic in state.topics) topic.name,
            },
          ),
        ),
    origin: 'tours.tour_choice_store',
  );

  /// „Hier neu planen“, wenn der Startpunkt zu weit weg ist.
  void replanHere() {
    chooseOwn();
    plan();
  }

  /// Zeigt den Stopp [id] auf der Karte.
  void focus(FactId id) =>
      state = state.copyWith(notice: state.notice, focus: id);

  /// Geht los. Ist inzwischen alles gesammelt, entsteht stattdessen eine neue
  /// Route, und das Blatt sagt es.
  void setOff() {
    final TourSetOff result = ref.read(activeTourProvider.notifier).setOff();
    if (result.started) {
      state = TourPlanning(leftOut: result.alreadyCollected);
      _isFirstChoiceDue = true;
    } else if (result.alreadyCollected > 0) {
      plan(notice: TourPlanningNotice.allCollected);
    }
  }

  /// Nimmt einen Stopp heraus, bis [tourMinStops] übrig sind.
  void remove(FactId id) => _edit(RemoveTourStop(id));

  /// „+ 1 Stopp“.
  void addStop() => _edit(const AddTourStop());

  void _edit(TourEdit edit) {
    if (ref.read(activeTourProvider) case TourProposed(:final TourPlan plan)) {
      final TourPlan next = editTour(
        plan,
        edit,
        ref.read(tourCandidatesProvider),
      );
      if (!identical(next, plan)) {
        ref.read(activeTourProvider.notifier).propose(next);
      }
      state = state.copyWith(
        notice: identical(next, plan) && edit is AddTourStop
            ? TourPlanningNotice.nothingFits
            : null,
        hasEdits: state.hasEdits || !identical(next, plan),
      );
    }
  }
}

/// Der Wunsch und der Schritt.
final NotifierProvider<TourPlanningNotifier, TourPlanning>
tourPlanningProvider = NotifierProvider<TourPlanningNotifier, TourPlanning>(
  TourPlanningNotifier.new,
);

/// Der Startpunkt zu [chosen], sonst der eigene Standort, wenn [fix] taugt.
TourStart? tourStartNow(
  TourStart? chosen, {
  required TourFix? fix,
  required DateTime now,
}) => chosen ?? (fix != null && fix.canStartAt(now) ? fix.asStart : null);

/// Siehe [TourProposalStand].
///
/// Der Vergleich plant wirklich neu, aber nur bei gleichem Wunsch. So steht
/// „Neu planen“ genau dann da, wenn es etwas änderte.
final Provider<TourProposalStand> tourProposalStandProvider =
    Provider<TourProposalStand>((ref) {
      final ActiveTour? tour = ref.watch(activeTourProvider);
      if (tour is! TourProposed) {
        return TourProposalStand.none;
      }
      final TourPlan plan = tour.plan;
      final TourPlanning wish = ref.watch(tourPlanningProvider);
      final TourFix? fix = ref.watch(tourFixProvider);
      final bool hasSameStart = switch (wish.start) {
        final TourStart start => start == plan.start,
        null =>
          plan.start.kind == TourStartKind.own &&
              (fix == null ||
                  fix.position.distanceInMetersTo(plan.start.position) <=
                      _sameSpotInMeters),
      };
      if (!hasSameStart ||
          wish.minutes != plan.minutes ||
          wish.wantsHighlights != plan.highlights.isNotEmpty ||
          !_sameSet(wish.topics, plan.topics)) {
        return TourProposalStand.outdated;
      }
      final Set<FactId>? again = ref.watch(_replannedProvider(plan));
      return again != null &&
              _sameSet(again, <FactId>{
                for (final Fact stop in plan.stops) stop.id,
              })
          ? TourProposalStand.current
          : TourProposalStand.edited;
    });

bool _sameSet<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);

/// Die Stopps, die dieselbe Anfrage jetzt ergäbe. Eigener Provider, damit eine
/// neue Ortung nicht neu rechnet.
final _replannedProvider = Provider.autoDispose.family<Set<FactId>?, TourPlan>((
  ref,
  TourPlan plan,
) {
  if (!ref.watch(allFactsProvider).hasValue) {
    // Noch nichts zu vergleichen: der Vorschlag gilt.
    return <FactId>{for (final Fact stop in plan.stops) stop.id};
  }
  final TourProposal again = planTour(
    TourWish(
      start: plan.start,
      minutes: plan.minutes,
      topics: plan.topics,
      highlights: plan.highlights,
    ),
    ref.watch(tourCandidatesProvider),
  );
  return again is TourPlanned
      ? <FactId>{for (final Fact stop in again.plan.stops) stop.id}
      : null;
});

/// Ein bekannter Startpunkt mit den freien Geschichten ringsum.
typedef TourSpotChoice = ({TourStartSpot spot, int stories});

/// Die Startpunkte der Stadt, in der jemand steht, sonst der Kartenmitte. Nur mit Geschichten ringsum, die meisten
/// zuerst, dann nach Kennung.
final Provider<List<TourSpotChoice>> tourSpotChoicesProvider =
    Provider<List<TourSpotChoice>>((ref) {
      final City? city = ref.watch(tourCityProvider);
      if (city == null) {
        return const <TourSpotChoice>[];
      }
      final List<MapPosition> stories = <MapPosition>[
        for (final Fact fact in ref.watch(tourCandidatesProvider))
          tourStopPosition(fact),
      ];
      return <TourSpotChoice>[
        for (final TourStartSpot spot in ref.watch(
          tourStartSpotsProvider(city.slug),
        ))
          if (_storiesAround(spot.start.position, stories) case final int count
              when count > 0)
            (spot: spot, stories: count),
      ]..sort((TourSpotChoice a, TourSpotChoice b) {
        final int byStories = b.stories.compareTo(a.stories);
        return byStories != 0 ? byStories : a.spot.id.compareTo(b.spot.id);
      });
    });

int _storiesAround(MapPosition at, List<MapPosition> stories) => stories
    .where(
      (MapPosition story) => at.distanceInMetersTo(story) <= _spotReachInMeters,
    )
    .length;

/// Die drei nächsten Startpunkte zu einem, an dem es nicht reichte. Nur mit
/// genug Geschichten für einen Rundgang, sonst käme dieselbe Absage noch
/// einmal.
final tourSpotsNearProvider = Provider.autoDispose
    .family<List<TourSpotChoice>, TourStart>((ref, TourStart from) {
      double distance(TourSpotChoice choice) =>
          choice.spot.start.position.distanceInMetersTo(from.position);
      final List<TourSpotChoice> enough =
          <TourSpotChoice>[
            for (final TourSpotChoice choice in ref.watch(
              tourSpotChoicesProvider,
            ))
              if (choice.stories >= tourMinStops && choice.spot.start != from)
                choice,
          ]..sort(
            (TourSpotChoice a, TourSpotChoice b) =>
                distance(a).compareTo(distance(b)),
          );
      return enough.take(3).toList();
    });

/// Eine Themenroute mit dem, was für diese Person davon übrig ist (R2).
final class ThemedRouteChoice {
  /// Erzeugt die Wahl.
  const ThemedRouteChoice({
    required this.route,
    required this.start,
    required this.stops,
    required this.collected,
  });

  /// Die Route der Redaktion, mit Namen und Beschreibung.
  final ThemedTourRoute route;

  /// Wo sie beginnt und endet.
  final TourStart start;

  /// Die Stopps, die noch zu sammeln sind, in Gehreihenfolge.
  final List<Fact> stops;

  /// So viele sind schon gesammelt.
  final int collected;

  /// „Diese Route kennst du schon“.
  bool get isKnown => stops.isEmpty;
}

/// Die Themenrouten der Stadt, leer solange etwas davon fehlt.
final Provider<List<ThemedRouteChoice>> themedRouteChoicesProvider =
    Provider<List<ThemedRouteChoice>>((ref) {
      final City? city = ref.watch(tourCityProvider);
      if (city == null) {
        return const <ThemedRouteChoice>[];
      }
      final Map<String, TourStart> starts = <String, TourStart>{
        for (final TourStartSpot spot in ref.watch(
          tourStartSpotsProvider(city.slug),
        ))
          spot.id: spot.start,
      };
      final Map<int, Fact> open = <int, Fact>{
        for (final Fact fact in ref.watch(tourCandidatesProvider))
          fact.id.value: fact,
      };
      final Set<FactId> collected = ref.watch(collectedFactsProvider).toSet();
      final List<ThemedRouteChoice> choices = <ThemedRouteChoice>[];
      for (final ThemedTourRoute route
          in ref.watch(themedTourRoutesProvider(city.slug)).value ??
              const <ThemedTourRoute>[]) {
        final TourStart? start = starts[route.startId];
        final ThemedRouteChoice? choice = start == null
            ? null
            : ThemedRouteChoice(
                route: route,
                start: start,
                stops: <Fact>[for (final int id in route.factIds) ?open[id]],
                collected: route.factIds
                    .where((int id) => collected.contains(FactId(id)))
                    .length,
              );
        // Kennt die App keinen der Fakten, etwa weil sie noch laden, gibt es
        // nichts zu zeigen.
        if (choice != null && choice.stops.length + choice.collected > 0) {
          choices.add(choice);
        }
      }
      return choices;
    });
