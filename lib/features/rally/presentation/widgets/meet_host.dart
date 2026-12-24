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
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'meet_host_home.dart';
part 'meet_host_start.dart';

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

  /// „Rallye absagen“.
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

  DateTime get _now => widget.open.clock?.now ?? _round.serverNow;
  PlannedRound get _planned => widget.round.planned!;
  AppStrings get _strings => ref.read(appStringsProvider);
  bool get _isBusy =>
      _isMarking ||
      widget.open.phase == SendingPhase.sending &&
          widget.open.action is! EnterRound;

  /// Mit eigenen Handys: alle, die spielen wollen.
  List<RoundMember> get _players => <RoundMember>[
    for (final RoundMember member in _round.present)
      if (!member.isHost || _planned.leadPlays) member,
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
    final bool isSure = await confirmRound(
      context,
      title: _strings.text('rally.meet.cancelTitle'),
      body: _strings.text('rally.meet.cancelBody'),
      confirm: _strings.text('rally.meet.cancel'),
      cancel: _strings.text('rally.ui.cancel'),
    );
    if (isSure) {
      await widget.onEnd(const CancelRound());
    }
  }

  Future<RallyFailure?> _leadOn(RoundAction action) async => await _run(action)
      ? null
      : ref.read(openAppointmentProvider).failure ?? const RallyUnavailable();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DateTime now = _now;
    if (_round.state == RoundState.running) {
      return LeadRunView(
        round: _round,
        clock: widget.open.clock!,
        isLive: widget.open.sync == RoundSync.live,
        notices: widget.notices,
        backLabel: strings.text('rally.play.back'),
        invite: widget.invite,
        onRun: _leadOn,
        onClose: widget.onClose,
      );
    }
    if (_round.state == RoundState.revealing) {
      return RevealPage(
        round: _round,
        clock: widget.open.clock!,
        notices: widget.notices,
        onRun: _leadOn,
        onRefresh: ref.read(openAppointmentProvider.notifier).refresh,
        onClose: widget.onClose,
      );
    }
    final _Step step = _step;
    final MeetEdit? edit = _edit;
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
            child: ExcludeFocus(
              excluding: edit != null,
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
                      _Step.home => _home(strings, now),
                      _Step.missing => _missing(strings),
                      _Step.teams => _teams(strings),
                      _Step.phones => _phones(strings),
                    },
                  ],
                ),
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
                cityTime: () => _planned.cityTimeAt(_now),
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
