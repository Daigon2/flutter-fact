/// Einen Rundgang einrichten, Frage für Frage: Lust, Start, Zeit, dann die
/// Übersicht (`docs/rebuild/p133-einrichten.md`, Abschnitt 4).
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_candidates.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_first_choice.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Regler geht von hier bis [tourLongestMinutes]. Ein gespeicherter
/// Vorschlag darf kürzer sein.
const int tourShortestMinutes = 40;

/// So oft rechnet der Regler beim Ziehen höchstens.
const Duration tourDraftPause = Duration(milliseconds: 120);

/// So nah liegen zwei eigene Standorte, dass „hier“ noch dasselbe heißt.
const double _sameSpotInMeters = 150;

/// Welches Blatt offen ist.
enum TourStep {
  /// „Worauf hast du Lust?“
  wish,

  /// „Wo geht’s los?“
  start,

  /// Ein Ort oder eine Adresse als Start.
  search,

  /// Der Start auf der Karte.
  pin,

  /// „Wie viel Zeit hast du?“
  minutes,

  /// „Dein Rundgang“.
  overview,

  /// Stopps herausnehmen.
  stops,
}

/// Die Antworten und das offene Blatt.
final class TourPlanning {
  /// Erzeugt den Zustand.
  const TourPlanning({
    this.step = TourStep.wish,
    this.isEditing = false,
    this.minutes = 60,
    this.wantsHighlights = false,
    this.topics = const <FactTopic>{},
    this.start,
    this.startName,
    this.draft,
    this.isDragging = false,
    this.asked,
    this.hasEdits = false,
    this.allWasCollected = false,
    this.focus,
    this.leftOut = 0,
  });

  /// Das offene Blatt.
  final TourStep step;

  /// Ob es aus der Übersicht aufging und dorthin zurückführt.
  final bool isEditing;

  /// Die gewünschte Zeit.
  final int minutes;

  /// Ob Highlights gewählt sind.
  final bool wantsHighlights;

  /// Die gewünschten Themen. Ist auch [wantsHighlights] aus, heißt leer alles.
  final Set<FactTopic> topics;

  /// Wo es losgeht, `null` bis zur Antwort.
  final TourStart? start;

  /// Wie ein gesuchter Ort oder Kartenpunkt heißt. Lebt nur hier: der
  /// Suchtext wird nie gespeichert.
  final String? startName;

  /// Was der Planer zu den Antworten sagt, noch nicht gespeichert. `null`
  /// heißt: Es gilt der Vorschlag, falls es einen gibt.
  final TourProposal? draft;

  /// Ob gerade jemand am Regler zieht. So lange weiß [draft] nicht, ab wann es
  /// reichte.
  final bool isDragging;

  /// Die neue Route, die auf ein Ja wartet, weil sie [hasEdits] überschriebe.
  final TourPlan? asked;

  /// Ob jemand Stopps herausgenommen hat.
  final bool hasEdits;

  /// Ob beim Losgehen alles schon gesammelt war. Dann steht hier eine neue
  /// Route, und die Übersicht sagt es.
  final bool allWasCollected;

  /// Der Stopp, den die Karte gerade zeigt.
  final FactId? focus;

  /// So viele Stopps fielen beim Losgehen heraus, weil sie schon gesammelt
  /// waren.
  final int leftOut;

  /// Eine Kopie. [draft], [isDragging], [asked], [allWasCollected] und [focus]
  /// gelten nur bis zur nächsten Änderung.
  TourPlanning copyWith({
    TourStep? step,
    bool? isEditing,
    int? minutes,
    bool? wantsHighlights,
    Set<FactTopic>? topics,
    TourProposal? draft,
    bool isDragging = false,
    TourPlan? asked,
    bool? hasEdits,
    bool allWasCollected = false,
    FactId? focus,
  }) => TourPlanning(
    step: step ?? this.step,
    isEditing: isEditing ?? this.isEditing,
    minutes: minutes ?? this.minutes,
    wantsHighlights: wantsHighlights ?? this.wantsHighlights,
    topics: topics ?? this.topics,
    start: start,
    startName: startName,
    draft: draft,
    isDragging: isDragging,
    asked: asked,
    hasEdits: hasEdits ?? this.hasEdits,
    allWasCollected: allWasCollected,
    focus: focus,
    leftOut: leftOut,
  );

