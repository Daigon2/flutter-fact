part of 'in_memory_rally_server.dart';

/// Was eine Vorgangskennung bewirkt hat. Nur der Ausgang, nie ein Stand: Der
/// wäre veraltet und enthielte Namen, die gelöscht gehören (D51).
sealed class _Receipt {
  const _Receipt(this.payload);

  final Object payload;
}

final class _RoundReceipt extends _Receipt {
  const _RoundReceipt(super.payload, this.round, this.outcome);

  final RoundId round;
  final RoundOutcome? outcome;
}

final class _Round {
  _Round({
    required this.id,
    required RoundCode this.code,
    required this.cityId,
    required this.startPoint,
    required this.limit,
    required this.teamCount,
    required this.stations,
    required this.createdAt,
    this.planned,
  }) : usedCodes = <String>{code.value};

  final RoundId id;
  final CityId cityId;
  final RoundPoint startPoint;
  final List<RoundStop> stations;
  final DateTime createdAt;

  /// Leer beim Schnellstart.
  final _Planned? planned;
  final Set<String> usedCodes;
  final List<_Member> members = <_Member>[];
  final List<_Team> teams = <_Team>[];

  RoundCode? code;
  Duration? limit;
  int teamCount;
  int version = 1;
  RoundState state = RoundState.open;
  DateTime? startedAt;
  DateTime? closedAt;
  RoundClosing? closedBecause;

  /// Wann das Spiel vorbei war. Daran hängen Coins und ihr Tag. Im Finale
  /// zählt [revealStep] die Schritte.
  DateTime? playedUntil;
  int revealStep = 0;

  DateTime? get endsAt => limit == null ? null : startedAt?.add(limit!);

  /// Wann eine geplante Runde spätestens zu Ende ist.
  DateTime get lastsUntil => startedAt!.add(PlanRules.longestRun);

  bool get isActive => switch (state) {
    RoundState.open || RoundState.running || RoundState.revealing => true,
    RoundState.finished || RoundState.cancelled => false,
  };

  /// Wer da ist, nach Beitritt.
  List<_Member> get present =>
      members.where((_Member m) => m.isPresent).toList();

  /// Die erste Leitung, im Schnellstart der Gastgeber.
  _Member? get host => members.where((_Member m) => m.isHost).firstOrNull;

  /// Alle Leitungen, die da sind.
  List<_Member> get leads =>
      members.where((_Member m) => m.isLead && m.isPresent).toList();

  /// Muss man für eine Frage dort sein?
  bool get opensOnSite => planned?.opensOnSite ?? true;

  /// Ohne geschlossene.
  int get stationCount => stations.length - (planned?.closed.length ?? 0);

  _Member? memberOf(RallyPerson person) {
    for (final _Member member in members) {
      if (identical(member.person, person)) {
        return member;
      }
    }
    return null;
  }

  /// Zeigt `current()` diese Runde noch? Nach dem Ende allen, die bis zum
  /// Schluss dabei waren, auch der Person, die als Letzte ging, und wer im
  /// Finale ging (T141).
  bool belongsTo(_Member member) =>
      !member.isRemoved &&
      !member.isDismissed &&
      (member.isPresent ||
          member.endedRound ||
          member.leftFinale && state == RoundState.finished);

  /// Steht sie bei [member] nur im Kalender? Siehe
  /// [RoundSnapshot.isAppointment].
  bool isAppointmentOf(_Member member) =>
      planned != null &&
      isActive &&
      (state == RoundState.open || member.team == null);

  /// Das Team Nummer [no]. Fehlende gibt es, wenn die Leitung ohne sie
  /// gestartet hat.
  _Team? team(int? no) {
    for (final _Team team in teams) {
      if (team.no == no) {
        return team;
      }
    }
    return null;
  }

  /// Das Team von [member], vor dem Start das vorgesehene.
  int? placeOf(_Member member) =>
      startedAt == null ? member.seat : member.team?.no;

  void renewCode(RoundCode next) {
    code = next;
    usedCodes.add(next.value);
  }

  /// Das Spiel ist vorbei. Geplant folgt das Finale, und ab hier steht fest,
  /// wer Coins bekommt: Wer danach geht, verliert nichts.
  void endPlay(RoundClosing why, DateTime at) {
    if (planned == null) {
      close(RoundState.finished, why, at);
      return;
    }
    state = RoundState.revealing;
    closedBecause = why;
    code = null;
    version++;
    _fixRewards(at);
  }

  void close(RoundState end, RoundClosing why, DateTime at) {
    state = end;
    closedBecause = why;
    closedAt = at;
    code = null;
    planned?.guests.clear();
    version++;
    if (end == RoundState.finished && playedUntil == null) {
      _fixRewards(at);
    }
  }

  void _fixRewards(DateTime at) {
    playedUntil = at;
    for (final _Member member in members) {
      member.refusal = _refusalOf(member);
    }
  }

