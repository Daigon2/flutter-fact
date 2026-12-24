part of 'in_memory_rally_server.dart';

/// Was eine geplante Runde mehr weiß als eine aus dem Schnellstart.
final class _Planned {
  _Planned({
    required this.settings,
    required this.audience,
    required this.place,
    required this.speed,
    required this.opensOnSite,
  });

  final RallyAudience audience;
  final String place;
  final SpeedBonus speed;
  final bool opensOnSite;
  final List<_Guest> guests = <_Guest>[];

  RoundSettings settings;
  bool leadPlays = false;

  // Unterwegs. Neuigkeiten zählen ab 1, die Nummer ist also der Platz.
  final List<RoundNews> news = <RoundNews>[];
  final Set<int> closed = <int>{};
  int extensions = 0;

  bool get isTeamPhones => settings.naming == RoundNaming.teams;

  /// J293.
  bool get hidesNames =>
      audience == RallyAudience.school || audience == RallyAudience.kids;

  /// Sind Namen schon auf Teams verteilt?
  bool get isDrawn => guests.any((_Guest g) => g.seat != null);

  _Guest? guestOf(_Member member) {
    for (final _Guest guest in guests) {
      if (identical(guest.member, member)) {
        return guest;
      }
    }
    return null;
  }
}

/// Ein Name auf der Liste.
final class _Guest {
  _Guest(this.name);

  final String name;
  int? seat;

  /// Bei einem Handy je Team hakt die Leitung ab.
  bool isThere = true;

  /// Mit eigenen Handys: wer unter diesem Namen beigetreten ist.
  _Member? member;
  bool isExact = false;
}

/// Verabredungen. Reihenfolge der Prüfungen beim Anlegen: Quittung, Konto,
/// eigener Plan?, Fassung, Grenzen, Plan spielbar?, Einstellungen, Liste.
extension on InMemoryRallyServer {
  // Finden ------------------------------------------------------------------

  List<_Round> _appointmentsOf(RallyPerson person) {
    final List<_Round> found = <_Round>[
      for (final _Round round in _roundsOf(person))
        if (round.memberOf(person)!.isPresent &&
            round.isAppointmentOf(round.memberOf(person)!))
          round,
    ];
    return found..sort((_Round a, _Round b) {
      final RoundAppointment? left = a.planned!.settings.appointment;
      final RoundAppointment? right = b.planned!.settings.appointment;
      final int byDay = left == null || right == null
          ? (left == null ? 1 : 0) - (right == null ? 1 : 0)
          : left.compareTo(right);
      return byDay != 0 ? byDay : a.createdAt.compareTo(b.createdAt);
    });
  }

  /// So weit ist die Uhr der Stadt gerade vor UTC.
  Duration get _cityOffset {
    final DateTime city = _cityTime(now);
    return DateTime.utc(
      city.year,
      city.month,
      city.day,
      city.hour,
      city.minute,
      city.second,
      city.millisecond,
      city.microsecond,
    ).difference(now);
  }

  DateTime get _cityToday => RoundAppointment(_cityTime(now)).day;

  /// Bekäme [member] beim Start ein Team? Wer woanders spielt, nicht (T116).
  bool _isThere(_Round round, _Member member) {
    if (round.planned == null || round.state != RoundState.open) {
      return true;
    }
    return member.marked ??
        now.difference(member.lastSeen) <= PlanRules.thereFor &&
            (member.person == null || _activeRoundOf(member.person!) == null);
  }

  /// Wann eine nie gestartete Verabredung verfällt.
  DateTime _expiryOf(_Round round) {
    final RoundAppointment? on = round.planned!.settings.appointment;
    return on == null
        ? round.createdAt.add(
            const Duration(days: PlanRules.daysWithoutAppointment),
          )
        : on.day
              .add(const Duration(days: PlanRules.daysAfterAppointment))
              .subtract(_cityOffset);
  }

  // Anlegen -----------------------------------------------------------------