  /// Eine Kopie mit anderem Startpunkt.
  TourPlanning startingAt(TourStart start, {String? name}) => TourPlanning(
    step: step,
    isEditing: isEditing,
    minutes: minutes,
    wantsHighlights: wantsHighlights,
    topics: topics,
    start: start,
    startName: name,
    hasEdits: hasEdits,
    leftOut: leftOut,
  );

  /// Ob [plan] aus genau diesen Antworten entstand.
  bool isWishOf(TourPlan plan) =>
      minutes == plan.minutes &&
      wantsHighlights == plan.highlights.isNotEmpty &&
      topics.length == plan.topics.length &&
      topics.containsAll(plan.topics) &&
      start == plan.start;
}

/// Alles, was eine Antwort oder eine Route ändern kann, wenn Geschichten
/// dazukommen oder wegfallen.
///
/// Zusammen in einem Provider: Wer nur auf einen davon hörte, läse die anderen
/// noch auf dem alten Stand.
final Provider<Object> _basisProvider = Provider<Object>(
  (ref) => (
    ref.watch(tourCityProvider),
    ref.watch(tourCandidatesProvider),
    ref.watch(tourHighlightIdsProvider),
    ref.watch(tourOffersHighlightsProvider),
    ref.watch(tourTopicsProvider),
  ),
);

/// Ob das Blatt offen ist.
///
/// Neben [TourPlanning], weil ein Wechsel des Kontos die Antworten verwirft,
/// das Blatt aber offen lässt.
final NotifierProvider<TourSheetOpen, bool> tourSheetOpenProvider =
    NotifierProvider<TourSheetOpen, bool>(TourSheetOpen.new);

/// Siehe [tourSheetOpenProvider].
class TourSheetOpen extends Notifier<bool> {
  @override
  bool build() => false;

  /// Merkt sich, ob es offen ist.
  void set({required bool isOpen}) => state = isOpen;
}

/// Besitzer von [TourPlanning].
class TourPlanningNotifier extends Notifier<TourPlanning> {
  /// Ob Highlights und Themen noch von allein gewählt werden dürfen. Nach der
  /// ersten eigenen Wahl nicht mehr, bis der nächste Rundgang ansteht.
  bool _isFirstChoiceDue = true;

  /// Die Übersicht, bevor jemand eine Antwort ändern wollte.
  TourPlanning? _before;

  /// Läuft, bis der Regler wieder rechnen darf.
  Timer? _pause;

  @override
  TourPlanning build() {
    // Ein anderes Konto fängt von vorn an (F9).
    ref.watch(tourAccountProvider);
    _isFirstChoiceDue = true;
    _before = null;
    _pause = null;
    ref
      ..onDispose(() => _pause?.cancel())
      ..listen<ActiveTour?>(activeTourProvider, _onTour)
      ..listen(_basisProvider, (_, _) {
        if (state.step == TourStep.wish) {
          _chooseFirst();
        } else if (state.step == TourStep.minutes && !state.isDragging) {
          _refreshDraft();
        }
      });
    return const TourPlanning();
  }

  void _onTour(ActiveTour? previous, ActiveTour? next) {
    if (previous is TourWaiting &&
        next is TourProposed &&
        state.step == TourStep.wish &&
        _isFirstChoiceDue) {
      // Der gespeicherte Vorschlag ist erst jetzt da, die Fakten luden noch.
      _showProposal(next.plan);
    } else if (next is! TourProposed &&
        (state.isEditing ||
            state.step == TourStep.overview ||
            state.step == TourStep.stops)) {
      state = state.copyWith(step: TourStep.wish, isEditing: false);
    }
  }

  TourPlan? get _proposed => switch (ref.read(activeTourProvider)) {
    TourProposed(:final TourPlan plan) => plan,
    _ => null,
  };

  /// Das Blatt geht auf, bei der ersten Frage. Liegt schon ein Vorschlag da,
  /// gelten seine Antworten, und die Übersicht ist gleich zu sehen.
  void open() {
    ref.read(tourSheetOpenProvider.notifier).set(isOpen: true);
    _pause?.cancel();
    _pause = null;
    if (_proposed case final TourPlan plan) {
      _showProposal(plan);
    } else {
      state = state.copyWith(step: TourStep.wish, isEditing: false);
      _chooseFirst();
    }
  }

