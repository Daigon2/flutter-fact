/// Eine Verabredung aus der Sicht der Eingeladenen (R16): ein Handy für ein
/// Team oder eine Person mit ihrem eigenen.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was Eingeladene sehen.
class MeetGuest extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const MeetGuest({
    required this.open,
    required this.round,
    required this.notices,
    required this.onClose,
    required this.onEnd,
    required this.onShowRound,
    super.key,
  });

  /// Ein Team zur Wahl.
  static Key teamKey(int no) => Key('meet-pick-$no');

  /// „Anderes Team wählen“.
  static const Key otherKey = Key('meet-pick-other');

  /// „Doch nicht dabei“.
  static const Key leaveKey = Key('meet-leave');

  /// Der Stand und was unterwegs ist.
  final OpenAppointment open;

  /// Die Verabredung.
  final RoundSnapshot round;

  /// Was gerade nicht geht.
  final List<Widget> notices;

  /// Zurück.
  final VoidCallback onClose;

  /// Sendet die letzte Aktion hier und schließt danach.
  final Future<void> Function(RoundAction action) onEnd;

  /// Zur Runde, die gerade gespielt wird.
  final VoidCallback onShowRound;

  @override
  ConsumerState<MeetGuest> createState() => _MeetGuestState();
}

class _MeetGuestState extends ConsumerState<MeetGuest> {
  /// „Anderes Team wählen“ ist angetippt.
  bool _isPicking = false;

  RoundSnapshot get _round => widget.round;
  PlannedRound get _planned => widget.round.planned!;
  bool get _isRunning => _round.state == RoundState.running;

  Future<void> _choose(AppStrings strings, int team) async {
    final OpenAppointmentNotifier meeting = ref.read(
      openAppointmentProvider.notifier,
    );
    bool isDone = await meeting.run(ChooseTeam(team));
    if (!mounted) {
      return;
    }
    final RallyFailure? failure = ref.read(openAppointmentProvider).failure;
    if (!isDone && failure is TeamTaken && failure.isSilent) {
      final bool isSure = await confirmRound(
        context,
        title: strings.text(
          'rally.meet.late.take',
          params: <String, String>{'team': teamName(strings, team)},
        ),
        body: strings.text('rally.meet.late.takeBody'),
        confirm: strings.text('rally.meet.late.takeYes'),
        cancel: strings.text('rally.ui.cancel'),
      );
      meeting.acknowledge();
      isDone = isSure && await meeting.run(ChooseTeam(team, takeOver: true));
    }
    if (mounted && isDone) {
      setState(() => _isPicking = false);
    }
  }

  Future<void> _leave(AppStrings strings) async {
    final bool isSure = await confirmRound(
      context,
      title: strings.text('rally.meet.guest.leaveTitle'),
      body: strings.text('rally.meet.guest.leaveBody'),
      confirm: strings.text('rally.meet.guest.leaveYes'),
      cancel: strings.text('rally.ui.cancel'),
    );
    if (isSure) {
      await widget.onEnd(const LeaveRound());
    }
  }

  Future<RallyFailure?> _reveal(RoundAction action) async {
    final bool isDone = await ref
        .read(openAppointmentProvider.notifier)
        .run(action);
    return isDone
        ? null
        : ref.read(openAppointmentProvider).failure ?? const RallyUnavailable();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Ohne Team sieht man dem Finale zu.
    if (_round.state == RoundState.revealing) {
      return RevealPage(
        round: _round,
        clock: widget.open.clock!,
        notices: widget.notices,
        onRun: _reveal,
        onRefresh: ref.read(openAppointmentProvider.notifier).refresh,
        onClose: widget.onClose,
      );
    }
    final DateTime now = widget.open.clock?.now ?? _round.serverNow;
    final bool isBusy = widget.open.phase == SendingPhase.sending;
    final bool hasAccount = ref.watch(roundAccountProvider) != null;
    return RoundPageFrame(
      title: strings.text('rally.meet.home.guestTitle'),
      backLabel: strings.text('rally.play.back'),
      onBack: widget.onClose,
      children: <Widget>[
        ...widget.notices,
        AppointmentCard(round: _round, strings: strings, now: now),
        ..._team(strings, now),
        if (_failure(strings) case final Widget failure) failure,
        RoundNotice(
          symbol: hasAccount ? AppSymbols.coin : AppSymbols.backpack,
          text: strings.text(
            hasAccount ? 'rally.meet.guest.coins' : 'rally.meet.guest.noCoins',
          ),
        ),
        RoundQuietButton(
          key: MeetGuest.leaveKey,
          label: strings.text('rally.meet.guest.leave'),
          onPressed: isBusy
              ? null
              : () =>
                    reportDetached(_leave(strings), origin: 'rally.meet.leave'),
        ),
      ],
    );
  }

  List<Widget> _team(AppStrings strings, DateTime now) {
    final int? team = _round.me.team;
    final bool isTeamPhone = _planned.isTeamPhones;
    if (_isRunning) {
      return isTeamPhone
          ? <Widget>[
              RoundNotice(
                symbol: AppSymbols.shoe,
                tone: RoundTone.gold,
                title: strings.text('rally.meet.late.title'),
                text: strings.text('rally.meet.late.body'),
              ),
              _teams(strings),
            ]
          : const <Widget>[];
    }
    if (team != null && !_isPicking) {
      return <Widget>[_mine(strings, team)];
    }
    if (_planned.canChooseTeam) {
      return <Widget>[
        RoundQuestionBlock(
          question: strings.text(
            isTeamPhone
                ? 'rally.meet.guest.choose'
                : 'rally.meet.guest.chooseOwn',
          ),
          child: _teams(strings),
        ),
      ];
    }
    return <Widget>[_wait(strings, now)];
  }