  ({_Round round, _Member member}) _openPlanned(
    RallyPerson person,
    PlannedRoundRequest request,
    String operationId,
  ) {
    final Object payload = (
      'open planned',
      request.plan,
      request.planVersion,
      request.settings,
      request.guests.join('\n'),
      request.name,
    );
    if (_receiptOf(person, operationId, payload)
        case final _RoundReceipt receipt) {
      return _replayed(person, receipt);
    }
    final _Plan plan = _ownPlan(person, request.plan);
    if (plan.version != request.planVersion) {
      throw const PlanConflict();
    }
    _throttle(person._opened, RoundRules.maxOpened, RoundRules.openWindow);
    if (_leads(person) >= PlanRules.maxAppointments) {
      throw const RoundLimit();
    }
    final List<RallyPuzzle> stations = _playable(plan.content);
    final RoundSettings settings = _checkedSettings(request.settings);
    final List<String> guests = _checkedGuests(request.guests);
    final String name = _checkedName(request.name);

    final _Round round = _Round(
      id: RoundId(_newId()),
      code: _newCode(),
      cityId: plan.content.cityId,
      startPoint: plan.content.start.point,
      limit: settings.limit,
      teamCount: settings.teamCount,
      stations: stations,
      createdAt: now,
      planned: _Planned(
        settings: settings,
        audience: plan.content.audience,
        place: plan.content.start.name,
        speed: plan.content.settings.speed,
        opensOnSite: plan.content.settings.opensOnSite,
      )..guests.addAll(guests.map(_Guest.new)),
    );
    final _Member member = _Member(
      id: MemberId(_newId()),
      person: person,
      name: name,
      joinedAt: now,
    )..makeHost();
    round.members.add(member);
    _rounds.add(round);
    person._opened.add(now);
    person._receipts[operationId] = _RoundReceipt(payload, round.id, null);
    return (round: round, member: member);
  }

  int _leads(RallyPerson person) => _roundsOf(person)
      .where(
        (_Round r) =>
            r.planned != null &&
            r.state == RoundState.open &&
            r.memberOf(person)!.isHost,
      )
      .length;

  /// Die Rätsel des Plans in ihrer jüngsten Fassung, wie die Runde sie
  /// einfriert.
  List<RallyPuzzle> _playable(RallyPlan plan) {
    final RallyPlanCheck check = RallyPlanCheck(
      plan,
      (int id) => _stationFact(id, languages.first),
    );
    if (!check.isPlayable) {
      throw PlanHasErrors(<PlanIssue>[
        for (final PlanIssue issue in check.issues)
          if (issue.kind.level == PlanIssueLevel.error) issue,
      ]);
    }
    return <RallyPuzzle>[
      for (final PlanStation station in plan.stations)
        switch (station) {
          PlanStation(
            place: FactPlace(),
            question: FactQuestion(:final String puzzleId),
          ) =>
            _puzzles.values.lastWhere(
              (RallyPuzzle p) => p.puzzleId == puzzleId,
            ),
          PlanStation(
            place: FactPlace(:final int factId),
            question: OwnQuestion(
              :final String question,
              solution: EstimateSolution(:final PlanNumber value),
            ),
          ) =>
            _ownEstimate(factId, question, value),
          // Eigene Orte und Fragen lernt die Attrappe mit dem Editor (R15).
          _ => throw const RoundRequestRejected('own station'),
        },
    ];
  }

  /// Eigene Texte haben eine Sprache, der Ort heißt in jeder anders.
  RallyPuzzle _ownEstimate(int factId, String question, PlanNumber value) {
    final RallyPuzzle there = _puzzles.values.lastWhere(
      (RallyPuzzle p) => p.factId == factId,
    );
    return RallyPuzzle.ownEstimate(
      estimate: value,
      factId: factId,
      cityId: there.cityId,
      point: there.point,
      texts: <String, RallyPuzzleText>{
        for (final String language in languages)
          language: RallyPuzzleText(
            place: _stationFact(factId, language)!.place,
            question: question,
            explanation: '',
          ),
      },
    );
  }

