/// Eine Verabredung aus der Sicht der Spielleitung (R16): einladen, ändern, und
/// am Treffpunkt in drei Schritten zum Start.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Wo die Leitung gerade ist. Vor dem Treffen reicht die erste Seite.
enum _Step { home, missing, teams, phones }

/// Was die Spielleitung sieht.
class MeetHost extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const MeetHost({
    required this.open,
    required this.round,
    required this.invite,
    required this.notices,
    required this.onClose,
    required this.onEnd,
    this.onReport,
    super.key,
  });

  /// „Wir sind am Treffpunkt“.
  static const Key goKey = Key('meet-go');

  /// Der große Knopf des Schritts: auslosen, weiter, starten.
  static const Key nextKey = Key('meet-host-next');

  /// „Neu auslosen“.
  static const Key againKey = Key('meet-draw-again');

  /// „Rallye absagen“ oder „Runde beenden“.
  static const Key endKey = Key('meet-end');

  /// Eine Zeile auf „Deine Rallye“.
  static Key rowKey(MeetEdit edit) => Key('meet-row-${edit.name}');

  /// Ein Team mit seinem Handy.
  static Key teamKey(int no) => Key('meet-team-$no');

  /// Der Stand und was unterwegs ist.
  final OpenAppointment open;

  /// Die Verabredung.
  final RoundSnapshot round;

  /// Womit eingeladen wird.
  final RoundInvite? invite;

  /// Was gerade nicht geht.
  final List<Widget> notices;

  /// Zurück.
  final VoidCallback onClose;

  /// Sendet die letzte Aktion hier und schließt danach.
  final Future<void> Function(RoundAction action) onEnd;

  /// Meldet eine Person.
  final ValueChanged<RoundMember>? onReport;

  @override
  ConsumerState<MeetHost> createState() => _MeetHostState();
}

class _MeetHostState extends ConsumerState<MeetHost> {
  _Step _step = _Step.home;

  /// Das Frageblatt darüber.
  MeetEdit? _edit;

  /// Wer gerade umzieht.
  Mover? _mover;

  /// Angetippt und noch nicht beim Server. Wer zehn Leute abhakt, wartet nicht
  /// nach jedem Tipp.
  final Map<Mover, bool> _marks = <Mover, bool>{};
  bool _isMarking = false;

  RoundSnapshot get _round => widget.round;
  PlannedRound get _planned => widget.round.planned!;
  AppStrings get _strings => ref.read(appStringsProvider);
  bool get _isBusy =>
      _isMarking ||
      widget.open.phase == SendingPhase.sending &&
          widget.open.action is! EnterRound;

  /// Mit eigenen Handys: alle, die spielen wollen.
  List<RoundMember> get _players => <RoundMember>[
    for (final RoundMember member in _round.present)
      if (!member.isLead || _planned.leadPlays) member,
  ];

  /// Alle, die ein Team brauchen, als Namen zum Antippen.
  List<Mover> get _people => _planned.isTeamPhones
      ? <Mover>[
          for (final RoundGuest guest in _planned.guests) GuestMover(guest),
        ]
      : <Mover>[
          for (final RoundMember member in _players)
            MemberMover(member, roundNameOf(member, _strings)),
        ];

  bool _isThere(Mover person) => _marks[person] ?? person.isThere;

  bool get _isDrawn => _people.any((Mover person) => person.team != null);

  Future<bool> _run(RoundAction action) =>
      ref.read(openAppointmentProvider.notifier).run(action);

  void _do(Future<void> work, String what) =>
      reportDetached(work, origin: 'rally.meet.$what');

  void _show(_Step step) {
    ref.read(openAppointmentProvider.notifier).acknowledge();
    setState(() => _step = step);
  }

  void _ask(MeetEdit edit, [Mover? mover]) {
    ref.read(openAppointmentProvider.notifier).acknowledge();
    setState(() {
      _edit = edit;
      _mover = mover;
    });
  }

  void _back() => switch (_step) {
    _Step.home => widget.onClose(),
    _Step.missing => _show(_Step.home),
    _Step.teams => _show(_Step.missing),
    _Step.phones => _show(_planned.guests.isEmpty ? _Step.home : _Step.teams),
  };

  void _mark(Mover person) {
    setState(() => _marks[person] = !_isThere(person));
    if (!_isMarking) {
      _do(_sendMarks(), 'mark');
    }
  }