  RewardRefusal? _refusalOf(_Member member) {
    final TeamRun? team = member.team?.asRun();
    if (member.person?._isGuest ?? false) {
      return RewardRefusal.guest;
    }
    if (planned != null && team == null) {
      return RewardRefusal.notPlaying;
    }
    if (!member.isPresent) {
      return RewardRefusal.left;
    }
    if (present.length < 2) {
      return RewardRefusal.alone;
    }
    if (!opensOnSite) {
      return RewardRefusal.placesOpen;
    }
    if (team == null || team.answered < RoundRules.rewardMinStations) {
      return RewardRefusal.tooFewStations;
    }
    if (team.isMostlyReported) {
      return RewardRefusal.tooManyReported;
    }
    return member.joinedLate ? RewardRefusal.joinedLate : null;
  }
}

final class _Member {
  _Member({
    required this.id,
    required this.person,
    required this.name,
    required this.joinedAt,
  }) : lastSeen = joinedAt,
       enteredAt = joinedAt;

  final MemberId id;
  final DateTime joinedAt;

  RallyPerson? person;
  String? name;
  _Team? team;
  bool isLead = false;
  bool isHost = false;
  DateTime lastSeen;

  /// Bis zu dieser Neuigkeit hat sie alles weggetippt.
  int newsRead = 0;

  // Nur in einer geplanten Runde: das vorgesehene Team, wann sie zuletzt
  // geöffnet wurde und was die Leitung von Hand abgehakt hat.
  int? seat;
  DateTime enteredAt;
  bool? marked;

  DateTime? leftAt;
  bool isRemoved = false;
  bool isDismissed = false;
  bool hasAnswered = false;
  bool joinedLate = false;
  bool endedRound = false;
  bool leftFinale = false;
  bool isPaid = false;

  /// Warum es keinen Bonus gibt, festgehalten am Ende des Spiels. Wer danach
  /// ein Konto anlegt, bekommt nachträglich nichts.
  RewardRefusal? refusal;

  bool get isPresent => leftAt == null;

  void makeHost() => isHost = isLead = true;

  /// Spielt ab jetzt für [next]. Was dieses Team schon gelesen hat, muss sie
  /// nicht noch einmal lesen, den Rest schon.
  void join(_Team? next) {
    team = next;
    newsRead = max(newsRead, next?.newsRead ?? 0);
  }
}

final class _Team {
  _Team(this.no, this.runs);

  final int no;

  /// In der Reihenfolge dieses Teams.
  final List<_Run> runs;

  final List<PointsAdjustment> adjustments = <PointsAdjustment>[];
  bool isExcluded = false;

  /// So weit hat irgendein Handy des Teams die Neuigkeiten gelesen.
  int newsRead = 0;

  void hasRead(int upTo) => newsRead = max(newsRead, upTo);

  Iterable<_Run> get _counting =>
      runs.where((_Run r) => r.state != StationState.closed);

  int get total => _counting.length;

  int get done => _counting.where((_Run r) => r.state.isSettled).length;

  /// Ohne Tempo. Erst zählen, dann bei 0 enden (S29). Was die Schätzungen
  /// bringen, weiß vor dem Ende niemand.
  int points({int estimates = 0}) => max(
    0,
    estimates +
        runs.fold<int>(0, (int sum, _Run run) => sum + run.points) +
        adjustments.fold<int>(
          0,
          (int sum, PointsAdjustment a) => sum + a.points,
        ),
  );

  /// Die Station, die dran ist, oder `null`, wenn das Team fertig ist.
  _Run? get current {
    for (final _Run run in runs) {
      if (!run.state.isSettled) {
        return run;
      }
    }
    return null;
  }

  /// Die nächste nach [run], die es noch gibt.
  _Run? after(_Run run) => runs
      .skip(runs.indexOf(run) + 1)
      .where((_Run r) => r.state != StationState.closed)
      .firstOrNull;

  _Run? runOf(int station) {
    for (final _Run run in runs) {
      if (run.no == station) {
        return run;
      }
    }
    return null;
  }

  TeamRun asRun({int estimates = 0}) => TeamRun(
    no: no,
    estimates: estimates,
    isExcluded: isExcluded,
    adjustments: List<PointsAdjustment>.unmodifiable(adjustments),
    stations: <StationRun>[
      for (final _Run run in runs)
        StationRun(
          point: run.stop.point,
          state: run.state,
          points: run.points,
          isReported: run.isReported,
          settledAt: run.settledAt,
          wasAnswered: run.wasAnswered,
          isOwn: run.stop.own != null,
        ),
    ],
  );
}

/// Eine Station für ein Team.
final class _Run {
  _Run(this.no, this.stop);

  final int no;
  final RoundStop stop;
  final List<TeamAnswer> answers = <TeamAnswer>[];

  StationState state = StationState.ahead;
  MemberId? openedBy;
  MemberId? hintBy;
  MemberId? settledBy;
  DateTime? settledAt;
  bool isReported = false;
  int points = 0;

  /// Der Tipp an einer Schätzstation.
  PlanNumber? guess;

  /// War sie beantwortet, bevor sie zuging? Dann zählt sie für die Coins.
  bool wasAnswered = false;

  /// Zu, für niemanden mehr Punkte.
  void shut() {
    wasAnswered = state == StationState.right || state == StationState.wrong;
    state = StationState.closed;
    points = 0;
  }

  void settle(StationState end, _Member by, DateTime at) {
    state = end;
    settledBy = by.id;
    settledAt = at;
  }
}