  RoundSettings _checkedSettings(RoundSettings settings, [_Round? round]) {
    if (RoundName.problemOf(settings.title, maxLength: PlanRules.maxTitle) !=
            null ||
        !_names.allows(settings.title)) {
      throw const NameNotAllowed();
    }
    if (settings.teamCount < PlanRules.minTeams ||
        settings.teamCount > PlanRules.maxTeams) {
      throw RoundRequestRejected('team count ${settings.teamCount}');
    }
    if (!PlanRules.allowsLimit(settings.limit)) {
      throw RoundRequestRejected('time limit ${settings.limit}');
    }
    if (settings.naming == RoundNaming.teams &&
        (settings.onlyGuests || settings.assignment == TeamAssignment.choose)) {
      throw const RoundRequestRejected('team phones have no names');
    }
    // Ein verstrichener Termin darf stehen bleiben, ein neuer nicht vorbei sein.
    final RoundAppointment? on = settings.appointment;
    if (on != null &&
        on != round?.planned!.settings.appointment &&
        on.daysFrom(_cityToday) < 0) {
      throw const AppointmentPast();
    }
    return settings.copyWith(title: RoundName.clean(settings.title));
  }

  /// Nur die Form. Die Wortliste gilt hier nicht: Was die Leitung für sich
  /// aufschreibt, liest höchstens das Handy des eigenen Teams.
  List<String> _checkedGuests(List<String> names) {
    if (names.length > PlanRules.maxGuests) {
      throw const RoundRequestRejected('guest limit');
    }
    final Set<String> seen = <String>{};
    return <String>[
      for (final String name in names)
        if (RoundName.problemOf(name) != null)
          throw const NameNotAllowed()
        else if (!seen.add(foldedName(name)))
          throw const RoundRequestRejected('guest twice')
        else
          RoundName.clean(name),
    ];
  }

  // Beitreten ---------------------------------------------------------------

  /// Der Eintrag für jemanden, der sich [typed] nennt. Ein genauer Name
  /// verdrängt einen ähnlichen: Jane bekommt ihren Platz zurück, auch wenn Jana
  /// schneller war (T119).
  ({_Guest guest, bool isExact})? _entryFor(_Planned planned, String typed) {
    final GuestMatch? match = matchGuest(<String>[
      for (final _Guest guest in planned.guests) guest.name,
    ], typed);
    if (match == null) {
      return null;
    }
    final _Guest guest = planned.guests[match.index];
    return guest.member != null && (guest.isExact || !match.isExact)
        ? null
        : (guest: guest, isExact: match.isExact);
  }

  void _takeEntry(({_Guest guest, bool isExact}) entry, _Member member) {
    entry.guest.member?.seat = null;
    entry.guest
      ..member = member
      ..isExact = entry.isExact
      ..seat ??= member.seat;
    member.seat = entry.guest.seat;
  }

  // Leiten ------------------------------------------------------------------

  RoundOutcome _performPlanned(
    _Round round,
    _Planned planned,
    _Member member,
    PlannedAction action,
  ) {
    if (action is LeadAction) {
      return _lead(round, planned, member, action);
    }
    if (action is ReadNews) {
      if (round.state != RoundState.revealing) {
        _requireState(round, RoundState.running);
      }
      return _readNews(round, member, action.no);
    }
    if (action is RevealNext) {
      return _revealNext(round, member, action.from);
    }
    // Alles andere stellt nur die Leitung ein, und nur vor dem Start.
    if (action is! EnterRound && action is! ChooseTeam) {
      _requireState(round, RoundState.open);
      _requireLead(member);
    }
    switch (action) {
      case EnterRound():
        return _enter(round, planned, member);
      case ChooseTeam():
        return _choose(round, planned, member, action);
      case ChangeSettings(:final RoundSettings settings):
        return _changeSettings(round, planned, settings);
      case SetGuests(:final List<String> names):
        return _setGuests(round, planned, _checkedGuests(names));
      case MarkGuest(:final String name, :final bool isThere):
        if (!planned.isTeamPhones) {
          throw const RoundRequestRejected('guest has a phone');
        }
        final _Guest guest = _guestNamed(planned, name);
        return _change(round, guest.isThere != isThere, () {
          guest.isThere = isThere;
          guest.seat = isThere && planned.isDrawn
              ? _emptiestSeat(round, planned)
              : null;
        });
      case PlaceGuest(:final String name, :final int? team):
        final _Guest guest = _guestNamed(planned, name);
        _checkTeam(round, team);
        return _change(round, guest.seat != team, () {
          guest
            ..seat = team
            ..isThere = guest.isThere || team != null;
          guest.member?.seat = team;
        });
      case MarkMember(member: final MemberId id, :final bool isThere):
        final _Member target = _presentMember(round, id);
        if (planned.isTeamPhones) {
          throw const RoundRequestRejected('phones have a team or not');
        }
        return _change(round, _isThere(round, target) != isThere, () {
          target.marked = isThere;
        });
      case DrawTeams():
        return _draw(round, planned);
      case SetLeadPlays(:final bool plays):
        if (planned.isTeamPhones) {
          throw const RoundRequestRejected('choose a team instead');
        }
        return _change(round, planned.leadPlays != plays, () {
          planned.leadPlays = plays;
          round.host?.seat = null;
        });
      case ReadNews() || RevealNext() || LeadAction():
        throw StateError('Schon oben erledigt');
    }
  }