  /// Das Blatt ist zu. Die Antworten bleiben, wie sie sind (F8).
  void close() => ref.read(tourSheetOpenProvider.notifier).set(isOpen: false);

  void _showProposal(TourPlan plan) {
    _isFirstChoiceDue = false;
    state = _wishOf(plan);
  }

  /// Die Übersicht zu [plan].
  TourPlanning _wishOf(TourPlan plan) => TourPlanning(
    step: TourStep.overview,
    minutes: plan.minutes,
    wantsHighlights: plan.highlights.isNotEmpty,
    topics: plan.topics,
    start: plan.start,
    startName: <TourPlanning?>[_before, state]
        .where((TourPlanning? wish) => wish?.start == plan.start)
        .firstOrNull
        ?.startName,
    hasEdits: state.hasEdits || plan.removed.isNotEmpty,
  );

  /// Wählt vor, was [tourFirstChoice] sagt. Danach fällt nur noch weg, was die
  /// Stadt nicht mehr hergibt: Dessen Feld fehlt, es ließe sich also nicht mehr
  /// abwählen.
  ///
  /// Nur bei offenem Blatt und in einer Stadt: Vorher stehen Ort und
  /// Geschichten noch nicht fest, und neben der Stadt gäbe es gar keine Felder.
  void _chooseFirst() {
    if (!ref.read(tourSheetOpenProvider) ||
        ref.read(tourCityProvider) == null ||
        !ref.read(allFactsProvider).hasValue ||
        // Ein wiederhergestellter Vorschlag bringt seine Antworten mit.
        ref.read(activeTourProvider) is TourProposed) {
      return;
    }
    if (_isFirstChoiceDue) {
      _isFirstChoiceDue = false;
      final TourFirstChoice first = tourFirstChoice(ref);
      state = state.copyWith(
        wantsHighlights: first.wantsHighlights,
        topics: first.topics,
      );
      return;
    }
    final Set<FactTopic> left = state.topics.intersection(
      ref.read(tourTopicsProvider).toSet(),
    );
    final bool wantsHighlights =
        state.wantsHighlights && ref.read(tourOffersHighlightsProvider);
    if (left.length != state.topics.length ||
        wantsHighlights != state.wantsHighlights) {
      state = state.copyWith(
        topics: left,
        wantsHighlights: wantsHighlights,
        asked: state.asked,
      );
    }
  }

  /// Wählt Highlights an oder ab.
  void toggleHighlights() {
    _isFirstChoiceDue = false;
    state = state.copyWith(wantsHighlights: !state.wantsHighlights);
  }

  /// Wählt ein Thema an oder ab.
  void toggleTopic(FactTopic topic) {
    _isFirstChoiceDue = false;
    state = state.copyWith(
      topics: state.topics.contains(topic)
          ? state.topics.difference(<FactTopic>{topic})
          : <FactTopic>{...state.topics, topic},
    );
  }

  /// „Weiter“, aus der Übersicht heraus „Fertig“.
  void next() {
    switch (state.step) {
      case TourStep.wish when !state.isEditing:
        state = state.copyWith(step: TourStep.start);
      case TourStep.wish:
        _finish();
      case TourStep.minutes:
        _finishMinutes();
      case TourStep.stops:
        state = state.copyWith(step: TourStep.overview, isEditing: false);
      case TourStep.start ||
          TourStep.search ||
          TourStep.pin ||
          TourStep.overview:
        // Dort antwortet, wer etwas antippt.
        break;
    }
  }

  /// Ein Blatt zurück. Was jemand aus der Übersicht heraus ändern wollte, gilt
  /// dann nicht.
  void back() {
    switch (state.step) {
      case TourStep.search:
        state = state.copyWith(step: TourStep.start);
      case TourStep.pin:
        state = state.copyWith(step: TourStep.search);
      case TourStep.stops:
        state = state.copyWith(step: TourStep.overview, isEditing: false);
      case _ when state.isEditing:
        _restore();
      case TourStep.overview:
        _before = state;
        _showMinutes(state);
      case TourStep.minutes:
        state = state.copyWith(step: TourStep.start);
      case TourStep.start || TourStep.wish:
        state = state.copyWith(step: TourStep.wish);
    }
  }

