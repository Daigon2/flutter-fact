/// Das Finale einer geplanten Rallye (R18, `nv1-rallye.md` 6.12).
///
/// Alle Handys zeigen denselben Schritt, die Leitung blättert. Gerechnet wird
/// hier nichts: Was nicht im Stand steht, ist noch geheim.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_sheets.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_estimate.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_places.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_start.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Seite.
class RevealPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const RevealPage({
    required this.round,
    required this.clock,
    required this.notices,
    required this.onRun,
    required this.onRefresh,
    required this.onClose,
    this.onLeave,
    super.key,
  });

  /// Der große Knopf: ein Schritt weiter oder Schluss.
  static const Key nextKey = Key('reveal-next');

  /// „Direkt zum Ergebnis“.
  static const Key skipKey = Key('reveal-skip');

  /// „Punkte ändern“.
  static const Key pointsKey = Key('reveal-points');

  /// „Verlassen“.
  static const Key leaveKey = Key('reveal-leave');

  /// Die Runde in der Auflösung.
  final RoundSnapshot round;

  /// Die Uhr des Servers.
  final RoundClock clock;

  /// Was gerade nicht geht.
  final List<Widget> notices;

  /// Führt etwas aus und sagt, warum es nicht ging.
  final Future<RallyFailure?> Function(RoundAction action) onRun;

  /// Liest den Stand neu.
  final Future<void> Function() onRefresh;

  /// Zurück. Dabei bleibt man.
  final VoidCallback onClose;

  /// Verlässt die Runde. Ohne Angabe fehlt der Knopf.
  final VoidCallback? onLeave;

  @override
  ConsumerState<RevealPage> createState() => _RevealPageState();
}

