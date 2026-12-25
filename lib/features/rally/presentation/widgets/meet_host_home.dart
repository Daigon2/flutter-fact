part of 'meet_host.dart';

/// „Deine Rallye“: Termin, Einladung und alles, was sich noch ändern lässt.
extension _Home on _MeetHostState {
  // Deine Rallye --------------------------------------------------------------

  List<Widget> _home(AppStrings strings, DateTime now) {
    final RoundSettings settings = _planned.settings;
    final int? days = settings.appointment?.daysFrom(_planned.todayAt(now));
    // Vor dem Tag geht es ums Einladen, am Tag selbst ums Starten.
    final bool isDay = days == null || days <= 0;
    final int joined = _round.present.length - 1;
    void go() => _show(
      _planned.isTeamPhones && _planned.guests.isEmpty
          ? _Step.phones
          : _Step.missing,
    );
    MeetRow row(
      MeetEdit edit,
      AppSymbol symbol,
      String titleKey,
      String value,
    ) => MeetRow(
      key: MeetHost.rowKey(edit),
      leading: InkSymbol(symbol),
      title: strings.text(titleKey),
      detail: value,
      label: strings.text(
        'rally.meet.row.change',
        params: <String, String>{
          'label': strings.text(titleKey),
          'value': value,
        },
      ),
      onTap: () => _ask(edit),
    );
    return <Widget>[
      AppointmentCard(round: _round, strings: strings, now: now),
      if (days != null && days < 0)
        RoundNotice(
          symbol: OutingSymbols.calendarOver,
          tone: RoundTone.gold,
          text: strings.text('rally.meet.home.pastBody'),
        ),
      if (isDay)
        RoundMainButton(
          key: MeetHost.goKey,
          label: strings.text('rally.meet.go'),
          onPressed: go,
        ),
      if (widget.invite case final RoundInvite invite) ...<Widget>[
        RoundCodeCard(
          invite: invite,
          title: strings.text('rally.meet.invite.title'),
          text: strings.text(
            _planned.isTeamPhones
                ? 'rally.meet.invite.teams'
                : 'rally.meet.invite.own',
          ),
          shareLabel: strings.text('rally.meet.invite.send'),
          shareText: _invitation(strings, invite),
        ),
        WholeWordText(
          '${joined == 0 ? strings.text('rally.meet.joined.none') : strings.plural('rally.meet.joined', joined)}. '
          '${strings.text('rally.meet.invite.again')}',
          style: roundText(context.factColors),
        ),
      ],
      MeetRows(<Widget>[
        row(
          MeetEdit.when,
          BookSymbols.calendar,
          'rally.meet.row.when',
          settings.appointment == null
              ? strings.text('rally.meet.when.open')
              : appointmentText(context, strings, settings.appointment),
        ),
        row(
          MeetEdit.guests,
          OutingSymbols.guestList,
          'rally.meet.row.guests',
          _planned.guests.isEmpty
              ? strings.text('rally.meet.guests.none')
              : strings.plural(
                  'rally.meet.guests.count',
                  _planned.guests.length,
                ),
        ),
        row(
          MeetEdit.phones,
          OutingSymbols.phone,
          'rally.meet.row.phones',
          strings.text(
            _planned.isTeamPhones
                ? 'rally.meet.phones.team'
                : 'rally.meet.phones.own',
          ),
        ),
        row(
          MeetEdit.teams,
          OutingSymbols.flags,
          'rally.meet.row.teams',
          strings.plural('rally.meet.teams.count', _round.teamCount),
        ),
        if (!_planned.isTeamPhones)
          row(
            MeetEdit.split,
            splitSymbol(settings.assignment),
            'rally.meet.row.split',
            strings.text(switch (settings.assignment) {
              TeamAssignment.draw => 'rally.meet.split.draw',
              TeamAssignment.choose => 'rally.meet.split.choose',
              TeamAssignment.fixed => 'rally.meet.split.fixed',
            }),
          ),
        row(
          MeetEdit.leads,
          AppSymbols.team,
          'rally.lead.leads.row',
          leadsText(strings, _round),
        ),
      ]),
      if (!_planned.isTeamPhones && joined > 0)
        RoundPeople(
          present: _round.present,
          strings: strings,
          onMore: (RoundMember member) => _do(_showMore(member), 'more'),
        ),
      if (!isDay)
        RoundQuietButton(
          key: MeetHost.goKey,
          label: strings.text('rally.meet.go'),
          onPressed: go,
        ),
      ?_failure(strings),
      RoundQuietButton(
        key: MeetHost.endKey,
        label: strings.text('rally.meet.cancel'),
        onPressed: _isBusy ? null : () => _do(_end(), 'cancel'),
      ),
    ];
  }

  /// Was die anderen in ihrem Chat lesen, mit allem, was sie brauchen.
  String _invitation(AppStrings strings, RoundInvite invite) {
    final RoundSettings settings = _planned.settings;
    return <String>[
      strings.text(
        'rally.meet.share.intro',
        params: <String, String>{'title': settings.title},
      ),
      if (settings.appointment != null)
        strings.text(
          'rally.meet.share.when',
          params: <String, String>{
            'when': appointmentText(context, strings, settings.appointment),
          },
        ),
      if (_planned.place.isNotEmpty)
        strings.text(
          'rally.meet.share.where',
          params: <String, String>{'place': _planned.place},
        ),
      strings.text(
        _planned.isTeamPhones
            ? 'rally.meet.share.teams'
            : 'rally.meet.share.own',
        params: <String, String>{'code': invite.code.value},
      ),
    ].join('\n');
  }

  Future<void> _showMore(RoundMember member) async {
    final VoidCallback? chosen = await showDialog<VoidCallback>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(roundNameOf(member, _strings)),
        content: member.isHost
            ? null
            : Text(_strings.text('round.room.removeInfo')),
        actions: <Widget>[
          TextButton(
            onPressed: () => context.pop(),
            child: Text(_strings.text('rally.ui.cancel')),
          ),
          if (widget.onReport case final ValueChanged<RoundMember> onReport)
            TextButton(
              onPressed: () => context.pop(() => onReport(member)),
              child: Text(_strings.text('round.room.report')),
            ),
          if (!member.isHost)
            TextButton(
              onPressed: () => context.pop(
                () => _do(_run(RemoveMember(member.id)), 'remove'),
              ),
              child: Text(_strings.text('round.room.remove')),
            ),
        ],
      ),
    );
    if (mounted) {
      chosen?.call();
    }
  }
}