  /// Öffnet eine Antwort aus der Übersicht.
  void edit(TourStep step) {
    // Zwei Zeilen im selben Bild angetippt: Die erste zählt.
    if (state.step != TourStep.overview) {
      return;
    }
    _before = state;
    final TourPlanning wish = state.copyWith(isEditing: true);
    if (step == TourStep.minutes) {
      _showMinutes(wish);
    } else {
      state = wish.copyWith(step: step);
    }
  }

  void _restore() {
    final TourPlanning? before = _before;
    if (_proposed case final TourPlan plan) {
      state = before != null && before.isWishOf(plan)
          ? before.copyWith(step: TourStep.overview, isEditing: false)
          : _wishOf(plan);
    }
  }

  /// Öffnet die Suche nach einem Start.
  void openSearch() => state = state.copyWith(step: TourStep.search);

  /// Öffnet die Nadel.
  void openPin() => state = state.copyWith(step: TourStep.pin);

  /// Beginnt am eigenen Standort, wenn die Ortung taugt.
  void chooseOwn() {
    final TourFix? fix = ref.read(tourFixProvider);
    if (fix == null || !fix.canStartAt(ref.read(tourClockProvider)())) {
      return;
    }
    final TourStart? known = _proposed?.start;
    final bool isSame =
        known != null &&
        known.kind == TourStartKind.own &&
        fix.position.distanceInMetersTo(known.position) <= _sameSpotInMeters;
    choose(isSame ? known : fix.asStart);
  }

  /// Beginnt bei [start].
  void choose(TourStart start, {String? name}) {
    state = state.startingAt(start, name: name);
    if (state.isEditing) {
      _finish();
    } else {
      _showMinutes(state);
    }
  }

  /// Öffnet die Zeitfrage. Passt der Vorschlag noch zu den Antworten, ist er zu
  /// sehen, sonst entsteht gleich eine Route.
  void _showMinutes(TourPlanning wish) {
    state = wish.copyWith(
      step: TourStep.minutes,
      minutes: _proposed == null ? _onSlider(wish.minutes) : null,
      draft: _changeOf(wish),
    );
  }

  static int _onSlider(int minutes) =>
      minutes.clamp(tourShortestMinutes, tourLongestMinutes);

  /// Die Zeit unter dem Finger. Die Route folgt höchstens alle
  /// [tourDraftPause].
  void setMinutes(int minutes) {
    state = state.copyWith(
      minutes: _onSlider(minutes),
      draft: state.draft,
      isDragging: true,
    );
    // Erst nach dem Rechnen neu gestellt: Auf einem langsamen Gerät bleibt so
    // zwischen zwei Rechnungen immer Zeit zum Zeichnen.
    _pause ??= Timer(tourDraftPause, () {
      _pause = null;
      if (state.isDragging) {
        state = state.copyWith(
          draft: _changeOf(state, triesLonger: false),
          isDragging: true,
        );
      }
    });
  }

  /// Der Regler ist los. Wer ihn nur berührt hat, behält seinen Vorschlag samt
  /// herausgenommener Stopps.
  void finishMinutes() {
    _pause?.cancel();
    _pause = null;
    final TourPlanning wish = state.copyWith(minutes: _onSlider(state.minutes));
    state = wish.copyWith(draft: _changeOf(wish));
  }

  void _refreshDraft() {
    if (state.draft != null || _proposed == null) {
      // Die Frage „Neu planen?“ bleibt dabei offen.
      state = state.copyWith(draft: _draftOf(state), asked: state.asked);
    }
  }

  void _finishMinutes() {
    if (state.isDragging) {
      finishMinutes();
    }
    switch (state.draft) {
      case TourPlanned(:final TourPlan plan):
        _save(plan);
      case TooFewStories():
        break;
      case null:
        if (_proposed != null) {
          state = state.copyWith(step: TourStep.overview, isEditing: false);
        }
    }
  }

  /// Die geänderte Antwort gilt. Ergibt sie keinen Rundgang, sagt die Zeitfrage
  /// warum.
  void _finish() {
    if (_proposed case final TourPlan plan when state.isWishOf(plan)) {
      state = state.copyWith(step: TourStep.overview, isEditing: false);
      return;
    }
    switch (_draftOf(state)) {
      case TourPlanned(:final TourPlan plan):
        _save(plan);
      case final TourProposal? none:
        state = state.copyWith(step: TourStep.minutes, draft: none);
    }
  }