class _RevealPageState extends ConsumerState<RevealPage>
    with LeadSheets<RevealPage> {
  Timer? _silence;

  /// Kam der letzte Schritt von der Tastatur?
  bool _isByKey = false;

  RoundSnapshot get _round => widget.round;
  RoundReveal get _reveal => widget.round.planned!.reveal!;

  @override
  Future<RallyFailure?> send(RoundAction action) => widget.onRun(action);

  @override
  void initState() {
    super.initState();
    _watchLead();
  }

  @override
  void didUpdateWidget(RevealPage old) {
    super.didUpdateWidget(old);
    if (!identical(old.round, widget.round)) {
      _watchLead();
      final int? before = old.round.planned?.reveal?.step;
      if (before != _reveal.step && _reveal.isComplete) {
        unawaited(HapticFeedback.mediumImpact());
      }
    }
  }

  @override
  void dispose() {
    _silence?.cancel();
    super.dispose();
  }

  /// Liest neu, sobald die Leitung zu lange still ist.
  ///
  /// Erst lesen, dann entscheiden: Ihr Lebenszeichen steht im Stand, und der
  /// hier kann älter sein als ihr letztes.
  void _watchLead() {
    _silence?.cancel();
    if (_mayTurn) {
      return;
    }
    final DateTime lastSign = _round.present
        .where((RoundMember member) => member.isLead)
        .map((RoundMember member) => member.lastSeen)
        .reduce((DateTime a, DateTime b) => a.isAfter(b) ? a : b);
    final Duration wait = lastSign
        .add(PlanRules.revealSilence)
        .difference(widget.clock.now);
    _silence = Timer(
      (wait.isNegative ? Duration.zero : wait) + const Duration(seconds: 1),
      () => reportDetached(widget.onRefresh(), origin: 'rally.reveal.silence'),
    );
  }

  /// Zur Zeit des Stands, nicht zur jetzigen, siehe [_watchLead].
  bool get _mayTurn => _round.mayReveal(_round.serverNow);

  void _do(RoundAction action) =>
      reportDetached(run(action), origin: 'rally.reveal.act');

  Future<void> _skip(AppStrings strings) async {
    if (await confirmRound(
          context,
          title: strings.text('rally.reveal.skip.title'),
          body: strings.text('rally.reveal.skip.body'),
          confirm: strings.text('rally.reveal.skip.yes'),
          cancel: strings.text('rally.ui.cancel'),
        ) &&
        mounted) {
      await run(const EndRound());
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundReveal reveal = _reveal;
    final RallyFailure? failure = this.failure;
    final bool isLead = _round.me.isLead;
    return withSheets(
      round: _round,
      now: _round.serverNow,
      strings: strings,
      page: RoundPageFrame(
        // Jeder Schritt beginnt oben.
        key: ValueKey<int>(reveal.step),
        title: strings.text(switch (reveal.stage) {
          RevealStart() => 'rally.reveal.title',
          RevealEstimate() => 'rally.reveal.estimate',
          RevealPlaces() => 'rally.reveal.places',
        }),
        backLabel: strings.text('rally.play.back'),
        onBack: widget.onClose,
        footer: _mayTurn ? _buttons(strings, reveal) : const <Widget>[],
        children: <Widget>[
          ...widget.notices,
          if (failure != null)
            RoundNotice(
              symbol: OutingSymbols.warning,
              tone: RoundTone.warning,
              isLive: true,
              text: roundFailureText(context, failure, strings),
            ),
          ...RoundNewsCard.of(ref, _round),
          if (_mayTurn && !isLead && !reveal.isComplete)
            RoundNotice(
              symbol: OutingSymbols.hourglass,
              tone: RoundTone.gold,
              isLive: true,
              text: strings.text(
                'rally.reveal.silent',
                params: <String, String>{'lead': leadName(strings, _round)},
              ),
            ),
          switch (reveal.stage) {
            final RevealStart stage => RevealStartView(
              stage: stage,
              round: _round,
              strings: strings,
              mayTurn: _mayTurn,
            ),
            final RevealEstimate stage => RevealEstimateView(
              stage: stage,
              round: _round,
              strings: strings,
            ),
            final RevealPlaces stage => RevealPlacesView(
              stage: stage,
              round: _round,
              strings: strings,
            ),
          },
          if (isLead && reveal.canCorrect)
            RoundQuietButton(
              key: RevealPage.pointsKey,
              label: strings.text('rally.lead.points'),
              onPressed: () => ask(leadTask(LeadQuestion.scores)),
            ),
          if (widget.onLeave case final VoidCallback leave when !isLead)
            Center(
              child: PlayLink(
                strings.text('rally.play.leave'),
                key: RevealPage.leaveKey,
                onPressed: isSending ? null : leave,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buttons(AppStrings strings, RoundReveal reveal) {
    final bool isLast = reveal.isComplete;
    return <Widget>[
      _Settled(
        // Mit dem Schritt fängt die Sperre neu an.
        key: ValueKey<int>(reveal.step),
        isChosen: _isByKey,
        child: RoundMainButton(
          key: RevealPage.nextKey,
          label: strings.text(_nextKey(reveal.stage)),
          onPressed: isSending
              ? null
              : () {
                  _isByKey = _Settled.isChosenByKey;
                  _do(isLast ? const EndRound() : RevealNext(reveal.step));
                },
        ),
      ),
      if (!isLast)
        PlayLink(
          strings.text('rally.reveal.skip'),
          key: RevealPage.skipKey,
          onPressed: isSending
              ? null
              : () =>
                    reportDetached(_skip(strings), origin: 'rally.reveal.skip'),
        ),
    ];
  }

  /// Was als Nächstes kommt.
  String _nextKey(RevealStage stage) => switch (stage) {
    RevealStart(estimates: 0) => 'rally.reveal.go.places',
    RevealStart() => 'rally.reveal.go.estimate',
    RevealEstimate(:final EstimateResult result) when result.value == null =>
      'rally.reveal.go.value',
    RevealEstimate(:final int no, :final int count) when no < count =>
      'rally.reveal.go.next',
    RevealEstimate() => 'rally.reveal.go.places',
    RevealPlaces(hidden: 0) when _round.me.isLead => 'rally.reveal.go.end',
    RevealPlaces(hidden: 0) => 'rally.answer.toResult',
    RevealPlaces(hidden: 1) => 'rally.reveal.go.winner',
    RevealPlaces() => 'rally.reveal.go.place',
  };
}

/// Nimmt im ersten Augenblick nichts an: Ein Doppeltipp soll nicht zwei
/// Schritte weit gehen, zurück geht es nicht.
class _Settled extends StatefulWidget {
  const _Settled({required this.isChosen, required this.child, super.key});

  static const Duration _pause = Duration(milliseconds: 700);

  /// Hat gerade die Tastatur einen Knopf in so einer Sperre gewählt?
  static bool get isChosenByKey {
    final FocusManager manager = FocusManager.instance;
    return manager.highlightMode == FocusHighlightMode.traditional &&
        manager.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<_Settled>() !=
            null;
  }

  /// Nach der Pause wieder gewählt: Die Seite ist neu, und wer mit Enter
  /// blättert, fing sonst nach jedem Schritt von vorn an (P146).
  final bool isChosen;

  final Widget child;

  @override
  State<_Settled> createState() => _SettledState();
}

class _SettledState extends State<_Settled> {
  final FocusNode _node = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  void _onSettled() {
    // Wer inzwischen selbst etwas gewählt hat, behält es.
    if (widget.isChosen &&
        FocusManager.instance.primaryFocus is FocusScopeNode) {
      _node.traversalDescendants.firstOrNull?.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: _Settled._pause,
    onEnd: _onSettled,
    builder: (BuildContext context, double t, Widget? child) =>
        IgnorePointer(ignoring: t < 1, child: child),
    child: Focus(
      focusNode: _node,
      includeSemantics: false,
      child: widget.child,
    ),
  );
}
