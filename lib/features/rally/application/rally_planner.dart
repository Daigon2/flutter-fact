/// Eine Rallye planen, Frage für Frage (R14, J240).
///
/// Hier steht nur, welche Frage dran ist und was sich zurücknehmen lässt. Der
/// Plan selbst liegt in [planDraftsProvider] und übersteht das Schließen.
library;

import 'dart:async';

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_editing.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/plan_suggester.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'rally_planner_stations.dart';

/// Was das Blatt zeigt.
enum PlannerStep {
  /// „Was ist der Anlass?“
  occasion,

  /// „Wie viele kommen?“
  people,

  /// „Wo trefft ihr euch?“
  place,

  /// Eine Adresse suchen.
  search,

  /// Auf der Karte zeigen.
  pin,

  /// „Wann trefft ihr euch?“
  when,

  /// „Wie lange soll es dauern?“
  duration,

  /// Der fertige Vorschlag.
  overview,

  /// Wie die Rallye heißt.
  title,

  /// Wer ein Handy braucht.
  phones,

  /// Alle Stationen.
  stations,

  /// Eine davon.
  station,

  /// Ein anderer Ort für sie.
  swap,

  /// Eine weitere aussuchen.
  add,

  /// Selbst auf die Karte zeigen.
  spot,

  /// Wie dieser Ort heißt.
  spotName,

  /// „Was willst du wissen?“
  own,

  /// „Wie antworten die Teams?“
  answer,

  /// „Was ist richtig?“
  solution,

  /// Hinweis und Auflösung zur eigenen Frage.
  tip,

  /// Ein Text für die Teams.
  words,

  /// Eine Nachricht für danach.
  note,

  /// So sehen es die Teams.
  preview,

  /// Gespeichert, und wie es weitergeht.
  done,
}

/// So viele Leute stehen am Regler, bevor ihn jemand anfasst.
const int plannerPeople = 12;

/// Weniger sind keine Rallye mit Teams, dafür gibt es die schnelle Runde.
const int plannerFewestPeople = 4;

/// Wo der Planer steht.
final class RallyPlanner {
  /// Erzeugt den Stand.
  const RallyPlanner({
    required this.key,
    this.step = PlannerStep.occasion,
    this.isEditing = false,
    this.station,
    this.past = const <RallyPlan>[],
    this.refused,
    this.isLoading = false,
    this.failure,
  });

  /// Der Entwurf in [planDraftProvider].
  final String key;

  /// Was das Blatt zeigt.
  final PlannerStep step;

  /// Kam die Frage aus der Übersicht? Dann geht es dorthin zurück.
  final bool isEditing;

  /// Welche Station gemeint ist, ab 1.
  final int? station;

  /// Frühere Fassungen, die jüngste zuletzt.
  final List<RallyPlan> past;

  /// Ein Treffpunkt, um den es zu wenig gibt, und wie viele Stationen es wären.
  final ({OwnPlace place, int stations})? refused;

  /// Kommt der Plan noch vom Server?
  final bool isLoading;

  /// Warum er nicht kam.
  final RallyFailure? failure;

  /// Lässt sich etwas zurücknehmen?
  bool get canUndo => past.isNotEmpty;

  RallyPlanner _to(
    PlannerStep step, {
    bool? isEditing,
    int? station,
    List<RallyPlan>? past,
    ({OwnPlace place, int stations})? refused,
  }) => RallyPlanner(
    key: key,
    step: step,
    isEditing: isEditing ?? this.isEditing,
    station: station,
    past: past ?? this.past,
    refused: refused,
  );
}

/// Der Planer. Mit der Seite geht nur er zu, der Entwurf bleibt.
final NotifierProvider<RallyPlannerNotifier, RallyPlanner>
rallyPlannerProvider =
    NotifierProvider.autoDispose<RallyPlannerNotifier, RallyPlanner>(
      RallyPlannerNotifier.new,
    );

/// Führt [rallyPlannerProvider].
class RallyPlannerNotifier extends Notifier<RallyPlanner> with _StationEditing {
  @override
  RallyPlanner build() => const RallyPlanner(key: '', isLoading: true);

  PlanDraftsNotifier get _drafts => ref.read(planDraftsProvider.notifier);

  PlanFacts? get _facts => ref.read(planFactsProvider).value;

  PlanDraft get _draft => _drafts.entryOf(state.key)!.draft;

  @override
  RallyPlan get _plan => _draft.plan;

  @override
  StationFacts get _factsOfPlan => factsFor(_draft, _facts);

