part of 'in_memory_rally_server.dart';

/// Ein gespeicherter Plan.
final class _Plan {
  _Plan(this.id, this.owner, this.content, this.savedAt);

  final PlanId id;
  final RallyPerson owner;

  RallyPlan content;
  int version = 1;
  DateTime savedAt;
}

/// Welche Fassung eines Plans durch eine Kennung entstand.
final class _PlanReceipt extends _Receipt {
  const _PlanReceipt(super.payload, this.plan, this.version);

  final PlanId plan;
  final int version;
}

/// Die Pläne. Reihenfolge der Prüfungen wie bei der Runde: Quittung, Konto,
/// eigener Plan?, Fassung, Inhalt.
extension on InMemoryRallyServer {
  List<SavedPlan> _plansOf(RallyPerson person, String languageCode) {
    _requireOpenAccount(person, registered: true);
    // Später Gespeichertes steht hinten, auch bei gleicher Uhrzeit.
    return List<SavedPlan>.unmodifiable(<SavedPlan>[
      for (final _Plan plan in _plans.reversed)
        if (identical(plan.owner, person)) _savedPlan(plan, languageCode),
    ]);
  }

  _Plan _ownPlan(RallyPerson person, PlanId id) {
    _requireOpenAccount(person, registered: true);
    for (final _Plan plan in _plans) {
      if (plan.id == id && identical(plan.owner, person)) {
        return plan;
      }
    }
    throw const PlanNotFound();
  }

  _Plan _createPlan(RallyPerson person, RallyPlan content, String operationId) {
    final Object payload = ('create plan', content);
    if (_receiptOf(person, operationId, payload)
        case final _PlanReceipt receipt) {
      return _replayedPlan(person, receipt);
    }
    _requireOpenAccount(person, registered: true);
    return _addPlan(person, content, operationId, payload);
  }

  _Plan _addPlan(
    RallyPerson person,
    RallyPlan content,
    String operationId,
    Object payload,
  ) {
    if (_plans.where((_Plan p) => identical(p.owner, person)).length >=
        PlanRules.maxPlans) {
      throw const PlanLimit();
    }
    _checkContent(content);
    final _Plan plan = _Plan(PlanId(_newId()), person, content, now);
    _plans.add(plan);
    person._receipts[operationId] = _PlanReceipt(payload, plan.id, 1);
    return plan;
  }

  _Plan _savePlan(
    RallyPerson person,
    PlanId id,
    RallyPlan content,
    String operationId, {
    required int basedOn,
  }) {
    final Object payload = ('save plan', id, basedOn, content);
    if (_receiptOf(person, operationId, payload)
        case final _PlanReceipt receipt) {
      return _replayedPlan(person, receipt);
    }
    final _Plan plan = _ownPlan(person, id);
    if (plan.version != basedOn) {
      throw const PlanConflict();
    }
    _checkContent(content);
    plan
      ..content = content
      ..version += 1
      ..savedAt = now;
    _plans
      ..remove(plan)
      ..add(plan);
    person._receipts[operationId] = _PlanReceipt(payload, id, plan.version);
    return plan;
  }

  /// Noch einmal gesendet. Hat danach ein anderes Gerät gespeichert, bekäme
  /// dieses hier dessen Fassungsnummer zu seinem eigenen Inhalt und
  /// überschriebe die Änderung beim nächsten Speichern, ohne zu fragen
  /// (E-740).
  _Plan _replayedPlan(RallyPerson person, _PlanReceipt receipt) {
    final _Plan plan = _ownPlan(person, receipt.plan);
    if (plan.version != receipt.version) {
      throw const PlanConflict();
    }
    return plan;
  }

  _Plan _createPlanFromRound(
    RallyPerson person,
    RoundId id,
    String operationId, {
    required String title,
    required String languageCode,
  }) {
    final Object payload = ('plan from round', id, title, languageCode);
    if (_receiptOf(person, operationId, payload)
        case final _PlanReceipt receipt) {
      return _replayedPlan(person, receipt);
    }
    _requireOpenAccount(person, registered: true);
    final _Round round = _membership(person, id).round;
    _requireClosed(round);
    if (round.planned != null || round.startedAt == null) {
      throw const RoundRequestRejected('not a played quick round');
    }
    return _addPlan(
      person,
      RallyPlan(
        cityId: round.cityId,
        languageCode: languageCode,
        title: title,
        start: OwnPlace(round.startPoint),
        stations: <PlanStation>[
          for (final RoundStop stop in round.stations)
            PlanStation(
              place: FactPlace(stop.factId!),
              question: FactQuestion(
                (stop.question! as FactStopQuestion).puzzle.puzzleId,
              ),
            ),
        ],
        settings: PlanSettings(
          teamCount: max(PlanRules.minTeams, round.teamCount),
          limit: PlanRules.allowsLimit(round.limit) ? round.limit : null,
        ),
      ),
      operationId,
      payload,
    );
  }

