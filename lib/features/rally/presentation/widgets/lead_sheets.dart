/// Die Blätter der Spielleitung über einer Seite: unterwegs und im Finale.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/tap_pause.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Merkt sich, welche Blätter offen sind, ob etwas unterwegs ist und warum das
/// Letzte nicht ging.
mixin LeadSheets<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Die offenen Blätter, das oberste zuletzt.
  final List<LeadTask> _tasks = <LeadTask>[];

  final GlobalKey<TapPauseState> _pause = GlobalKey<TapPauseState>();

  /// Ist gerade etwas unterwegs?
  bool isSending = false;

  /// Warum das Letzte nicht ging.
  RallyFailure? failure;

  /// Führt etwas aus und sagt, warum es nicht ging.
  Future<RallyFailure?> send(RoundAction action);

  /// Öffnet ein Blatt.
  void ask(LeadTask task) => setState(() {
    failure = null;
    _tasks.add(task);
  });

  void _back() {
    _pause.currentState?.start();
    setState(() {
      failure = null;
      _tasks.removeLast();
    });
  }

  void _closeAll() {
    _pause.currentState?.start();
    setState(() {
      failure = null;
      _tasks.clear();
    });
  }

  /// Sendet [action]. Mit [said] steht danach kurz ein Satz da.
  Future<bool> run(RoundAction action, {String? said}) async {
    setState(() {
      isSending = true;
      failure = null;
    });
    final RallyFailure? problem = await send(action);
    if (!mounted) {
      return problem == null;
    }
    setState(() {
      isSending = false;
      failure = problem;
    });
    if (problem == null && said != null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(said)));
    }
    return problem == null;
  }

  /// [page] und darüber das offene Blatt. Mit [onLeave] führt die Geste
  /// „Zurück“ dorthin statt aus der Seite.
  Widget withSheets({
    required Widget page,
    required RoundSnapshot round,
    required DateTime now,
    required AppStrings strings,
    VoidCallback? onLeave,
    Duration? left,
    List<int> short = const <int>[],
    RoundInvite? invite,
  }) {
    final LeadTask? task = round.planned?.lead == null
        ? null
        : _tasks.lastOrNull;
    return PopScope<Object?>(
      canPop: onLeave == null && task == null,
      onPopInvokedWithResult: (bool didPop, _) {
        // Das Blatt nimmt die Geste selbst.
        if (!didPop && task == null) {
          onLeave?.call();
        }
      },
      child: TapPause(
        key: _pause,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: ExcludeFocus(
                excluding: task != null,
                child: ExcludeSemantics(excluding: task != null, child: page),
              ),
            ),
            if (task != null) ...<Widget>[
              const Positioned.fill(
                child: ModalBarrier(
                  dismissible: false,
                  color: Color(0x66000000),
                ),
              ),
              Positioned.fill(
                child: LeadRunSheet(
                  key: ValueKey<LeadTask>(task),
                  task: task,
                  round: round,
                  lead: round.planned!.lead!,
                  now: now,
                  left: left,
                  short: short,
                  invite: invite,
                  strings: strings,
                  failure: failure,
                  isBusy: isSending,
                  onRun: run,
                  onAsk: ask,
                  onBack: _tasks.length > 1 ? _back : null,
                  onDone: _tasks.length > 1 ? _back : _closeAll,
                  onClose: _closeAll,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
