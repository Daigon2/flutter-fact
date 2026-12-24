part of 'in_memory_rally_server.dart';

/// Ein Handy an der Attrappe, samt Funkloch und verlorenen Antworten. Für Runden
/// und Pläne dasselbe, denn beide hängen am selben Netz.
final class InMemoryRallyPhone implements RallyRounds, RallyPlans {
  InMemoryRallyPhone._(this._server, this.person, this.languageCode);

  final InMemoryRallyServer _server;

  /// Wem es gehört.
  final RallyPerson person;

  /// In welcher Sprache es Stationen zeigt.
  final String languageCode;

  final Set<_Watcher> _watchers = <_Watcher>{};
  bool _isOnline = true;
  bool _losesNextReply = false;
  RallyFailure? _nextFailure;

  /// Hat es Netz? Ohne wirft jeder Aufruf `RallyOffline`, und wer zuhört,
  /// behält den letzten Stand mit `RoundConnection.offline`.
  bool get isOnline => _isOnline;

  set isOnline(bool value) {
    _isOnline = value;
    _wake();
  }

  /// Der nächste Aufruf kommt an, die Antwort nicht: Der Server hat gebucht,
  /// das Handy sieht `RallyOffline`.
  void loseNextReply() => _losesNextReply = true;

  /// Der nächste Aufruf scheitert mit [failure], bevor er etwas bewirkt.
  void failNext(RallyFailure failure) => _nextFailure = failure;

  /// Ein Aufruf. Er wartet einen Takt, damit zwei gleichzeitige wirklich
  /// nebeneinander laufen; [body] selbst läuft am Stück wie eine Transaktion.
  Future<T> _call<T>(T Function() body) async {
    await null;
    if (!_isOnline) {
      throw const RallyOffline();
    }
    if (_nextFailure case final RallyFailure failure) {
      _nextFailure = null;
      throw failure;
    }
    if (_server.isSwitchedOff) {
      throw const RallySwitchedOff();
    }
    try {
      final T result = body();
      if (_losesNextReply) {
        throw const RallyOffline();
      }
      return result;
    } on RallyFailure {
      if (_losesNextReply) {
        throw const RallyOffline();
      }
      rethrow;
    } finally {
      _losesNextReply = false;
      _server._wakeAll();
    }
  }