  void _deletePlan(RallyPerson person, PlanId id, String operationId) {
    final Object payload = ('delete plan', id);
    if (_receiptOf<_PlanReceipt>(person, operationId, payload) != null) {
      return;
    }
    final _Plan plan = _ownPlan(person, id);
    _plans.remove(plan);
    person._receipts[operationId] = _PlanReceipt(payload, id, plan.version);
  }

  /// Unfertig ist erlaubt. Abgelehnt wird, was der Editor nicht anbietet.
  void _checkContent(RallyPlan plan) {
    final PlanSettings settings = plan.settings;
    if (settings.teamCount < PlanRules.minTeams ||
        settings.teamCount > PlanRules.maxTeams) {
      throw RoundRequestRejected('team count ${settings.teamCount}');
    }
    if (!PlanRules.allowsLimit(settings.limit)) {
      throw RoundRequestRejected('time limit ${settings.limit}');
    }
    final RallyPlanCheck check = RallyPlanCheck(
      plan,
      (int id) => _stationFact(id, languages.first),
    );
    if (!check.isSavable) {
      throw const RoundRequestRejected('over a limit');
    }
    for (final PlanStation station in plan.stations) {
      final PlanPlace place = station.place;
      final Iterable<RallyPuzzle> puzzles = place is FactPlace
          ? _puzzles.values.where(
              (RallyPuzzle p) =>
                  p.factId == place.factId && p.cityId == plan.cityId,
            )
          : const <RallyPuzzle>[];
      if (place is FactPlace && puzzles.isEmpty) {
        throw RoundRequestRejected('fact ${place.factId}');
      }
      if (station.question case FactQuestion(
        :final String puzzleId,
      ) when puzzles.every((RallyPuzzle p) => p.puzzleId != puzzleId)) {
        throw RoundRequestRejected('puzzle $puzzleId');
      }
    }
  }

  SavedPlan _savedPlan(_Plan plan, String languageCode) => SavedPlan(
    id: plan.id,
    version: plan.version,
    savedAt: plan.savedAt,
    plan: plan.content,
    cityOffset: _cityOffset,
    facts: List<StationFact>.unmodifiable(<StationFact>[
      for (final int id in <int>{
        for (final PlanStation station in plan.content.stations)
          if (station.place case FactPlace(:final int factId)) factId,
      })
        ?_stationFact(id, languageCode),
    ]),
  );

  /// Der Fakt [id], wie er heute ist, mit jedem Rätsel in der jüngsten Fassung.
  StationFact? _stationFact(int id, String languageCode) {
    final Map<String, RallyPuzzle> latest = <String, RallyPuzzle>{
      for (final RallyPuzzle puzzle in _puzzles.values)
        if (puzzle.factId == id) puzzle.puzzleId: puzzle,
    };
    if (latest.isEmpty) {
      return null;
    }
    RallyPuzzleText textOf(RallyPuzzle puzzle) =>
        puzzle.texts[languageCode] ?? puzzle.texts.values.first;
    // Der Name gehört zum Fakt. Ein Rätsel ohne die Sprache kennt ihn nicht.
    final RallyPuzzle any = latest.values.firstWhere(
      (RallyPuzzle puzzle) => puzzle.texts.containsKey(languageCode),
      orElse: () => latest.values.first,
    );
    return StationFact(
      factId: id,
      place: textOf(any).place,
      point: any.point,
      isArchived: _archivedFacts.contains(id),
      puzzles: List<StationPuzzle>.unmodifiable(<StationPuzzle>[
        for (final RallyPuzzle puzzle in latest.values)
          StationPuzzle(
            id: puzzle.puzzleId,
            question: textOf(puzzle).question,
            hint: textOf(puzzle).hint,
            fit: puzzle.fitIn(languages),
          ),
      ]),
    );
  }
}
