part of 'meet_host.dart';

/// Während die Rallye läuft.
extension _OnTheRun on _MeetHostState {
  // Unterwegs, ohne eigenes Team ----------------------------------------------

  /// Wie weit alle sind. Punkte stehen hier nicht (J245), und mehr kann die
  /// Leitung erst mit R17.
  List<Widget> _running(AppStrings strings, DateTime now) => <Widget>[
    RoundQuestionBlock(
      question: strings.text('rally.meet.run.title'),
      child: WholeWordText(
        strings.text('rally.meet.run.body'),
        style: roundText(context.factColors, size: 15),
      ),
    ),
    MeetRows(<Widget>[
      for (final RoundTeam team in _round.teams)
        if (_planned.isTeamPhones)
          _phoneRow(
            strings,
            team.no,
            detail: <String>[
              _progress(strings, team),
              if (_round.phoneOf(team.no) == null)
                strings.text('rally.meet.run.noPhone'),
            ].join(' · '),
          )
        else
          MeetRow(
            leading: TeamFlag(team.no, strings: strings),
            title: teamName(strings, team.no),
            detail: _progress(strings, team),
          ),
    ]),
    if (widget.invite case final RoundInvite invite when _planned.isTeamPhones)
      RoundCodeCard(
        invite: invite,
        title: strings.text('rally.meet.connect.title'),
        text: strings.text('rally.meet.run.spare'),
      ),
    ?_failure(strings),
    RoundQuietButton(
      key: MeetHost.endKey,
      label: strings.text('rally.end.button'),
      onPressed: _isBusy ? null : () => _do(_end(), 'end'),
    ),
  ];

  String _progress(AppStrings strings, RoundTeam team) => team.isFinished
      ? strings.text('rally.meet.run.finished')
      : strings.text(
          'rally.meet.run.progress',
          params: <String, String>{
            'done': '${team.done}',
            'total': '${team.total}',
          },
        );
}