  @override
  Future<RoundPreview> preview(RoundCode code) =>
      _call(() => _server._preview(person, code));

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) =>
      _call(() {
        final (:_Round round, :_Member member) = _server._open(
          person,
          request,
          operationId,
        );
        return _snapshotOf(round, member);
      });

  @override
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  ) => _call(() {
    final (:_Round round, :_Member member) = _server._openPlanned(
      person,
      request,
      operationId,
    );
    return _snapshotOf(round, member);
  });

  @override
  Future<List<RoundSnapshot>> appointments() => _call(
    () => List<RoundSnapshot>.unmodifiable(<RoundSnapshot>[
      for (final _Round round in _server._appointmentsOf(person))
        _snapshotOf(round, round.memberOf(person)!),
    ]),
  );

  @override
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  }) => _call(() {
    final (:_Round round, :_Member member) = _server._join(
      person,
      code,
      name,
      operationId,
      leaveOther: leaveOther,
    );
    return _snapshotOf(round, member);
  });

  @override
  Future<RoundSnapshot?> current() => _call(() {
    final _Round? round = _server._currentRoundOf(person);
    return round == null ? null : _read(round, round.memberOf(person)!);
  });

  @override
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId) =>
      _call(() {
        final (:RoundOutcome outcome, :({_Round round, _Member member})? seat) =
            _server._act(person, id, action, operationId);
        return RoundReply(
          outcome,
          seat != null && seat.round.belongsTo(seat.member)
              ? _snapshotOf(seat.round, seat.member)
              : null,
        );
      });

  @override
  Future<List<SavedPlan>> list() =>
      _call(() => _server._plansOf(person, languageCode));

  @override
  Future<SavedPlan> read(PlanId id) => _call(
    () => _server._savedPlan(_server._ownPlan(person, id), languageCode),
  );

  @override
  Future<SavedPlan> create(RallyPlan plan, String operationId) => _call(
    () => _server._savedPlan(
      _server._createPlan(person, plan, operationId),
      languageCode,
    ),
  );

  @override
  Future<SavedPlan> save(
    PlanId id,
    RallyPlan plan,
    String operationId, {
    required int basedOn,
  }) => _call(
    () => _server._savedPlan(
      _server._savePlan(person, id, plan, operationId, basedOn: basedOn),
      languageCode,
    ),
  );

  @override
  Future<void> delete(PlanId id, String operationId) =>
      _call(() => _server._deletePlan(person, id, operationId));

  @override
  Future<SavedPlan> createFromRound(
    RoundId round,
    String operationId, {
    required String title,
    required String languageCode,
  }) => _call(
    () => _server._savedPlan(
      _server._createPlanFromRound(
        person,
        round,
        operationId,
        title: title,
        languageCode: languageCode,
      ),
      this.languageCode,
    ),
  );

  @override
  Stream<RoundUpdate> watch(RoundId id) {
    final _Watcher watcher = _Watcher(this, id);
    return watcher.stream;
  }

  void _beat() {
    if (_isOnline) {
      for (final _Watcher watcher in _watchers) {
        watcher.beat();
      }
    }
  }

  void _wake() {
    for (final _Watcher watcher in _watchers.toList()) {
      watcher.read();
    }
  }

  /// Lesen ist ein Lebenszeichen.
  RoundSnapshot _read(_Round round, _Member member) {
    member.lastSeen = _server.now;
    return _snapshotOf(round, member);
  }

  RoundSnapshot _snapshotOf(_Round round, _Member me) => RoundSnapshot(
    id: round.id,
    version: round.version,
    serverNow: _server.now,
    state: round.state,
    code: round.code,
    cityId: round.cityId,
    startPoint: round.startPoint,
    limit: round.limit,
    teamCount: round.teamCount,
    stationCount: round.stationCount,
    createdAt: round.createdAt,
    startedAt: round.startedAt,
    endsAt: round.endsAt,
    closedAt: round.closedAt,
    closedBecause: round.closedBecause,
    members: List<RoundMember>.unmodifiable(<RoundMember>[
      for (final _Member member in round.members)
        RoundMember(
          id: member.id,
          name: member.isRemoved ? null : member.name,
          team: round.placeOf(member),
          isLead: member.isLead,
          isHost: member.isHost,
          isMe: identical(member, me),
          isPresent: member.isPresent,
          lastSeen: member.lastSeen,
          isThere: _server._isThere(round, member),
        ),
    ]),
    teams: List<RoundTeam>.unmodifiable(<RoundTeam>[
      for (final _Team team in round.teams)
        RoundTeam(
          no: team.no,
          done: team.done,
          total: team.total,
          // Geplant sieht man die der anderen erst im Finale (J245).
          points: round.state == RoundState.finished
              ? team.points(estimates: _server._estimatesOf(round, team))
              : round.planned == null || identical(team, me.team)
              ? team.points()
              : null,
        ),
    ]),
    stations: List<RoundStation>.unmodifiable(<RoundStation>[
      for (final _Run run in me.team?.runs ?? const <_Run>[])
        _stationOf(
          run,
          round.state == RoundState.finished
              ? _server._guessPoints(round, run.no)[me.team!.no] ?? 0
              : 0,
        ),
    ]),
    ranking: round.state == RoundState.finished
        ? List<RoundRank>.unmodifiable(_server._rankingOf(round))
        : const <RoundRank>[],
    reward: _server._rewardOf(round, me),
    planned: switch (round.planned) {
      null => null,
      final _Planned planned => _server._plannedOf(
        round,
        planned,
        me,
        languageCode,
      ),
    },
  );

  RoundStation _stationOf(_Run run, int estimatePoints) {
    final RoundStop stop = run.stop;
    final StopQuestion? question = stop.question;
    final String? hint = stop.estimate == null
        ? question?.hintIn(languageCode)
        : null;
    final bool isSettled =
        run.state.isSettled && run.state != StationState.closed;
    return RoundStation(
      no: run.no,
      place: stop.placeIn(languageCode),
      point: stop.point,
      state: run.state,
      factId: stop.factId,
      question: question == null
          ? null
          : RoundQuestion(
              text: question.wordingIn(languageCode),
              type: question.type,
              choices: List<RoundChoice>.unmodifiable(
                question.choicesIn(languageCode),
              ),
              hasHint: hint != null,
              hint: run.hintBy == null ? null : hint,
              isEstimate: stop.estimate != null,
              isOwn: stop.own != null,
            ),
      answers: List<TeamAnswer>.unmodifiable(run.answers),
      points: run.points + estimatePoints,
      explanation: run.state == StationState.right
          ? question?.explanationIn(languageCode)
          : null,
      text: stop.text,
      note: isSettled && stop.note.isNotEmpty ? stop.note : null,
      writtenIn: stop.wording.isEmpty ? null : stop.languageCode,
    );
  }
}