  _Guest _guestNamed(_Planned planned, String name) {
    final String folded = foldedName(name);
    for (final _Guest guest in planned.guests) {
      if (foldedName(guest.name) == folded) {
        return guest;
      }
    }
    throw const RoundRequestRejected('guest');
  }

  _Member _presentMember(_Round round, MemberId id) {
    for (final _Member member in round.present) {
      if (member.id == id) {
        return member;
      }
    }
    throw const RoundRequestRejected('member');
  }

  /// Gibt es dieses Team? `null` heißt keins und geht immer.
  void _checkTeam(_Round round, int? team) {
    final bool exists =
        team == null ||
        (round.state == RoundState.running
            ? round.team(team) != null
            : team >= 1 && team <= round.teamCount);
    if (!exists) {
      throw RoundRequestRejected('team $team');
    }
  }

  RoundOutcome _changeSettings(
    _Round round,
    _Planned planned,
    RoundSettings wanted,
  ) {
    final RoundSettings next = _checkedSettings(wanted, round);
    if (next.naming != planned.settings.naming && round.present.length > 1) {
      throw const RoundRequestRejected('someone has joined');
    }
    return _change(round, next != planned.settings, () {
      int? kept(int? seat) =>
          seat != null && seat > next.teamCount ? null : seat;
      for (final _Guest guest in planned.guests) {
        guest.seat = kept(guest.seat);
      }
      for (final _Member member in round.members) {
        member.seat = kept(member.seat);
      }
      if (next.naming != planned.settings.naming) {
        planned.leadPlays = false;
        round.host!.seat = null;
      }
      planned.settings = next;
      round
        ..limit = next.limit
        ..teamCount = next.teamCount;
    });
  }

  RoundOutcome _setGuests(_Round round, _Planned planned, List<String> names) {
    final Map<String, _Guest> before = <String, _Guest>{
      for (final _Guest guest in planned.guests) foldedName(guest.name): guest,
    };
    final bool wasDrawn = planned.isDrawn;
    if (names.join('\n') ==
        planned.guests.map((_Guest g) => g.name).join('\n')) {
      return const Superseded();
    }
    planned.guests
      ..clear()
      ..addAll(<_Guest>[
        for (final String name in names)
          switch (before[foldedName(name)]) {
            null => _Guest(name),
            final _Guest old =>
              _Guest(name)
                ..seat = old.seat
                ..isThere = old.isThere
                ..member = old.member
                ..isExact = old.isExact,
          },
      ]);
    if (planned.isTeamPhones) {
      if (wasDrawn) {
        _seatRest(round, planned);
      }
    } else {
      // Wer schon da ist, findet vielleicht erst jetzt seinen Eintrag.
      for (final _Member member in round.present) {
        if (member.name case final String name
            when !member.isHost && planned.guestOf(member) == null) {
          if (_entryFor(planned, name) case final entry?) {
            _takeEntry(entry, member);
          }
        }
      }
    }
    round.version++;
    return const Applied();
  }

  /// Wie viele Namen oder Leute auf jedem Platz sitzen.
  int _sizeOfSeat(_Round round, _Planned planned, int team) =>
      planned.isTeamPhones
      ? planned.guests.where((_Guest g) => g.seat == team).length
      : round.present
            .where((_Member m) => m.seat == team && _isThere(round, m))
            .length;

  int _emptiestSeat(_Round round, _Planned planned, [Iterable<int>? among]) =>
      (among ?? <int>[for (int no = 1; no <= round.teamCount; no++) no]).reduce(
        (int a, int b) =>
            _sizeOfSeat(round, planned, b) < _sizeOfSeat(round, planned, a)
            ? b
            : a,
      );

