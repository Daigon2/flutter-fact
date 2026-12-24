part of 'in_memory_rally_server.dart';

/// Das Finale (R18, `nv1-rallye.md` 6.12). Der Server zählt die Schritte und
/// zeigt nur den, der dran ist.
extension on InMemoryRallyServer {
  // Blättern ----------------------------------------------------------------

  RoundOutcome _startReveal(_Round round) {
    if (!round.isActive || round.state == RoundState.revealing) {
      return const Superseded();
    }
    _requireState(round, RoundState.running);
    round.endPlay(RoundClosing.endedByLead, now);
    return const Applied();
  }

  RoundOutcome _revealNext(_Round round, _Member member, int from) {
    if (!round.isActive) {
      return const Superseded();
    }
    _requireState(round, RoundState.revealing);
    _requireRevealer(round, member);
    final bool isLast =
        round.revealStep == _stagesOf(round, languages.first).length - 1;
    return _change(round, from == round.revealStep && !isLast, () {
      round.revealStep++;
    });
  }

  RoundOutcome _endReveal(_Round round, _Member member) {
    _requireState(round, RoundState.revealing);
    _requireRevealer(round, member);
    round.close(RoundState.finished, round.closedBecause!, now);
    return const Applied();
  }

  /// Eine Leitung, oder jede Person, wenn sich lange keine gemeldet hat oder
  /// schon alles offenliegt.
  void _requireRevealer(_Round round, _Member member) {
    final bool isAwaited = round.leads.any(
      (_Member lead) => now.difference(lead.lastSeen) < PlanRules.revealSilence,
    );
    if (!member.isLead &&
        isAwaited &&
        !_revealOf(round, languages.first).isComplete) {
      throw const LeadRequired();
    }
  }

  // Rechnen -----------------------------------------------------------------

  /// Was die Schätzung an [station] je Team bringt. Geschlossen oder außer
  /// Wertung: nichts, die anderen rücken auf (S27).
  Map<int, int> _guessPoints(_Round round, int station) {
    final PlanNumber? value = round.stations[station - 1].estimate;
    if (value == null || (round.planned?.closed.contains(station) ?? false)) {
      return const <int, int>{};
    }
    return estimatePoints(value, <int, PlanNumber>{
      for (final _Team team in round.teams)
        if (!team.isExcluded) team.no: ?team.runOf(station)!.guess,
    });
  }

  /// Was alle Schätzungen [team] bringen.
  int _estimatesOf(_Round round, _Team team) => <int>[
    for (int no = 1; no <= round.stations.length; no++)
      _guessPoints(round, no)[team.no] ?? 0,
  ].fold(0, (int sum, int points) => sum + points);

  List<RoundRank> _rankingOf(_Round round) => rankTeams(
    startPoint: round.startPoint,
    startedAt: round.startedAt!,
    speed: round.planned?.speed ?? SpeedBonus.low,
    isWalked: round.opensOnSite,
    teams: <TeamRun>[
      for (final _Team team in round.teams)
        team.asRun(estimates: _estimatesOf(round, team)),
    ],
  );

  // Zeigen ------------------------------------------------------------------

  RoundReveal _revealOf(_Round round, String languageCode) => RoundReveal(
    round.revealStep,
    _stagesOf(round, languageCode)[round.revealStep],
  );

  /// Alle Schritte in ihrer Reihenfolge. Hinaus geht immer nur einer.
  List<RevealStage> _stagesOf(_Round round, String languageCode) {
    final List<int> asked = <int>[
      for (final (int i, RoundStop stop) in round.stations.indexed)
        if (stop.estimate != null && !round.planned!.closed.contains(i + 1))
          i + 1,
    ];
    final List<RoundRank> ranking = List<RoundRank>.unmodifiable(
      _rankingOf(round),
    );
    final Set<int> places = <int>{
      for (final RoundRank row in ranking) ?row.rank,
    };
    return <RevealStage>[
      RevealStart(estimates: asked.length),
      for (final (int i, int station) in asked.indexed)
        // Ohne einen Tipp gibt es nichts zu raten, nur den Wert.
        for (final bool isSolved in <bool>[
          if (round.teams.any((_Team t) => t.runOf(station)!.guess != null))
            false,
          true,
        ])
          RevealEstimate(
            _estimateAt(round, station, languageCode, isSolved: isSolved),
            no: i + 1,
            count: asked.length,
          ),
      for (final int place
          in places.isEmpty
              ? const <int>[1]
              : (places.toList()..sort((int a, int b) => b.compareTo(a))))
        RevealPlaces(
          shown: List<RoundRank>.unmodifiable(<RoundRank>[
            for (final RoundRank row in ranking)
              if (row.rank == null || row.rank! >= place) row,
          ]),
          hidden: ranking
              .where((RoundRank row) => row.rank != null && row.rank! < place)
              .length,
        ),
    ];
  }

  EstimateResult _estimateAt(
    _Round round,
    int station,
    String languageCode, {
    required bool isSolved,
  }) {
    final RoundStop stop = round.stations[station - 1];
    final Map<int, int> points = isSolved
        ? _guessPoints(round, station)
        : const <int, int>{};
    return EstimateResult(
      station: station,
      place: stop.placeIn(languageCode),
      question: stop.question!.wordingIn(languageCode),
      value: isSolved ? stop.estimate : null,
      guesses: List<TeamGuess>.unmodifiable(<TeamGuess>[
        for (final _Team team in round.teams)
          if (team.runOf(station)!.guess case final PlanNumber guess)
            TeamGuess(
              team: team.no,
              value: guess,
              points: points[team.no] ?? 0,
              isExcluded: team.isExcluded,
            ),
      ]),
    );
  }

  List<StationSummary> _summaryOf(_Round round, String languageCode) =>
      List<StationSummary>.unmodifiable(<StationSummary>[
        for (final (int i, RoundStop stop) in round.stations.indexed)
          StationSummary(
            no: i + 1,
            place: stop.placeIn(languageCode),
            question: stop.question?.wordingIn(languageCode) ?? '',
            right: round.teams
                .where((_Team t) => t.runOf(i + 1)!.state == StationState.right)
                .length,
            teams: round.teams.length,
            isClosed: round.planned!.closed.contains(i + 1),
            estimate: stop.estimate == null
                ? null
                : _estimateAt(round, i + 1, languageCode, isSolved: true),
            own: stop.own,
          ),
      ]);
}
