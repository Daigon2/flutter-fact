import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/waiting_room_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/waiting_room.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Warteraum (R4): Freunde einladen, sehen, wer da ist, starten.
///
/// Sie zeigt eine offene Runde und was aus ihr wurde, wenn sie abgesagt,
/// abgelaufen oder ohne einen weitergegangen ist. Läuft die Runde, zeigt R7
/// die Seite des Spiels.
class WaitingRoomPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const WaitingRoomPage({
    required this.placeNear,
    required this.onClose,
    this.linkOf,
    this.pictureOf,
    this.onReport,
    this.onShowStart,
    super.key,
  });

  /// „Rallye starten“.
  static const Key startKey = Key('round-room-start');

  /// „Als ein Team spielen“.
  static const Key oneTeamKey = Key('round-room-one-team');

  /// „Runde verlassen“.
  static const Key leaveKey = Key('round-room-leave');

  /// „Runde absagen“.
  static const Key cancelKey = Key('round-room-cancel');

  /// „Neuer Code“.
  static const Key renewKey = Key('round-room-renew');

  /// „Aus der Runde nehmen“.
  static const Key removeKey = Key('round-room-remove');

  /// „Melden“.
  static const Key reportKey = Key('round-room-report');

  /// „Alles klar“.
  static const Key okKey = Key('round-room-ok');

  /// „Noch mal versuchen“, wenn die Rallye ausgeschaltet war.
  static const Key retryKey = Key('round-room-retry');

  /// Was am Startpunkt liegt, `null`, wenn die App nichts kennt.
  final String? Function(RoundPoint point) placeNear;

  /// Zurück. Die Runde bleibt offen.
  final VoidCallback onClose;

  /// Der Link zum Code, sobald es einen gibt (J144).
  final Uri Function(RoundCode code)? linkOf;

  /// Das Bild zum Scannen, sobald es eins gibt (J144).
  final Widget Function(RoundInvite invite)? pictureOf;

  /// Meldet eine Person. `null`: Der Knopf fehlt.
  final ValueChanged<RoundMember>? onReport;

  /// Zeigt den Startpunkt auf der Karte. `null`: Der Knopf fehlt.
  final ValueChanged<RoundPoint>? onShowStart;

  @override
  ConsumerState<WaitingRoomPage> createState() => _WaitingRoomPageState();
}

class _WaitingRoomPageState extends ConsumerState<WaitingRoomPage> {
  Timer? _leadCheck;

  /// Wer zuletzt dazugekommen ist.
  MemberId? _newest;

  @override
  void initState() {
    super.initState();
    _watchLead(ref.read(currentRoundProvider));
  }

  @override
  void dispose() {
    _leadCheck?.cancel();
    super.dispose();
  }

  /// Sieht nach, wenn der Gastgeber lange nichts von sich hören ließ.
  ///
  /// Erst neu lesen, dann entscheiden: Sein Lebenszeichen steht im Stand, und
  /// der hier kann älter sein als sein letztes.
  void _watchLead(CurrentRound now) {
    _leadCheck?.cancel();
    final RoundSnapshot? round = now.snapshot;
    if (round == null || round.state != RoundState.open) {
      return;
    }
    final DateTime time = now.clock!.now;
    final Duration? wait = WaitingRoom(round, time).leadWaitsUntil(time);
    if (wait == null) {
      return;
    }
    _leadCheck = Timer(
      wait,
      () => reportDetached(
        ref.read(currentRoundProvider.notifier).refresh(),
        origin: 'rally.waiting_room.lead_check',
      ),
    );
  }

  void _noticeNewcomer(CurrentRound? before, CurrentRound now) {
    final RoundSnapshot? old = before?.snapshot;
    final RoundSnapshot? round = now.snapshot;
    if (old == null || round == null || old.id != round.id) {
      return;
    }
    final Set<MemberId> known = <MemberId>{
      for (final RoundMember member in old.present) member.id,
    };
    for (final RoundMember member in round.present) {
      if (!known.contains(member.id)) {
        setState(() => _newest = member.id);
      }
    }
  }