  /// Alle Namen, die da sind und noch kein Team haben.
  void _seatRest(_Round round, _Planned planned, [Iterable<int>? among]) {
    for (final _Guest guest in planned.guests.toList()..shuffle(_random)) {
      if (guest.isThere && guest.seat == null) {
        guest.seat = _emptiestSeat(round, planned, among);
      }
    }
  }

  RoundOutcome _draw(_Round round, _Planned planned) {
    final List<_Member> players = _players(round, planned);
    final int count = planned.isTeamPhones
        ? planned.guests.where((_Guest g) => g.isThere).length
        : players.length;
    if (count < round.teamCount) {
      throw TeamEmpty(round.teamCount - count);
    }
    for (final _Guest guest in planned.guests) {
      guest.seat = null;
    }
    if (planned.isTeamPhones) {
      _seatRest(round, planned);
    } else {
      for (final _Member member in round.members) {
        member.seat = null;
      }
      for (final (int i, _Member player)
          in (players..shuffle(_random)).indexed) {
        player.seat = i % round.teamCount + 1;
        planned.guestOf(player)?.seat = player.seat;
      }
    }
    round.version++;
    return const Applied();
  }

  /// Wer mit eigenem Handy beim Start ein Team bekommt.
  List<_Member> _players(_Round round, _Planned planned) => <_Member>[
    for (final _Member member in round.present)
      if (_isThere(round, member) && (!member.isHost || planned.leadPlays))
        member,
  ];

  // Starten und hineinkommen ------------------------------------------------

  void _startPlanned(
    _Round round,
    _Planned planned, {
    required bool withoutEmpty,
  }) {
    final List<_Member> players = planned.isTeamPhones
        ? round.present.where((_Member m) => m.seat != null).toList()
        : _players(round, planned);
    // Erst rechnen, dann schreiben: Nach [TeamEmpty] ist nichts verändert.
    final Map<_Member, int> seats = <_Member, int>{
      for (final _Member player in players)
        if (player.seat case final int seat) player: seat,
    };
    int size(int team) => seats.values.where((int s) => s == team).length;
    final List<int> all = <int>[
      for (int no = 1; no <= round.teamCount; no++) no,
    ];
    for (final _Member player in players..shuffle(_random)) {
      seats[player] ??= all.reduce((int a, int b) => size(b) < size(a) ? b : a);
    }
    final List<int> playing = all.where((int no) => size(no) > 0).toList();
    if (playing.length < all.length &&
        (!withoutEmpty || playing.length < PlanRules.minTeams)) {
      final List<int> empty = <int>[
        for (final int no in all)
          if (!playing.contains(no)) no,
      ];
      throw TeamEmpty(empty.length, teams: empty);
    }

    for (final _Guest guest in planned.guests) {
      if (!playing.contains(guest.seat)) {
        guest.seat = null;
      }
    }
    if (planned.isTeamPhones) {
      _seatRest(round, planned, playing);
    }
    round.teamCount = playing.length;
    _lineUp(round, playing);
    for (final MapEntry<_Member, int>(key: _Member player, value: int seat)
        in seats.entries) {
      _assign(player, round.team(seat)!);
    }
  }

  RoundOutcome _enter(_Round round, _Planned planned, _Member member) {
    _requireActive(round);
    final bool isNews =
        member.marked != null ||
        now.difference(member.enteredAt) >= PlanRules.thereFor;
    member
      ..marked = null
      ..enteredAt = now;
    if (round.state != RoundState.running ||
        planned.isTeamPhones ||
        member.isHost ||
        member.team != null) {
      return _change(round, isNews, () {});
    }
    if (_activeRoundOf(member.person!) case final _Round other) {
      throw AlreadyInRound(other.id);
    }
    _assign(
      member,
      round.team(member.seat ?? planned.guestOf(member)?.seat) ??
          _smallestTeam(round),
    );
    round.version++;
    return const Applied();
  }