/// Ein `watch`. Liest zuerst, dann nach jeder Änderung und, wenn die Uhr läuft,
/// als Lebenszeichen und zur nächsten Frist.
final class _Watcher {
  _Watcher(this._phone, this._id) {
    _updates = StreamController<RoundUpdate>(
      onListen: () {
        _phone._watchers.add(this);
        scheduleMicrotask(read);
      },
      onCancel: _stop,
    );
  }

  final InMemoryRallyPhone _phone;
  final RoundId _id;
  late final StreamController<RoundUpdate> _updates;
  RoundUpdate? _last;
  Timer? _next;

  Stream<RoundUpdate> get stream => _updates.stream;

  void _stop() {
    _next?.cancel();
    _phone._watchers.remove(this);
  }

  void _finish([RallyFailure? failure]) {
    _stop();
    if (failure != null) {
      _updates.addError(failure);
    }
    unawaited(_updates.close());
  }

  void beat() {
    for (final _Round round in _phone._server._rounds) {
      if (round.id == _id) {
        round.memberOf(_phone.person)?.lastSeen = _phone._server.now;
      }
    }
  }

  void read() {
    if (_updates.isClosed || !_phone._watchers.contains(this)) {
      return;
    }
    if (!_phone.isOnline) {
      _emit(RoundUpdate(RoundConnection.offline, _last?.snapshot));
      return;
    }
    if (_phone._server.isSwitchedOff) {
      _finish(const RallySwitchedOff());
      return;
    }
    try {
      final (:_Round round, :_Member member) = _phone._server._membership(
        _phone.person,
        _id,
      );
      if (!round.belongsTo(member)) {
        _finish(_last == null ? const RoundNotFound() : null);
        return;
      }
      final RoundSnapshot snapshot = _phone._read(round, member);
      _emit(RoundUpdate(RoundConnection.connected, snapshot));
      _plan(snapshot.dueAt);
    } on RallyFailure catch (failure) {
      _finish(failure);
    }
  }

  void _emit(RoundUpdate update) {
    final RoundUpdate? last = _last;
    if (last != null &&
        last.connection == update.connection &&
        !_isNews(last.snapshot, update.snapshot)) {
      return;
    }
    _last = update;
    _updates.add(update);
  }

  /// Neu ist eine neue Fassung, im Warteraum und im Finale auch ein
  /// Lebenszeichen einer Leitung. Sonst böte das Handy nach drei Minuten „Los
  /// geht’s“ an oder blätterte weiter, obwohl sie da ist (E-462). Unterwegs
  /// will die Leitung wissen, wann sich jedes Team zuletzt gemeldet hat.
  bool _isNews(RoundSnapshot? before, RoundSnapshot? after) {
    if (before == null || after == null) {
      return !identical(before, after);
    }
    List<DateTime> leadsSeen(RoundSnapshot round) => <DateTime>[
      for (final RoundMember member in round.present)
        if (member.isLead && !member.isMe) member.lastSeen,
    ];

    List<DateTime?> teamsSeen(RoundSnapshot round) => <DateTime?>[
      for (final LeadTeam team
          in round.planned?.lead?.teams ?? const <LeadTeam>[])
        team.lastSeen,
    ];

    return before.version != after.version ||
        ((after.state == RoundState.open ||
                after.state == RoundState.revealing) &&
            leadsSeen(before).join() != leadsSeen(after).join()) ||
        teamsSeen(before).join() != teamsSeen(after).join();
  }

  void _plan(DateTime? dueAt) {
    _next?.cancel();
    if (_phone._server._clock == null) {
      return;
    }
    Duration wait = RoundRules.heartbeat;
    if (dueAt != null) {
      final Duration untilDue =
          dueAt.difference(_phone._server.now) + const Duration(seconds: 1);
      if (untilDue < wait) {
        wait = untilDue;
      }
    }
    _next = Timer(wait, read);
  }
}
