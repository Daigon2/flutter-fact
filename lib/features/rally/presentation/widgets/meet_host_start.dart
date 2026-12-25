part of 'meet_host.dart';

/// Am Treffpunkt: wer fehlt, eure Teams, die Handys.
extension _AtTheStart on _MeetHostState {
  // Wer fehlt? ----------------------------------------------------------------

  List<Widget> _missing(AppStrings strings) {
    final List<Mover> people = _people;
    final int there = people.where(_isThere).length;
    final bool drawsNow =
        !_isDrawn &&
        (_planned.isTeamPhones ||
            _planned.settings.assignment == TeamAssignment.draw);
    final bool isTooFew = there < _round.teamCount;
    final List<String> notJoined = <String>[
      if (!_planned.isTeamPhones)
        for (final RoundGuest guest in _planned.guests)
          if (!guest.hasJoined) guest.name,
    ];
    return <Widget>[
      RoundQuestionBlock(
        question: strings.text('rally.meet.missing.title'),
        child: WholeWordText(
          strings.text(
            _planned.isTeamPhones
                ? 'rally.meet.missing.body'
                : 'rally.meet.missing.bodyOwn',
          ),
          style: roundText(context.factColors, size: 15),
        ),
      ),
      if (people.isNotEmpty) ...<Widget>[
        MeetChips(<Widget>[
          for (final Mover person in people)
            MeetChip(
              key: person.key,
              label: person.name,
              isCrossed: !_isThere(person),
              spoken: strings.text(
                _isThere(person)
                    ? 'rally.meet.missing.here'
                    : 'rally.meet.missing.away',
                params: <String, String>{'name': person.name},
              ),
              onTap: () => _mark(person),
            ),
        ]),
        Semantics(
          liveRegion: true,
          child: RoundKicker(
            there == 1 && people.length == 1
                ? strings.text('rally.meet.missing.one')
                : strings.text(
                    there == people.length
                        ? 'rally.meet.missing.all'
                        : 'rally.meet.missing.some',
                    params: <String, String>{
                      'n': '$there',
                      if (there != people.length) 'total': '${people.length}',
                    },
                  ),
            color: context.factColors.ink2,
          ),
        ),
      ],
      if (notJoined.isNotEmpty)
        WholeWordText(
          strings.text(
            'rally.meet.missing.notJoined',
            params: <String, String>{'names': notJoined.join(', ')},
          ),
          style: roundText(context.factColors),
        ),
      if (isTooFew)
        RoundNotice(
          symbol: AppSymbols.team,
          tone: RoundTone.gold,
          text: there < PlanRules.minTeams
              ? strings.text('rally.meet.missing.few')
              : strings.text(
                  'rally.meet.missing.fewTeams',
                  params: <String, String>{'n': '${_round.teamCount}'},
                ),
          child: _round.teamCount > PlanRules.minTeams
              ? RoundQuietButton(
                  label: strings.text('rally.meet.teams.title'),
                  onPressed: () => _ask(MeetEdit.teams),
                )
              : null,
        ),
      ?_failure(strings),
      RoundMainButton(
        key: MeetHost.nextKey,
        label: strings.text(
          drawsNow ? 'rally.meet.missing.draw' : 'rally.meet.split.show',
        ),
        onPressed: isTooFew || _isBusy
            ? null
            : drawsNow
            ? () => _do(_draw(), 'draw')
            : () => _show(_Step.teams),
      ),
    ];
  }

  // Eure Teams ----------------------------------------------------------------