  RoundOutcome _choose(
    _Round round,
    _Planned planned,
    _Member member,
    ChooseTeam action,
  ) {
    _requireInPlay(round);
    final int? team = action.team;
    final bool isRunning = round.state == RoundState.running;
    if (isRunning && (!planned.isTeamPhones || team == null)) {
      throw const AlreadyRunning();
    }
    if (planned.isTeamPhones
        ? planned.guests.isNotEmpty && !planned.isDrawn
        : planned.settings.assignment != TeamAssignment.choose) {
      throw const RoundRequestRejected('not yours to choose');
    }
    if (team == round.placeOf(member)) {
      return const Superseded();
    }
    _checkTeam(round, team);
    if (!planned.isTeamPhones) {
      member.seat = team;
      planned.guestOf(member)?.seat = team;
      round.version++;
      return const Applied();
    }
    if (isRunning) {
      if (member.team != null) {
        throw const MoveNotPossible();
      }
      if (_activeRoundOf(member.person!) case final _Round other) {
        throw AlreadyInRound(other.id);
      }
    }
    if (team != null) {
      _freePhone(round, team, takeOver: action.takeOver);
    }
    _givePhone(round, member, team);
    return const Applied();
  }

  /// Sorgt dafür, dass [team] kein Handy hat, oder sagt [TeamTaken].
  void _freePhone(_Round round, int team, {required bool takeOver}) {
    for (final _Member holder in round.present) {
      if (round.placeOf(holder) == team) {
        final bool isSilent =
            now.difference(holder.lastSeen) >= RoundRules.leadSilence;
        if (!isSilent || !takeOver) {
          throw TeamTaken(isSilent: isSilent);
        }
        _givePhone(round, holder, null);
      }
    }
  }

  /// Das Handy von [member] spielt ab jetzt für [team]. Ein Ersatzhandy steht
  /// nicht schlechter da als das alte: Es ist dasselbe Team, und Coins bekommt
  /// ohnehin nur eins je Team (J292).
  void _givePhone(_Round round, _Member member, int? team) {
    if (round.state == RoundState.running) {
      member.join(round.team(team));
    } else {
      member.seat = team;
    }
    round.version++;
  }

  /// Die Leitung setzt jemanden um oder trennt ein Teamhandy.
  RoundOutcome _movePlanned(
    _Round round,
    _Planned planned,
    MemberId id,
    int? team,
  ) {
    final _Member target = _presentMember(round, id);
    if (round.placeOf(target) == team) {
      return const Superseded();
    }
    _checkTeam(round, team);
    if (planned.isTeamPhones) {
      if (team != null) {
        _freePhone(round, team, takeOver: false);
      }
      _givePhone(round, target, team);
      return const Applied();
    }
    if (round.state == RoundState.running) {
      if (team == null) {
        throw const MoveNotPossible();
      }
      return _move(round, id, team);
    }
    target.seat = team;
    planned.guestOf(target)?.seat = team;
    round.version++;
    return const Applied();
  }

  // Zeigen ------------------------------------------------------------------

  PlannedRound _plannedOf(
    _Round round,
    _Planned planned,
    _Member me,
    String languageCode,
  ) {
    final int? place = round.placeOf(me);
    final bool seesTeam =
        planned.isTeamPhones && place != null && !planned.hidesNames;
    return PlannedRound(
      settings: planned.settings,
      place: planned.place,
      cityOffset: _cityOffset,
      leadPlays: planned.leadPlays,
      hidesNames: planned.hidesNames,
      news: _newsFor(round, me, languageCode),
      lead: _sightOf(round, me, languageCode),
      canChooseTeam: switch (round.state) {
        RoundState.open =>
          planned.isTeamPhones
              ? planned.guests.isEmpty || planned.isDrawn
              : planned.settings.assignment == TeamAssignment.choose,
        RoundState.running => planned.isTeamPhones && me.team == null,
        RoundState.revealing ||
        RoundState.finished ||
        RoundState.cancelled => false,
      },
      reveal: round.state == RoundState.revealing
          ? _revealOf(round, languageCode)
          : null,
      summary: round.state == RoundState.finished
          ? _summaryOf(round, languageCode)
          : const <StationSummary>[],
      guests: List<RoundGuest>.unmodifiable(<RoundGuest>[
        for (final _Guest guest in planned.guests)
          if (me.isLead || seesTeam && guest.seat == place)
            RoundGuest(
              guest.name,
              team: guest.seat,
              isThere: planned.isTeamPhones
                  ? guest.isThere
                  : guest.member != null && _isThere(round, guest.member!),
              hasJoined: guest.member != null,
            ),
      ]),
    );
  }
}
