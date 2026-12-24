import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_guest.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_host.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Verabredung (R16), vom Anlegen bis zum eigenen Team. Danach übernimmt
/// die Seite der laufenden Runde.
class MeetPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const MeetPage({
    required this.round,
    required this.onClose,
    required this.onShowRound,
    this.linkOf,
    this.onReport,
    super.key,
  });

  /// „Alles klar“, wenn es sie nicht mehr gibt.
  static const Key okKey = Key('meet-ok');

  /// „Noch mal versuchen“.
  static const Key retryKey = Key('meet-retry');

  /// Welche.
  final RoundId round;

  /// Zurück. Verabredet bleibt man.
  final VoidCallback onClose;

  /// Zur Runde, die gerade gespielt wird.
  final VoidCallback onShowRound;

  /// Der Link zum Code, sobald es einen gibt (J144).
  final Uri Function(RoundCode code)? linkOf;

  /// Meldet eine Person. `null`: Der Knopf fehlt.
  final ValueChanged<RoundMember>? onReport;

  @override
  ConsumerState<MeetPage> createState() => _MeetPageState();
}

class _MeetPageState extends ConsumerState<MeetPage> {
  /// Von hier geht es schon woandershin.
  bool _isLeaving = false;

  OpenAppointmentNotifier get _meeting =>
      ref.read(openAppointmentProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Beim Aufbau darf kein Provider geschrieben werden.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        reportDetached(_open(), origin: 'rally.meet.open');
      }
    });
  }

  Future<void> _open() async {
    await _meeting.open(widget.round);
    _followToRound();
  }

  /// Ist aus der Verabredung die eigene Runde geworden, geht es dort weiter.
  void _followToRound() {
    if (!mounted || _isLeaving) {
      return;
    }
    final RoundSnapshot? own = ref.read(currentRoundProvider).snapshot;
    if (own?.id == widget.round && !own!.isAppointment) {
      _isLeaving = true;
      // Nicht mitten in der Meldung eines Providers die Seite wechseln.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) {
            widget.onShowRound();
          }
        })
        ..scheduleFrame();
    }
  }

  Future<void> _end(RoundAction action) async {
    _isLeaving = true;
    if (!await _meeting.run(action)) {
      _isLeaving = false;
      return;
    }
    // Wer selbst absagt, muss es nicht noch einmal lesen.
    final CurrentRoundNotifier own = ref.read(currentRoundProvider.notifier);
    if (ref.read(currentRoundProvider).snapshot?.id == widget.round) {
      reportDetached(_dismiss(own), origin: 'rally.meet.dismiss');
    }
    if (mounted) {
      widget.onClose();
    }
  }

  static Future<void> _dismiss(CurrentRoundNotifier own) async {
    try {
      await own.act(const DismissResult(), newOperationId());
    } on RallyFailure {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen<CurrentRound>(currentRoundProvider, (_, _) => _followToRound())
      ..listen<OpenAppointment>(
        openAppointmentProvider,
        (_, _) => _followToRound(),
      );
    final AppStrings strings = ref.watch(appStringsProvider);
    final OpenAppointment open = ref.watch(openAppointmentProvider);
    final RoundSnapshot? round = open.snapshot;
    final bool isHere = round?.id == widget.round && round!.isAppointment;
    if (isHere && round.me.isLead) {
      return MeetHost(
        open: open,
        round: round,
        invite: round.code == null
            ? null
            : RoundInvite(round.code!, link: widget.linkOf?.call(round.code!)),
        notices: _syncNotices(strings, open),
        onClose: widget.onClose,
        onEnd: _end,
        onReport: widget.onReport,
      );
    }
    if (isHere) {
      return MeetGuest(
        open: open,
        round: round,
        notices: _syncNotices(strings, open),
        onClose: widget.onClose,
        onEnd: _end,
        onShowRound: widget.onShowRound,
      );
    }
    return RoundPageFrame(
      title: strings.text('rally.meet.home.guestTitle'),
      backLabel: strings.text('rally.play.back'),
      onBack: widget.onClose,
      children: _without(strings, open),
    );
  }

  List<Widget> _without(AppStrings strings, OpenAppointment open) {
    final RoundSnapshot? round = open.snapshot;
    // Abgesagt, während hier etwas anderes gespielt wird.
    final bool isCancelled =
        round?.id == widget.round && round?.state == RoundState.cancelled;
    if (!isCancelled && !open.wasRemoved) {
      if (_isLeaving ||
          open.sync == RoundSync.asking ||
          open.sync == RoundSync.refreshing) {
        return <Widget>[
          RoundNotice(
            symbol: OutingSymbols.hourglass,
            isLive: true,
            text: strings.text('round.sending'),
          ),
        ];
      }
      final List<Widget> notices = _syncNotices(strings, open);
      if (notices.isNotEmpty) {
        return notices;
      }
    }
    return <Widget>[
      RoundNotice(
        symbol: OutingSymbols.calendarOver,
        isLive: true,
        title: isCancelled ? strings.text('round.room.cancelled.title') : null,
        text: strings.text(
          open.wasRemoved
              ? 'round.room.removed.body'
              : isCancelled
              ? 'round.room.cancelled.body'
              : 'rally.meet.over.gone',
        ),
      ),
      RoundMainButton(
        key: MeetPage.okKey,
        label: strings.text('round.room.ok'),
        onPressed: widget.onClose,
      ),
    ];
  }

  List<Widget> _syncNotices(AppStrings strings, OpenAppointment open) {
    Widget notice(
      AppSymbol symbol,
      String key, {
      String? titleKey,
      bool canRetry = true,
    }) => RoundNotice(
      symbol: symbol,
      tone: RoundTone.warning,
      isLive: true,
      title: titleKey == null ? null : strings.text(titleKey),
      text: strings.text(key),
      child: canRetry
          ? RoundQuietButton(
              key: MeetPage.retryKey,
              label: strings.text('round.retry'),
              onPressed: () =>
                  reportDetached(_open(), origin: 'rally.meet.retry'),
            )
          : null,
    );
    return switch (open.sync) {
      RoundSync.offline => <Widget>[
        notice(
          OutingSymbols.offline,
          'round.room.offline.body',
          titleKey: 'round.room.offline.title',
        ),
      ],
      RoundSync.switchedOff => <Widget>[
        notice(OutingSymbols.hourglass, 'rally.sync.off'),
      ],
      RoundSync.updateRequired => <Widget>[
        notice(OutingSymbols.phone, 'round.fail.update', canRetry: false),
      ],
      RoundSync.live ||
      RoundSync.asking ||
      RoundSync.refreshing => const <Widget>[],
    };
  }
}