  /// Öffnet den Entwurf oder Plan [key], ohne Angabe einen neuen.
  Future<void> open([String? key]) async {
    final DraftEntry? known = key == null ? null : _drafts.entryOf(key);
    if (key == null) {
      _begin();
    } else if (known != null && known.isLocal) {
      state = RallyPlanner(
        key: known.draft.key,
        step: _firstOpen(known.draft),
        isEditing: known.draft.isComplete,
      );
    } else {
      await _load(key);
    }
  }

  void _begin() {
    final PlanHome home = ref.read(planHomeProvider);
    final String key = newOperationId();
    _drafts.open(
      PlanDraft(
        key: key,
        hasStart: false,
        plan: RallyPlan(
          cityId: home.id ?? const CityId(''),
          languageCode: ref.read(appLanguageProvider).code,
          start: OwnPlace(home.center),
        ),
      ),
    );
    state = RallyPlanner(key: key);
  }

  Future<void> _load(String key) async {
    state = RallyPlanner(key: key, isLoading: true);
    try {
      final SavedPlan saved = await ref
          .read(rallyPlansProvider)
          .read(PlanId(key))
          .timeout(
            RoundRules.slowAfter * 2,
            onTimeout: () => throw const RallyOffline(),
          );
      if (ref.mounted) {
        _show(saved);
      }
    } on RallyFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      // Ohne Netz gilt, was die Liste noch weiß. Hat ein anderes Gerät den Plan
      // geändert, fragt die App beim Speichern.
      final SavedPlan? listed = failure is RallyOffline
          ? ref
                .read(allPlansProvider)
                .value
                ?.where((SavedPlan each) => each.id.value == key)
                .firstOrNull
          : null;
      if (listed == null) {
        state = RallyPlanner(key: key, failure: failure);
      } else {
        _show(listed);
      }
    }
  }

  void _show(SavedPlan saved) {
    _drafts.open(PlanDraft.of(saved));
    state = RallyPlanner(
      key: _drafts.entryOf(saved.id.value)!.draft.key,
      step: PlannerStep.overview,
      isEditing: true,
    );
  }

  /// Wo es bei einem angefangenen Entwurf weitergeht.
  static PlannerStep _firstOpen(PlanDraft draft) => draft.isComplete
      ? PlannerStep.overview
      : draft.plan.occasion == null
      ? PlannerStep.occasion
      : draft.plan.settings.people == null
      ? PlannerStep.people
      : !draft.hasStart
      ? PlannerStep.place
      : PlannerStep.when;

  /// Beantwortet den Anlass. [titleOf] schlägt einen Namen vor, solange niemand
  /// selbst einen geschrieben hat.
  void chooseOccasion(
    PlanOccasion occasion, {
    required String Function(PlanOccasion occasion) titleOf,
  }) {
    final RallyPlan plan = _plan;
    final PlanOccasion? before = plan.occasion;
    final bool isOwnTitle =
        plan.title.isNotEmpty &&
        (before == null || plan.title != titleOf(before));
    // Eine Schulklasse bleibt eine Schulklasse, wenn sich nichts ändert.
    final RallyPlan next = plan.copyWith(
      occasion: occasion,
      audience: occasion == before ? null : occasion.audience,
      title: isOwnTitle ? null : titleOf(occasion),
    );
    if (!state.isEditing) {
      _change(next);
      _go(PlannerStep.people);
    } else if (next.audience == plan.audience) {
      _change(next, isUndoable: true);
      _go(PlannerStep.overview);
    } else {
      _suggest(next, isUndoable: true);
      _go(PlannerStep.overview);
    }
  }

  /// So viele kommen etwa. Die Teams richten sich danach.
  void setPeople(int people) => _change(
    _plan.copyWith(
      settings: _plan.settings.copyWith(
        people: people,
        teamCount: teamsFor(people),
      ),
    ),
  );

  /// So viele Teams, unabhängig davon.
  void setTeams(int count) => _change(
    _plan.copyWith(settings: _plan.settings.copyWith(teamCount: count)),
  );

  /// Wie viele Stationen es um [at] für diese Rallye gäbe.
  int stationsAt(RoundPoint at) => _suggestedAt(at).$2.length;

  (CityId?, List<PlanStation>) _suggestedAt(RoundPoint at) {
    final PlanFacts? facts = _facts;
    final CityId? city = facts?.cityAt(at);
    return (
      city,
      city == null
          ? const <PlanStation>[]
          : suggestStations(
              _plan.copyWith(cityId: city, start: OwnPlace(at)),
              facts!.inCity(city),
            ),
    );
  }

  /// Bekäme ein gespeicherter Weg mit [place] andere Stationen? Dann fragt die
  /// Seite vorher (J338).
  bool replacesSavedWay(OwnPlace place) {
    if (!state.isEditing || !_draft.isSaved || _facts == null) {
      return false;
    }
    final (CityId? city, List<PlanStation> stations) = _suggestedAt(
      place.point,
    );
    final RallyPlan wish = _plan.copyWith(cityId: city, start: place);
    return stations.length >= PlanRules.fewStations &&
        _plan.copyWith(stations: _keepingOwn(wish, stations).stations) != _plan;
  }

  /// Dort treffen sich alle. Gibt es ringsum zu wenig, bleibt die Frage offen.
  void choosePlace(OwnPlace place) {
    final OwnPlace named = OwnPlace(
      place.point,
      name: _cut(RoundName.clean(place.name)),
    );
    if (_facts == null) {
      _change(_plan.copyWith(start: named), hasStart: true);
      _go(PlannerStep.when);
      return;
    }
    final (CityId? city, List<PlanStation> stations) = _suggestedAt(
      named.point,
    );
    final RallyPlan wish = _plan.copyWith(cityId: city, start: named);
    if (stations.length < PlanRules.fewStations) {
      state = state._to(
        PlannerStep.place,
        refused: (place: named, stations: stations.length),
      );
    } else if (state.isEditing) {
      _change(_keepingOwn(wish, stations), isUndoable: true);
      _go(PlannerStep.overview);
    } else {
      _change(wish, hasStart: true);
      _go(PlannerStep.when);
    }
  }

  /// Wann, `null` heißt: steht noch nicht fest.
  void chooseAppointment(RoundAppointment? appointment) => _change(
    _plan.copyWith(
      settings: _plan.settings.copyWith(appointment: () => appointment),
    ),
  );

  /// Etwa so lange. Beim Ziehen am Regler baut sich der Weg jedes Mal neu.
  void setDuration(PlanDuration duration) {
    if (duration != _plan.duration || _plan.stations.isEmpty) {
      _suggest(_plan.copyWith(duration: duration));
    }
  }

  /// Wer ein Handy braucht.
  void chooseNaming(RoundNaming naming) {
    _change(_plan.copyWith(settings: _plan.settings.copyWith(naming: naming)));
    _go(PlannerStep.overview);
  }

  /// Wie die Rallye heißt.
  void retitle(String title) {
    _change(_plan.copyWith(title: RoundName.clean(title)));
    _go(PlannerStep.overview);
  }

  /// „Weiter“.
  void next() {
    if (state.isEditing) {
      _rememberEdit();
      _go(PlannerStep.overview);
      return;
    }
    switch (state.step) {
      case PlannerStep.people:
        if (_plan.settings.people == null) {
          setPeople(plannerPeople);
        }
        _go(PlannerStep.place);
      case PlannerStep.when:
        _suggest(_plan);
        _go(PlannerStep.duration);
      case PlannerStep.duration:
        _go(PlannerStep.overview);
      default:
        break;
    }
  }

  /// Zurück zur Frage davor, `false`, wenn es keine gibt.
  bool back() {
    final PlannerStep? before = switch (state.step) {
      PlannerStep.occasion ||
      PlannerStep.people ||
      PlannerStep.place ||
      PlannerStep.when ||
      PlannerStep.duration when state.isEditing => PlannerStep.overview,
      PlannerStep.occasion || PlannerStep.overview || PlannerStep.done => null,
      PlannerStep.people => PlannerStep.occasion,
      PlannerStep.place => PlannerStep.people,
      PlannerStep.search => PlannerStep.place,
      PlannerStep.pin => PlannerStep.search,
      PlannerStep.when => PlannerStep.place,
      PlannerStep.duration => PlannerStep.when,
      PlannerStep.title ||
      PlannerStep.phones ||
      PlannerStep.stations => PlannerStep.overview,
      PlannerStep.station || PlannerStep.add => PlannerStep.stations,
      PlannerStep.spot when state.station == null => PlannerStep.add,
      PlannerStep.spot => PlannerStep.swap,
      PlannerStep.answer => PlannerStep.own,
      PlannerStep.solution => PlannerStep.answer,
      PlannerStep.swap ||
      PlannerStep.spotName ||
      PlannerStep.own ||
      PlannerStep.tip ||
      PlannerStep.words ||
      PlannerStep.note ||
      PlannerStep.preview => PlannerStep.station,
    };
    if (before == null) {
      return false;
    }
    if (state.isEditing) {
      _rememberEdit();
    }
    _go(
      before,
      station: before == PlannerStep.stations || before == PlannerStep.overview
          ? null
          : state.station,
    );
    return true;
  }

  /// Aus der Übersicht zu einer Frage.
  void edit(PlannerStep step) {
    _beforeEdit = _plan;
    state = state._to(step, isEditing: true);
  }

  /// Der Plan, bevor jemand eine Frage aus der Übersicht öffnete. Der Regler
  /// baut die Stationen viele Male neu, zurücknehmen will man das auf einmal.
  RallyPlan? _beforeEdit;

  void _rememberEdit() {
    final RallyPlan? before = _beforeEdit;
    _beforeEdit = null;
    if (before != null && before.duration != _plan.duration) {
      state = state._to(
        state.step,
        station: state.station,
        past: <RallyPlan>[...state.past, before],
      );
    }
  }

  /// Nimmt die letzte Änderung zurück.
  void undo() {
    final List<RallyPlan> past = state.past;
    if (past.isNotEmpty) {
      final List<PlanStation> shown = _plan.stations;
      _drafts.change(state.key, past.last);
      // Die Station, die gerade offen ist, gibt es vielleicht nicht mehr.
      final int? open = state.station;
      final bool isStillThere =
          open == null ||
          open <= past.last.stations.length &&
              past.last.stations.length == shown.length &&
              past.last.stations[open - 1].place == shown[open - 1].place;
      state = state._to(
        isStillThere ? state.step : PlannerStep.stations,
        station: isStillThere ? open : null,
        past: past.sublist(0, past.length - 1),
      );
    }
  }

  /// Speichert auf dem Server. Danach geht jede Änderung von selbst hinaus.
  Future<void> save() async {
    final bool isFirst = !_draft.isSaved;
    await _drafts.save(state.key);
    if (ref.mounted &&
        isFirst &&
        (_drafts.entryOf(state.key)?.draft.isSaved ?? false)) {
      _go(PlannerStep.done);
    }
  }

  /// Bringt den Plan für eine Verabredung auf den Stand des Servers. `null`,
  /// wenn noch etwas fehlt oder im Weg steht, das zeigt dann die Übersicht.
  Future<PlanId?> readyForGuests() async {
    await _drafts.save(state.key);
    final PlanDraft? draft = ref.mounted
        ? _drafts.entryOf(state.key)?.draft
        : null;
    return draft == null || draft.hasChanges ? null : draft.base?.id;
  }

  /// Öffnet eine Kopie, die [title] heißt.
  void copy(String title) {
    follow(_drafts.keepAsNew(state.key, title: title, isCopy: true));
  }

  /// Macht mit dem Entwurf [key] weiter, etwa der Kopie nach einem Konflikt.
  void follow(String key) => state = RallyPlanner(
    key: key,
    step: PlannerStep.overview,
    isEditing: true,
  );

  /// Baut die Stationen neu, sobald Fakten da sind.
  void refresh() {
    if (state.step == PlannerStep.duration && _plan.stations.isEmpty) {
      _suggest(_plan);
    }
  }

  void _suggest(RallyPlan wish, {bool isUndoable = false}) {
    final PlanFacts? facts = _facts;
    if (facts == null) {
      _change(wish, isUndoable: isUndoable);
      return;
    }
    final CityId city = facts.cityAt(wish.start.point) ?? wish.cityId;
    final List<PlanStation> stations = suggestStations(
      wish,
      facts.inCity(city),
    );
    _change(
      _keepingOwn(wish.copyWith(cityId: city), stations),
      isUndoable: isUndoable,
    );
  }

  /// Der Regler schlägt viele Male neu vor. Alles Eigene kommt jedes Mal aus
  /// dem Plan davor, sonst wanderte eine Frage beim Ziehen immer weiter.
  RallyPlan _keepingOwn(RallyPlan wish, List<PlanStation> suggested) => wish
      .copyWith(stations: (_beforeEdit ?? _plan).stations)
      .withSuggested(suggested, _factsOfPlan);

  @override
  void _change(RallyPlan next, {bool isUndoable = false, bool? hasStart}) {
    final RallyPlan before = _plan;
    if (next == before && hasStart == null) {
      return;
    }
    _drafts.change(state.key, next, hasStart: hasStart);
    if (isUndoable) {
      state = state._to(
        state.step,
        station: state.station,
        past: <RallyPlan>[...state.past, before],
      );
    }
  }

  @override
  void _go(PlannerStep step, {int? station}) => state = state._to(
    step,
    station: station,
    isEditing: step == PlannerStep.overview || state.isEditing,
  );
}