  /// Merkt [plan], oder fragt vorher, wenn dabei geänderte Stopps verloren
  /// gingen (K12).
  void _save(TourPlan plan) {
    if (state.hasEdits && _proposed != null) {
      state = state.copyWith(draft: state.draft, asked: plan);
      return;
    }
    _propose(plan);
  }

  void _propose(TourPlan plan, {bool allWasCollected = false}) {
    ref.read(activeTourProvider.notifier).propose(plan);
    _rememberChoice();
    state = state.copyWith(
      step: TourStep.overview,
      isEditing: false,
      hasEdits: false,
      allWasCollected: allWasCollected,
    );
  }

  /// „Neu planen“ auf die Frage aus [TourPlanning.asked]. Gerechnet wird noch
  /// einmal, inzwischen kann eine Geschichte weggefallen sein.
  void acceptAsked() {
    if (state.asked != null) {
      _planAnew();
    }
  }

  /// Ergibt es keinen Rundgang, sagt die Zeitfrage warum.
  void _planAnew({bool allWasCollected = false}) {
    switch (_draftOf(state)) {
      case TourPlanned(:final TourPlan plan):
        _propose(plan, allWasCollected: allWasCollected);
      case final TourProposal? none:
        state = state.copyWith(step: TourStep.minutes, draft: none);
    }
  }

  /// „Stopps behalten“: Stopps und alte Antworten bleiben.
  void declineAsked() {
    if (state.asked != null) {
      _restore();
    }
  }

  /// Was [wish] am Vorschlag ändert, `null`, wenn er dazu noch passt.
  TourProposal? _changeOf(TourPlanning wish, {bool triesLonger = true}) =>
      switch (_proposed) {
        final TourPlan known
            when wish.isWishOf(known) && _hasFreeStops(known) =>
          null,
        _ => _draftOf(wish, triesLonger: triesLonger),
      };

  /// Ob an [plan] noch etwas zu sammeln ist. Sonst ginge damit niemand los.
  bool _hasFreeStops(TourPlan plan) {
    final Set<FactId> stops = <FactId>{
      for (final Fact stop in plan.stops) stop.id,
    };
    return ref
        .read(tourCandidatesProvider)
        .any((Fact fact) => stops.contains(fact.id));
  }

  /// Was der Planer zu [wish] sagt. `null` ohne Startpunkt oder Fakten.
  TourProposal? _draftOf(TourPlanning wish, {bool triesLonger = true}) {
    final TourStart? start = wish.start;
    if (start == null || !ref.read(allFactsProvider).hasValue) {
      return null;
    }
    return planTour(
      TourWish(
        start: start,
        minutes: wish.minutes,
        topics: wish.topics,
        highlights: wish.wantsHighlights
            ? ref.read(tourHighlightIdsProvider)
            : const <FactId>{},
      ),
      ref.read(tourCandidatesProvider),
      triesLonger: triesLonger,
    );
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
    edit(TourStep.start);
    chooseOwn();
    if (state.step == TourStep.start) {
      _restore();
    }
  }

  /// Zeigt den Stopp [id] auf der Karte.
  void focus(FactId id) => state = state.copyWith(focus: id);

  /// Geht los. Ist inzwischen alles gesammelt, entsteht stattdessen eine neue
  /// Route, und die Übersicht sagt es.
  void setOff() {
    final TourSetOff result = ref.read(activeTourProvider.notifier).setOff();
    if (result.started) {
      state = TourPlanning(leftOut: result.alreadyCollected);
      _before = null;
      _isFirstChoiceDue = true;
    } else if (result.alreadyCollected > 0) {
      _before = state;
      _planAnew(allWasCollected: true);
    }
  }

  /// Nimmt einen Stopp heraus, bis [tourMinStops] übrig sind.
  void remove(FactId id) {
    if (_proposed case final TourPlan plan) {
      final TourPlan next = withoutTourStop(plan, id);
      if (!identical(next, plan)) {
        ref.read(activeTourProvider.notifier).propose(next);
        state = state.copyWith(hasEdits: true);
      }
    }
  }
}

/// Die Antworten und das offene Blatt.
final NotifierProvider<TourPlanningNotifier, TourPlanning>
tourPlanningProvider = NotifierProvider<TourPlanningNotifier, TourPlanning>(
  TourPlanningNotifier.new,
);