  /// Noch ohne Team: Bis zum Treffen gibt es nichts zu tun.
  Widget _wait(AppStrings strings, DateTime now) {
    final bool isTeamPhone = _planned.isTeamPhones;
    final int? days = _planned.settings.appointment?.daysFrom(
      _planned.todayAt(now),
    );
    final Map<String, String> lead = <String, String>{
      'lead': leadName(strings, _round),
    };
    final bool isDrawnSoon = isTeamPhone && days != null && days <= 0;
    final FactColors colors = context.factColors;
    Widget text(String key) => WholeWordText(
      strings.text(key, params: lead),
      style: roundText(colors, size: 15),
    );
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          Semantics(
            header: true,
            child: WholeWordText(
              isDrawnSoon
                  ? strings.text('rally.meet.guest.draw')
                  : isTeamPhone || _round.me.name == null
                  ? strings.text('rally.meet.guest.helloPhone')
                  : strings.text(
                      'rally.meet.guest.hello',
                      params: <String, String>{'name': _round.me.name!},
                    ),
              style: roundHeading(colors, 20),
            ),
          ),
          if (isDrawnSoon)
            text('rally.meet.guest.drawBody')
          else ...<Widget>[
            text(
              isTeamPhone
                  ? 'rally.meet.guest.bring'
                  : 'rally.meet.guest.bringOwn',
            ),
            if (days == null || days > 0) text('rally.meet.guest.meanwhile'),
          ],
        ],
      ),
    );
  }

  Widget _mine(AppStrings strings, int team) {
    final FactColors colors = context.factColors;
    final List<String> names = <String>[
      for (final RoundGuest guest in _planned.guestsOf(team))
        if (guest.isThere) guest.name,
    ];
    final bool isTeamPhone = _planned.isTeamPhones;
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          Semantics(
            container: true,
            liveRegion: true,
            child: Row(
              spacing: 14,
              children: <Widget>[
                TeamFlag(team, strings: strings, size: 52),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      WholeWordText(
                        strings.text(
                          isTeamPhone
                              ? 'rally.meet.guest.playsFor'
                              : 'rally.meet.guest.youPlayFor',
                        ),
                        style: roundText(colors),
                      ),
                      WholeWordText(
                        teamName(strings, team),
                        style: roundHeading(colors, 26),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (names.isNotEmpty)
            WholeWordText(
              joinedNames(strings, names),
              style: roundText(colors, size: 16, color: colors.ink),
            ),
          WholeWordText(
            <String>[
              strings.text(
                'rally.meet.guest.soon',
                params: <String, String>{'lead': leadName(strings, _round)},
              ),
              if (isTeamPhone) strings.text('rally.meet.guest.share'),
            ].join(' '),
            style: roundText(colors, size: 15),
          ),
          if (_planned.canChooseTeam)
            RoundQuietButton(
              key: MeetGuest.otherKey,
              label: strings.text('rally.meet.guest.other'),
              onPressed: () => setState(() => _isPicking = true),
            ),
        ],
      ),
    );
  }

  Widget _teams(AppStrings strings) {
    final bool isBusy = widget.open.phase == SendingPhase.sending;
    return MeetRows(<Widget>[
      for (final int no in teamNumbers(_round))
        () {
          final RoundMember? phone = _round.phoneOf(no);
          final bool isTaken =
              _planned.isTeamPhones && phone != null && !phone.isMe;
          final bool isMine = no == _round.me.team;
          return MeetRow(
            key: MeetGuest.teamKey(no),
            leading: TeamFlag(no, strings: strings),
            title: teamName(strings, no),
            detail: isTaken ? strings.text('rally.meet.guest.takenRow') : null,
            trailing: isMine
                ? Icon(Icons.check, color: context.factColors.redText)
                : null,
            // Unterwegs darf ein Ersatz auch ein belegtes antippen.
            onTap: isBusy || isTaken && !_isRunning
                ? null
                : isMine
                ? () => setState(() => _isPicking = false)
                : () => reportDetached(
                    _choose(strings, no),
                    origin: 'rally.meet.choose',
                  ),
          );
        }(),
    ]);
  }

  Widget? _failure(AppStrings strings) {
    final RallyFailure? failure = widget.open.failure;
    return switch (failure) {
      // Dazu kommt die Rückfrage.
      null || TeamTaken(isSilent: true) => null,
      AlreadyInRound() => RoundNotice(
        symbol: OutingSymbols.hand,
        tone: RoundTone.gold,
        isLive: true,
        text: strings.text('rally.meet.fail.elsewhere'),
        child: RoundQuietButton(
          label: strings.text('rally.meet.late.elsewhere'),
          onPressed: widget.onShowRound,
        ),
      ),
      _ => RoundNotice(
        symbol: OutingSymbols.warning,
        tone: RoundTone.warning,
        isLive: true,
        text: failure is TeamTaken && _isRunning
            ? strings.text(
                'rally.meet.late.active',
                params: <String, String>{'lead': leadName(strings, _round)},
              )
            : roundFailureText(context, failure, strings),
      ),
    };
  }
}