  Future<bool> _do(RoundAction action) =>
      ref.read(waitingRoomActionsProvider.notifier).run(action);

  void _run(RoundAction action) =>
      reportDetached(_do(action), origin: 'rally.waiting_room.act');

  Future<void> _ask({
    required String titleKey,
    required String bodyKey,
    required String confirmKey,
    required RoundAction action,
    bool endsHere = false,
  }) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final bool isSure = await confirmRound(
      context,
      title: strings.text(titleKey),
      body: strings.text(bodyKey),
      confirm: strings.text(confirmKey),
      cancel: strings.text('rally.ui.cancel'),
    );
    if (isSure && await _do(action) && endsHere) {
      await _finish();
    }
  }

  /// Räumt weg, was von der Runde noch dasteht, und geht zurück.
  Future<void> _finish() async {
    final CurrentRoundNotifier round = ref.read(currentRoundProvider.notifier)
      ..acknowledgeRemoval();
    final bool isClosed = switch (ref
        .read(currentRoundProvider)
        .snapshot
        ?.state) {
      RoundState.cancelled || RoundState.finished => true,
      RoundState.open ||
      RoundState.running ||
      RoundState.revealing ||
      null => false,
    };
    if (isClosed) {
      // Klappt es ohne Netz nicht, steht die Absage beim nächsten Mal noch
      // einmal da. Das ist kein Grund, hier festzuhängen.
      reportDetached(_dismiss(round), origin: 'rally.waiting_room.dismiss');
    }
    if (mounted) {
      widget.onClose();
    }
  }

  static Future<void> _dismiss(CurrentRoundNotifier round) async {
    try {
      await round.act(const DismissResult(), newOperationId());
    } on RallyFailure {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CurrentRound>(currentRoundProvider, (
      CurrentRound? before,
      CurrentRound now,
    ) {
      _noticeNewcomer(before, now);
      _watchLead(now);
    });
    final AppStrings strings = ref.watch(appStringsProvider);
    final CurrentRound current = ref.watch(currentRoundProvider);
    return RoundPageFrame(
      title: strings.text('round.room.title'),
      backLabel: strings.text('rally.play.back'),
      onBack: widget.onClose,
      children: _blocks(strings, current),
    );
  }

  List<Widget> _blocks(AppStrings strings, CurrentRound current) {
    if (current.wasRemoved) {
      return _over(
        strings,
        symbol: OutingSymbols.hand,
        titleKey: 'rally.play.removed.title',
        bodyKey: 'round.room.removed.body',
      );
    }
    final RoundSnapshot? round = current.snapshot;
    if (round == null) {
      return switch (current.sync) {
        RoundSync.asking ||
        RoundSync.refreshing => <Widget>[_quiet(strings.text('round.sending'))],
        RoundSync.offline => <Widget>[_offline(strings)],
        RoundSync.switchedOff => <Widget>[_switchedOff(strings)],
        RoundSync.updateRequired => <Widget>[_update(strings)],
        RoundSync.live => _over(
          strings,
          symbol: BookSymbols.magnifier,
          titleKey: 'round.room.gone.title',
          bodyKey: 'round.room.cancelled.body',
        ),
      };
    }
    return switch (round.state) {
      RoundState.open => _open(strings, current, round),
      RoundState.running || RoundState.revealing || RoundState.finished =>
        <Widget>[_quiet(strings.text('rally.play.lobby.soon'))],
      RoundState.cancelled =>
        round.closedBecause == RoundClosing.expired
            ? _over(
                strings,
                symbol: OutingSymbols.hourglass,
                titleKey: 'round.room.expired.title',
                bodyKey: 'round.room.expired.body',
              )
            : _over(
                strings,
                symbol: OutingSymbols.hand,
                titleKey: 'round.room.cancelled.title',
                bodyKey: 'round.room.cancelled.body',
              ),
    };
  }

  Widget _quiet(String text) => Semantics(
    liveRegion: true,
    child: WholeWordText(
      text,
      textAlign: TextAlign.center,
      style: roundText(context.factColors, size: 16),
    ),
  );

  Widget _offline(AppStrings strings) => RoundNotice(
    symbol: OutingSymbols.offline,
    tone: RoundTone.warning,
    isLive: true,
    title: strings.text('round.room.offline.title'),
    text: strings.text('round.room.offline.body'),
  );

  Widget _switchedOff(AppStrings strings) => RoundNotice(
    symbol: OutingSymbols.hourglass,
    tone: RoundTone.warning,
    isLive: true,
    text: strings.text('rally.sync.off'),
    child: RoundQuietButton(
      key: WaitingRoomPage.retryKey,
      label: strings.text('rally.round.retry'),
      onPressed: () => reportDetached(
        ref.read(currentRoundProvider.notifier).refresh(),
        origin: 'rally.waiting_room.retry',
      ),
    ),
  );

  Widget _update(AppStrings strings) => RoundNotice(
    symbol: OutingSymbols.phone,
    tone: RoundTone.warning,
    text: strings.text('round.fail.update'),
  );

  List<Widget> _over(
    AppStrings strings, {
    required AppSymbol symbol,
    required String titleKey,
    required String bodyKey,
  }) => <Widget>[
    RoundNotice(
      symbol: symbol,
      isLive: true,
      title: strings.text(titleKey),
      text: strings.text(bodyKey),
    ),
    RoundMainButton(
      key: WaitingRoomPage.okKey,
      label: strings.text('round.room.ok'),
      onPressed: () =>
          reportDetached(_finish(), origin: 'rally.waiting_room.finish'),
    ),
  ];

  List<Widget> _open(
    AppStrings strings,
    CurrentRound current,
    RoundSnapshot round,
  ) {
    // Zur Zeit des Stands, nicht zur jetzigen: Ein alter Stand weiß nicht, ob
    // sich der Gastgeber seitdem gemeldet hat. [_watchLead] holt rechtzeitig
    // einen neuen.
    final WaitingRoom room = WaitingRoom(round, round.serverNow);
    final RoomActing acting = ref.watch(waitingRoomActionsProvider);
    final RoundMember me = round.me;
    final RoundMember? newest = round.memberOf(_newest);
    final Widget? code = switch (round.code) {
      final RoundCode code => _invite(strings, code, isLead: me.isLead),
      null => null,
    };
    return <Widget>[
      if (current.sync == RoundSync.offline) _offline(strings),
      if (current.sync == RoundSync.switchedOff) _switchedOff(strings),
      if (current.sync == RoundSync.updateRequired) _update(strings),
      if (me.isLead)
        ?code
      else ...<Widget>[
        RoundCard(
          isAccent: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: <Widget>[
              RoundKicker(strings.text('rally.play.lobby.kicker')),
              WholeWordText(
                strings.text(
                  'rally.play.lobby.hello',
                  params: <String, String>{'name': roundNameOf(me, strings)},
                ),
                style: roundHeading(context.factColors, 26),
              ),
            ],
          ),
        ),
        _waiting(strings, room),
      ],
      RoundPeople(
        present: round.present,
        strings: strings,
        newest: newest != null && newest.isPresent && !newest.isMe
            ? roundNameOf(newest, strings)
            : null,
        onMore: me.isLead || widget.onReport != null
            ? (RoundMember member) => reportDetached(
                _showMore(member, canRemove: me.isLead),
                origin: 'rally.waiting_room.more',
              )
            : null,
      ),
      RoundNotice(
        symbol: round.teamCount == 1 ? AppSymbols.team : OutingSymbols.flags,
        isLive: true,
        text: strings.text(
          round.teamCount == 1
              ? 'rally.quick.lobby.modeOne'
              : 'rally.quick.lobby.modeTwo',
        ),
      ),
      if (room.mayStart) ..._start(strings, room, acting),
      if (_failureText(acting, strings) case final String text)
        RoundNotice(
          symbol: OutingSymbols.warning,
          tone: RoundTone.warning,
          isLive: true,
          text: text,
        ),
      _facts(strings, round),
      RoundNotice(symbol: AppSymbols.pin, text: strings.text('round.room.tip')),
      if (!me.isLead) ?code,
      _exits(strings, room, acting),
    ];
  }

  Widget _invite(AppStrings strings, RoundCode code, {required bool isLead}) {
    final RoundInvite invite = RoundInvite(
      code,
      link: widget.linkOf?.call(code),
    );
    return RoundCodeCard(
      invite: invite,
      title: strings.text(
        isLead ? 'rally.quick.lobby.kicker' : 'round.room.inviteMore',
      ),
      picture: widget.pictureOf?.call(invite),
    );
  }

  Widget _waiting(AppStrings strings, WaitingRoom room) {
    final RoundMember? lead = room.lead;
    if (lead == null) {
      return RoundNotice(
        symbol: AppSymbols.shoe,
        tone: RoundTone.gold,
        isLive: true,
        text: strings.text('round.room.noLead'),
      );
    }
    final Map<String, String> name = <String, String>{
      'name': roundNameOf(lead, strings),
    };
    return RoundNotice(
      symbol: room.mayStart ? AppSymbols.shoe : OutingSymbols.hourglass,
      tone: RoundTone.gold,
      isLive: true,
      title: room.mayStart
          ? null
          : strings.text('rally.quick.lobby.waitHost', params: name),
      text: room.mayStart
          ? strings.text('round.room.leadSilent', params: name)
          : strings.text('round.room.waitBody'),
    );
  }

  List<Widget> _start(AppStrings strings, WaitingRoom room, RoomActing acting) {
    final bool isFree = acting.phase != SendingPhase.sending;
    final bool isStarting =
        acting.action is StartRound && acting.phase != SendingPhase.idle;
    final Widget oneTeam = RoundQuietButton(
      key: WaitingRoomPage.oneTeamKey,
      label: strings.text('round.room.oneTeam'),
      onPressed: isFree ? () => _run(const SetTeamCount(1)) : null,
    );
    return <Widget>[
      if (room.missing > 0)
        RoundNotice(
          symbol: AppSymbols.team,
          tone: RoundTone.warning,
          text: strings.text('round.room.missing'),
          child: oneTeam,
        )
      else if (room.isUnfair)
        RoundNotice(
          symbol: OutingSymbols.scales,
          tone: RoundTone.warning,
          text: strings.text('rally.quick.lobby.unfair'),
          child: oneTeam,
        ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: <Widget>[
          RoundMainButton(
            key: WaitingRoomPage.startKey,
            label: strings.text(
              !isStarting
                  ? 'rally.quick.lobby.start'
                  : isFree
                  ? 'round.retry'
                  : 'rally.quick.lobby.starting',
            ),
            onPressed: isFree && room.missing == 0
                ? () => _run(const StartRound())
                : null,
          ),
          if (room.missing == 0)
            WholeWordText(
              strings.text(
                room.isAlone ? 'round.room.alone' : 'round.room.ready',
              ),
              textAlign: TextAlign.center,
              style: roundText(context.factColors),
            ),
        ],
      ),
    ];
  }

  /// `null`, wenn der neue Stand schon alles sagt.
  String? _failureText(RoomActing acting, AppStrings strings) =>
      switch (acting.failure) {
        null ||
        LeadRequired() ||
        AlreadyRunning() ||
        RoundOver() ||
        RoundNotFound() ||
        RemovedFromRound() ||
        TeamEmpty() ||
        // Das sagt schon [_switchedOff], mit Knopf.
        RallySwitchedOff() => null,
        final RallyFailure failure => roundFailureText(
          context,
          failure,
          strings,
        ),
      };

  Widget _facts(AppStrings strings, RoundSnapshot round) {
    final String? place = widget.placeNear(round.startPoint);
    final ValueChanged<RoundPoint>? onShowStart = widget.onShowStart;
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: <Widget>[
          if (place != null) ...<Widget>[
            RoundKicker(
              strings.text('round.room.startNear'),
              color: context.factColors.ink2,
            ),
            WholeWordText(place, style: roundHeading(context.factColors, 18)),
          ],
          RoundFacts(<String>[
            if (round.limit case final Duration limit)
              strings.text(
                'round.join.minutes',
                params: <String, String>{'n': '${limit.inMinutes}'},
              ),
            strings.text(
              'round.join.stations',
              params: <String, String>{'n': '${round.stationCount}'},
            ),
          ]),
          if (onShowStart != null)
            RoundQuietButton(
              label: strings.text('round.room.showStart'),
              onPressed: () => onShowStart(round.startPoint),
            ),
        ],
      ),
    );
  }

  Widget _exits(AppStrings strings, WaitingRoom room, RoomActing acting) {
    final bool isLead = room.round.me.isLead;
    VoidCallback? unlessBusy(Future<void> Function() ask) =>
        acting.phase == SendingPhase.sending
        ? null
        : () => reportDetached(ask(), origin: 'rally.waiting_room.ask');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: <Widget>[
        // Allein wäre Gehen dasselbe wie Absagen.
        if (!isLead || !room.isAlone)
          RoundQuietButton(
            key: WaitingRoomPage.leaveKey,
            label: strings.text('round.room.leave'),
            onPressed: unlessBusy(
              () => _ask(
                titleKey: 'round.room.leaveTitle',
                bodyKey: isLead
                    ? 'round.room.leaveLeadBody'
                    : 'round.room.leaveBody',
                confirmKey: 'rally.play.leave.confirm',
                action: const LeaveRound(),
                endsHere: true,
              ),
            ),
          ),
        if (isLead) ...<Widget>[
          RoundQuietButton(
            key: WaitingRoomPage.renewKey,
            label: strings.text('round.room.renew'),
            onPressed: unlessBusy(
              () => _ask(
                titleKey: 'round.room.renewTitle',
                bodyKey: 'round.room.renewBody',
                confirmKey: 'round.room.renew',
                action: const RenewCode(),
              ),
            ),
          ),
          RoundQuietButton(
            key: WaitingRoomPage.cancelKey,
            label: strings.text('round.room.cancel'),
            onPressed: unlessBusy(
              () => _ask(
                titleKey: 'round.room.cancelTitle',
                bodyKey: 'round.room.cancelBody',
                confirmKey: 'round.room.cancelConfirm',
                action: const CancelRound(),
                endsHere: true,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showMore(RoundMember member, {required bool canRemove}) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final VoidCallback? chosen = await showDialog<VoidCallback>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(roundNameOf(member, strings)),
        content: canRemove ? Text(strings.text('round.room.removeInfo')) : null,
        actions: <Widget>[
          TextButton(
            onPressed: () => context.pop(),
            child: Text(strings.text('rally.ui.cancel')),
          ),
          if (widget.onReport case final ValueChanged<RoundMember> onReport)
            TextButton(
              key: WaitingRoomPage.reportKey,
              onPressed: () => context.pop(() => onReport(member)),
              child: Text(strings.text('round.room.report')),
            ),
          if (canRemove)
            TextButton(
              key: WaitingRoomPage.removeKey,
              onPressed: () => context.pop(() => _run(RemoveMember(member.id))),
              child: Text(strings.text('round.room.remove')),
            ),
        ],
      ),
    );
    if (mounted) {
      chosen?.call();
    }
  }
}
