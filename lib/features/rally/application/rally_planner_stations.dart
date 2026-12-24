part of 'rally_planner.dart';

/// Was der Planer mit einer einzelnen Station macht: verschieben, tauschen und
/// das Eigene (R15): Frage, Text, Nachricht und selbst gesetzter Ort.
///
/// Getipptes geht mit jedem Buchstaben in den Entwurf. Wer mitten im Satz
/// angerufen wird, findet ihn danach wieder. Zurücknehmen lässt sich trotzdem
/// alles auf einmal, was in einem Zug entstand.
mixin _StationEditing on Notifier<RallyPlanner> {
  RallyPlan get _plan;
  StationFacts get _factsOfPlan;
  void _change(RallyPlan next, {bool isUndoable});
  void _go(PlannerStep step);

  /// Beginnt gerade ein neuer Zug? Dann merkt sich die nächste Änderung den
  /// Stand davor.
  bool _isFresh = true;

  /// So soll geantwortet werden, sobald die Frage dasteht.
  AnswerKind? _wished;

  /// Siehe [writeEstimate]. Steuert, welcher Vorschlag vorn steht.
  AnswerKind? get wishedKind => _wished;

  PlanStation get _station => _plan.stations[state.station! - 1];

  OwnQuestion? get _own => switch (_station.question) {
    final OwnQuestion own => own,
    _ => null,
  };

  /// Zu Station [no].
  void showStation(int no) =>
      state = state._to(PlannerStep.station, station: no);

  /// Station [no] eine Stelle früher oder später.
  void moveStation(int no, {required bool isEarlier}) {
    final int to = isEarlier ? no - 1 : no + 1;
    if (to >= 1 && to <= _plan.stations.length) {
      _change(_plan.withStationMoved(no, to), isUndoable: true);
      state = state._to(
        state.step,
        station: state.station == no ? to : state.station,
      );
    }
  }

  /// Nimmt Station [no] heraus.
  void removeStation(int no) {
    _change(_plan.withoutStation(no), isUndoable: true);
    _go(PlannerStep.stations);
  }

  /// Station [no] liegt jetzt bei [fact].
  void swapStation(int no, StationFact fact) {
    _change(_plan.withStationAt(no, fact), isUndoable: true);
    showStation(no);
  }

  /// Nimmt [fact] dazu, wo es am wenigsten Umweg macht.
  void addStation(StationFact fact) {
    final (RallyPlan next, int no) = _plan.withStationAdded(fact, _factsOfPlan);
    _change(next, isUndoable: true);
    showStation(no);
  }

  /// Der selbst gesetzte Ort [place], für die offene Station oder als neue.
  /// Danach fragt der Planer, wie er heißt.
  void chooseSpot(OwnPlace place) {
    final OwnPlace named = OwnPlace(
      place.point,
      name: _cut(RoundName.clean(place.name)),
    );
    int? no = state.station;
    if (no == null) {
      final RallyPlan next;
      (next, no) = _plan.withOwnPlaceAdded(named, _factsOfPlan);
      _change(next, isUndoable: true);
    } else {
      _change(_plan.withStationAtOwn(no, named), isUndoable: true);
    }
    _isFresh = false;
    state = state._to(PlannerStep.spotName, station: no);
  }

  /// Öffnet eine Frage zur Station. Was dort geschieht, ist ein Zug.
  void write(PlannerStep step) {
    _isFresh = true;
    _wished = null;
    show(step);
  }

  /// Zu einem Nebenweg derselben Station.
  void show(PlannerStep step) =>
      state = state._to(step, station: state.station);

  /// Schreibt eine Schätzfrage, an der letzten Station, die noch eine Frage von
  /// FACT hat: Dort sitzt schon jemand, der gleich fertig ist.
  void writeEstimate() {
    final List<PlanStation> all = _plan.stations;
    final int free = all.lastIndexWhere((PlanStation s) => !s.isOwn);
    showStation(free < 0 ? all.length : free + 1);
    write(PlannerStep.own);
    _wished = AnswerKind.estimate;
  }

  /// Was wissen will, wer die Rallye plant. [kind] kommt mit einem Vorschlag.
  void writeQuestion(String text, {AnswerKind? kind}) {
    final OwnQuestion old =
        _own ?? const OwnQuestion(question: '', solution: OwnSolution.unset);
    final AnswerKind? as = kind ?? (old.kind == null ? _wished : null);
    _setQuestion(
      old.copyWith(
        question: text.trim(),
        solution: as == null ? null : old.solution.as(as),
      ),
    );
  }

  /// „Weiter“ nach der Frage. Steht schon fest, wie geantwortet wird, geht es
  /// gleich zur Lösung.
  void toSolution() =>
      show(_own?.kind == null ? PlannerStep.answer : PlannerStep.solution);

  /// Wie die Teams antworten.
  void chooseKind(AnswerKind kind) {
    if (_own case final OwnQuestion own) {
      _setQuestion(own.copyWith(solution: own.solution.as(kind)));
      show(PlannerStep.solution);
    }
  }

  /// Was richtig ist.
  void writeSolution(OwnSolution solution) {
    if (_own case final OwnQuestion own) {
      _setQuestion(own.copyWith(solution: solution));
    }
  }

  /// Ein Hinweis unterwegs und die Auflösung danach.
  void writeTip({String? hint, String? explanation}) {
    if (_own case final OwnQuestion own) {
      _setQuestion(
        own.copyWith(hint: hint?.trim(), explanation: explanation?.trim()),
      );
    }
  }

  /// Eine leere Frage ist keine: Dann steht wieder die von FACT da.
  void _setQuestion(OwnQuestion next) => _edit(
    (PlanStation station) => station.copyWith(
      question: () => next.isBlank ? _questionWithout(station) : next,
    ),
  );

  PlanQuestion? _questionWithout(PlanStation station) =>
      station.isTextOnly ? null : _factQuestion(station);

  PlanQuestion? _factQuestion(PlanStation station) => switch (station.place) {
    FactPlace(:final int factId) => switch (_factsOfPlan(factId)) {
      null => null,
      final StationFact fact => factQuestionAt(fact),
    },
    OwnPlace() => null,
  };

  /// Gibt es an der offenen Station eine Frage von FACT zum Zurücknehmen?
  bool get hasFactQuestion => _factQuestion(_station) != null;

  /// Wieder die Frage von FACT.
  void takeFactQuestion() {
    _isFresh = true;
    _edit(
      (PlanStation station) =>
          station.copyWith(question: () => _factQuestion(station)),
    );
  }

  /// Keine Frage, dafür ein Text.
  void dropQuestion() {
    write(PlannerStep.words);
    _edit((PlanStation station) => station.copyWith(question: () => null));
  }

  /// Was die Teams an der Station lesen.
  void writeWords(String text) =>
      _edit((PlanStation station) => station.copyWith(text: text.trim()));

  /// Was sie erst danach lesen.
  void writeNote(String text) =>
      _edit((PlanStation station) => station.copyWith(playerNote: text.trim()));

  /// Wie der selbst gesetzte Ort heißt.
  void renameSpot(String name) => _edit(
    (PlanStation station) => switch (station.place) {
      OwnPlace(:final RoundPoint point) => station.copyWith(
        place: OwnPlace(point, name: _cut(RoundName.clean(name))),
      ),
      FactPlace() => station,
    },
  );

  void _edit(PlanStation Function(PlanStation station) change) {
    final RallyPlan before = _plan;
    _change(before.withStation(state.station!, change), isUndoable: _isFresh);
    _isFresh = _isFresh && identical(before, _plan);
  }
}

String _cut(String name) => name.runes.length <= PlanRules.maxPlaceName
    ? name
    : String.fromCharCodes(name.runes.take(PlanRules.maxPlaceName));