  List<Widget> _teams(AppStrings strings) {
    final List<Mover> people = _people.where(_isThere).toList();
    List<Mover> of(int? team) => <Mover>[
      for (final Mover person in people)
        if (person.team == team) person,
    ];
    Widget chips(List<Mover> members) => MeetChips(<Widget>[
      for (final Mover person in members)
        MeetChip(
          key: person.key,
          label: person.name,
          onTap: _isBusy ? null : () => _ask(MeetEdit.move, person),
        ),
    ]);
    final List<Mover> without = of(null);
    return <Widget>[
      RoundQuestionBlock(
        question: strings.text('rally.meet.row.teams'),
        child: WholeWordText(
          strings.text('rally.meet.split.fit'),
          style: roundText(context.factColors, size: 15),
        ),
      ),
      if (without.isNotEmpty)
        RoundCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: <Widget>[
              RoundKicker(strings.text('rally.meet.split.without')),
              chips(without),
            ],
          ),
        ),
      for (final int no in teamNumbers(_round))
        RoundCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: <Widget>[
              Semantics(
                header: true,
                child: Row(
                  spacing: 12,
                  children: <Widget>[
                    TeamFlag(no, strings: strings),
                    Expanded(
                      child: WholeWordText(
                        teamName(strings, no),
                        style: roundHeading(context.factColors, 18),
                      ),
                    ),
                  ],
                ),
              ),
              if (of(no) case final List<Mover> members when members.isNotEmpty)
                chips(members)
              else
                WholeWordText(
                  strings.text('rally.meet.split.nobody'),
                  style: roundText(context.factColors),
                ),
            ],
          ),
        ),
      ?_failure(strings),
      if (_planned.isTeamPhones)
        RoundMainButton(
          key: MeetHost.nextKey,
          label: strings.text('rally.meet.split.toPhones'),
          onPressed: () => _show(_Step.phones),
        )
      else
        _startButton(strings),
      if (_planned.settings.assignment == TeamAssignment.draw)
        RoundQuietButton(
          key: MeetHost.againKey,
          label: strings.text('rally.meet.split.again'),
          onPressed: _isBusy ? null : () => _do(_draw(isAgain: true), 'again'),
        ),
    ];
  }

  Widget _startButton(AppStrings strings) => RoundMainButton(
    key: MeetHost.nextKey,
    label: strings.text(
      widget.open.action is StartRound
          ? switch (widget.open.phase) {
              SendingPhase.idle => 'rally.meet.start',
              SendingPhase.sending => 'round.sending',
              SendingPhase.slow => 'round.retry',
            }
          : 'rally.meet.start',
    ),
    onPressed: _isBusy ? null : () => _do(_start(), 'start'),
  );

  // Ein Handy je Team ---------------------------------------------------------

  List<Widget> _phones(AppStrings strings) {
    final List<int> teams = teamNumbers(_round);
    final int ready = teams
        .where((int no) => _round.phoneOf(no) != null)
        .length;
    final int? mine = _round.me.team;
    return <Widget>[
      if (widget.invite case final RoundInvite invite)
        RoundCodeCard(
          invite: invite,
          title: strings.text('rally.meet.connect.title'),
          text: strings.text('rally.meet.connect.body'),
        ),
      Semantics(
        liveRegion: true,
        child: RoundKicker(
          ready == teams.length
              ? strings.text('rally.meet.connect.all')
              : strings.text(
                  'rally.meet.connect.some',
                  params: <String, String>{
                    'n': '$ready',
                    'total': '${teams.length}',
                  },
                ),
          color: context.factColors.ink2,
        ),
      ),
      MeetRows(<Widget>[
        for (final int no in teams) _phoneRow(strings, no),
        MeetRow(
          key: MeetHost.rowKey(MeetEdit.mine),
          leading: const InkSymbol(OutingSymbols.phone),
          title: strings.text('rally.meet.connect.mine'),
          detail: mine == null ? null : teamName(strings, mine),
          onTap: () => _ask(MeetEdit.mine),
        ),
      ]),
      ?_failure(strings),
      _startButton(strings),
    ];
  }

  Widget _phoneRow(AppStrings strings, int no, {String? detail}) {
    final RoundMember? phone = _round.phoneOf(no);
    return MeetRow(
      key: MeetHost.teamKey(no),
      leading: TeamFlag(no, strings: strings),
      title: teamName(strings, no),
      detail:
          detail ??
          strings.text(
            phone == null
                ? 'rally.meet.connect.waiting'
                : 'rally.meet.connect.ready',
          ),
      trailing: phone == null
          ? null
          : Icon(Icons.check_circle, color: context.factColors.ink),
      onTap: phone == null || phone.isMe || _isBusy
          ? null
          : () => _do(_disconnect(no, phone), 'disconnect'),
    );
  }
}
