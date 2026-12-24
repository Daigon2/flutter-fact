part of 'in_memory_rally_server.dart';

/// Was ein Team an einer Station tut.
extension on InMemoryRallyServer {
  RoundOutcome _performAtStation(
    _Round round,
    _Member member,
    StationAction action,
  ) {
    if (round.state == RoundState.open) {
      throw const NotStarted();
    }
    if (!round.isActive || round.state == RoundState.revealing) {
      return const TooLate();
    }
    // Ohne Team ist nichts an der Reihe, etwa auf einem abgelösten Teamhandy.
    final _Team? team = member.team;
    final _Run? run = team?.runOf(action.station);
    if (team == null || run == null) {
      throw const NotTheCurrentStation();
    }
    if (run.state == StationState.closed) {
      return const StationClosed();
    }
    if (run.state.isSettled) {
      return Superseded(run.settledBy);
    }
    final _Run current = team.current!;
    if (!identical(run, current)) {
      if (action is! ReportArrival && action is! SkipStation ||
          !identical(run, team.after(current)) ||
          current.state == StationState.ahead) {
        throw const NotTheCurrentStation();
      }
      current.settle(
        current.state == StationState.secondTry
            ? StationState.wrong
            : StationState.skipped,
        member,
        now,
      );
      round.version++;
    }
    final RoundOutcome outcome = switch (action) {
      ReportArrival(:final ArrivalKind kind) => _arrive(run, member, kind),
      TakeHint() => _takeHint(round, run, member),
      AnswerStation() => _answer(round, run, member, action),
      SkipStation() => _skip(run, member),
    };
    if (outcome is Applied) {
      round.version++;
      _endIfDone(round);
    }
    return outcome;
  }

  RoundOutcome _arrive(_Run run, _Member member, ArrivalKind kind) {
    if (run.state != StationState.ahead) {
      return Superseded(run.openedBy);
    }
    run
      ..state = StationState.open
      ..openedBy = member.id
      ..isReported = kind == ArrivalKind.reported;
    if (run.stop.question == null) {
      // Mehr gibt es hier nicht zu tun (T112).
      run.settle(StationState.visited, member, now);
    }
    return const Applied();
  }

  /// Ist die Frage offen? Zählt die Ankunft in dieser Rallye nicht, geht sie mit
  /// dem ersten Hinweis oder der Antwort auf.
  void _requireOpen(_Round round, _Run run, _Member member) {
    if (run.state != StationState.ahead) {
      return;
    }
    if (round.opensOnSite) {
      throw const NotTheCurrentStation();
    }
    run
      ..state = StationState.open
      ..openedBy = member.id;
  }

  RoundOutcome _takeHint(_Round round, _Run run, _Member member) {
    if (run.stop.question?.hintIn(languages.first) == null ||
        run.stop.estimate != null) {
      throw const HintNotAvailable();
    }
    _requireOpen(round, run, member);
    if (run.hintBy != null) {
      return Superseded(run.hintBy);
    }
    run.hintBy = member.id;
    return const Applied();
  }

  RoundOutcome _answer(
    _Round round,
    _Run run,
    _Member member,
    AnswerStation action,
  ) {
    final StopQuestion? question = run.stop.question;
    if (question == null) {
      throw const RoundRequestRejected('no question here');
    }
    if (round.opensOnSite && run.state == StationState.ahead) {
      throw const NotTheCurrentStation();
    }
    final int due = run.answers.length + 1;
    if (action.attempt == 1 && due == 2) {
      return Superseded(run.answers.last.by);
    }
    if (action.attempt != due) {
      throw RoundRequestRejected('attempt ${action.attempt}');
    }
    final bool fits = utf8.encode(action.answer).length <= 1000;
    if (run.stop.estimate != null) {
      final PlanNumber? guess = fits
          ? readGuess(action.answer, action.languageCode)
          : null;
      return _guess(run, member, action, guess);
    }
    final bool? isRight = fits
        ? question.check(action.languageCode, action.answer)
        : null;
    if (isRight == null) {
      throw const AnswerDoesNotFit();
    }
    run.openedBy ??= member.id;
    member.hasAnswered = true;
    run.answers.add(
      TeamAnswer(
        attempt: due,
        value: action.answer,
        by: member.id,
        isRight: isRight,
      ),
    );
    if (!isRight && due == 1 && question.allowsSecondTry) {
      run.state = StationState.secondTry;
      return const Applied();
    }
    run
      ..settle(isRight ? StationState.right : StationState.wrong, member, now)
      ..points = stationPoints(
        isRight: isRight,
        attempt: due,
        tookHint: run.hintBy != null,
      );
    return const Applied();
  }

  /// Eine Schätzung steht mit dem ersten Tipp. Ob sie gut war, sagt erst das
  /// Finale.
  RoundOutcome _guess(
    _Run run,
    _Member member,
    AnswerStation action,
    PlanNumber? guess,
  ) {
    if (guess == null) {
      throw const AnswerDoesNotFit();
    }
    member.hasAnswered = true;
    run
      ..openedBy ??= member.id
      ..guess = guess
      ..answers.add(
        TeamAnswer(
          attempt: 1,
          value: action.answer,
          by: member.id,
          isRight: null,
        ),
      )
      ..settle(StationState.guessed, member, now);
    return const Applied();
  }

  RoundOutcome _skip(_Run run, _Member member) {
    run.settle(
      run.state == StationState.secondTry
          ? StationState.wrong
          : StationState.skipped,
      member,
      now,
    );
    return const Applied();
  }

  // Melden ------------------------------------------------------------------

  /// Was die Leitung an [station] geschrieben hat, für eine Meldung von
  /// [member]. Nur, was diese Person sehen kann.
  String _reportableAt(_Round round, _Member member, int station) {
    if (round.startedAt == null) {
      throw const NotStarted();
    }
    if (station < 1 || station > round.stations.length) {
      throw RoundRequestRejected('station $station');
    }
    final String wording = round.stations[station - 1].wording;
    if (wording.isEmpty || member.team == null && !member.isLead) {
      throw RoundRequestRejected('nothing to report at $station');
    }
    return wording;
  }
}