  Future<void> _sendMarks() async {
    _isMarking = true;
    while (mounted && _marks.isNotEmpty) {
      final MapEntry<Mover, bool>(key: Mover person, value: bool isThere) =
          _marks.entries.first;
      final bool isDone = await _run(person.mark(isThere: isThere));
      if (!isDone) {
        // Dann gilt wieder, was der Server weiß.
        _marks.clear();
      } else if (_marks[person] == isThere) {
        _marks.remove(person);
      }
    }
    _isMarking = false;
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _draw({bool isAgain = false}) async {
    if (isAgain &&
        !await confirmRound(
          context,
          title: _strings.text('rally.meet.split.again'),
          body: _strings.text('rally.meet.split.againBody'),
          confirm: _strings.text('rally.meet.split.again'),
          cancel: _strings.text('rally.ui.cancel'),
        )) {
      return;
    }
    if (await _run(const DrawTeams()) && mounted) {
      setState(() => _step = _Step.teams);
    }
  }

  Future<void> _start() async {
    if (await _run(const StartRound()) || !mounted) {
      return;
    }
    final RallyFailure? failure = ref.read(openAppointmentProvider).failure;
    if (failure is! TeamEmpty || _playsWith(failure) < PlanRules.minTeams) {
      return;
    }
    final bool isSure = await confirmRound(
      context,
      title: _strings.text(
        'rally.meet.start.withoutTitle',
        params: <String, String>{
          'teams': joinedNames(_strings, <String>[
            for (final int no in failure.teams) teamName(_strings, no),
          ]),
        },
      ),
      body: _strings.text(
        _planned.isTeamPhones
            ? 'rally.meet.start.withoutPhones'
            : 'rally.meet.start.withoutPeople',
      ),
      confirm: _strings.text('rally.meet.start.withoutYes'),
      cancel: _strings.text('rally.meet.start.wait'),
    );
    if (isSure) {
      await _run(const StartRound(withoutEmpty: true));
    }
  }

  int _playsWith(TeamEmpty failure) => _round.teamCount - failure.teams.length;

  Future<void> _disconnect(int team, RoundMember phone) async {
    final bool isSure = await confirmRound(
      context,
      title: _strings.text(
        'rally.meet.connect.free',
        params: <String, String>{'team': teamName(_strings, team)},
      ),
      body: _strings.text('rally.meet.connect.freeBody'),
      confirm: _strings.text('rally.meet.connect.freeYes'),
      cancel: _strings.text('rally.ui.cancel'),
    );
    if (isSure) {
      await _run(MoveMember(phone.id, null));
    }
  }

  Future<void> _end() async {
    final bool isRunning = _round.state == RoundState.running;
    final bool isSure = await confirmRound(
      context,
      title: _strings.text(
        isRunning ? 'rally.end.title' : 'rally.meet.cancelTitle',
      ),
      body: _strings.text(
        isRunning ? 'rally.end.body' : 'rally.meet.cancelBody',
      ),
      confirm: _strings.text(
        isRunning ? 'rally.end.confirm' : 'rally.meet.cancel',
      ),
      cancel: _strings.text(isRunning ? 'rally.end.cancel' : 'rally.ui.cancel'),
    );
    if (!isSure) {
      return;
    }
    // Nach dem Ende kommt das Ergebnis, nach einer Absage nichts mehr.
    isRunning
        ? await _run(const EndRound())
        : await widget.onEnd(const CancelRound());
  }

  Future<void> _showMore(RoundMember member) async {
    final VoidCallback? chosen = await showDialog<VoidCallback>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(roundNameOf(member, _strings)),
        content: Text(_strings.text('round.room.removeInfo')),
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
          TextButton(
            onPressed: () =>
                context.pop(() => _do(_run(RemoveMember(member.id)), 'remove')),
            child: Text(_strings.text('round.room.remove')),
          ),
        ],
      ),
    );
    if (mounted) {
      chosen?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DateTime now = widget.open.clock?.now ?? _round.serverNow;
    final bool isRunning = _round.state == RoundState.running;
    final _Step step = isRunning ? _Step.home : _step;
    final MeetEdit? edit = isRunning ? null : _edit;
    return PopScope<Object?>(
      canPop: step == _Step.home,
      onPopInvokedWithResult: (bool didPop, _) {
        // Das Frageblatt nimmt die Geste selbst.
        if (!didPop && edit == null) {
          _back();
        }
      },
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: edit != null,
              child: RoundPageFrame(
                key: ValueKey<_Step>(step),
                title: strings.text('rally.meet.home.title'),
                backLabel: strings.text(
                  step == _Step.home ? 'rally.play.back' : 'common.back',
                ),
                onBack: step == _Step.home ? widget.onClose : _back,
                children: <Widget>[
                  ...widget.notices,
                  ...switch (step) {
                    _ when isRunning => _running(strings, now),
                    _Step.home => _home(strings, now),
                    _Step.missing => _missing(strings),
                    _Step.teams => _teams(strings),
                    _Step.phones => _phones(strings),
                  },
                ],
              ),
            ),
          ),
          if (edit != null) ...<Widget>[
            const Positioned.fill(
              child: ModalBarrier(dismissible: false, color: Color(0x66000000)),
            ),
            Positioned.fill(
              child: MeetHostSheet(
                key: ValueKey<MeetEdit>(edit),
                edit: edit,
                round: _round,
                today: _planned.todayAt(now),
                failure: widget.open.failure,
                isBusy: _isBusy,
                mover: _mover,
                strings: strings,
                onRun: _run,
                onClose: () {
                  ref.read(openAppointmentProvider.notifier).acknowledge();
                  setState(() => _edit = null);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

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
          appointmentText(context, strings, settings.appointment),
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
            strings.text(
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

  /// Warum das Letzte nicht ging. Im Frageblatt steht es dort.
  Widget? _failure(AppStrings strings) {
    final RallyFailure? failure = widget.open.failure;
    if (failure == null || _edit != null) {
      return null;
    }
    final String? text = switch (failure) {
      RallyOffline() when widget.open.action is StartRound => strings.text(
        'rally.meet.start.needNet',
      ),
      TeamEmpty() when widget.open.action is StartRound =>
        // Sonst kommt die Rückfrage.
        _playsWith(failure) >= PlanRules.minTeams
            ? null
            : strings.text(
                _planned.isTeamPhones
                    ? 'rally.meet.start.twoPhones'
                    : 'rally.meet.start.twoPeople',
              ),
      TeamEmpty() => strings.text(
        'rally.meet.missing.fewTeams',
        params: <String, String>{'n': '${_round.teamCount}'},
      ),
      _ => roundFailureText(context, failure, strings),
    };
    return text == null
        ? null
        : RoundNotice(
            symbol: OutingSymbols.warning,
            tone: RoundTone.warning,
            isLive: true,
            text: text,
          );
  }
}
