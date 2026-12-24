/// Der Spielen-Tab mit der Frage „Alleine oder mit Freunden?“, der erste
/// Schritt des Prototyps (`screen-challenge.jsx:518-575`), P126.
library;

import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_bubble.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Legt die Rallye vor die Schnitzeljagd.
///
/// * Ohne Schalter steht nur [hunt] da, wie bisher.
/// * In einer Runde steht nur sie da: Die Jagd wartet, und eine neue lässt sich
///   nicht starten (`nv1-rallye-faelle.md`, 1.8a).
/// * Sonst die Auswahl. Läuft eine Jagd, geht sie vor.
class RallyPlayTab extends ConsumerStatefulWidget {
  /// Erzeugt den Tab.
  const RallyPlayTab({
    required this.hunt,
    required this.overviewRequests,
    required this.onOpenRound,
    required this.onNewRound,
    required this.onJoinRound,
    required this.onOpenAppointment,
    required this.onPlanRound,
    super.key,
  });

  /// Die Karte „Solo“.
  static const Key soloKey = Key('rally-play-solo');

  /// Die Karte „Mit Freunden oder Familie“.
  static const Key friendsKey = Key('rally-play-friends');

  /// Die Karte „Rallye planen“.
  static const Key planKey = Key('rally-play-plan');

  /// „Mit Code beitreten“. So heißt der Knopf auch in der Einladung.
  static const Key joinKey = Key('rally-play-join');

  /// „Alles klar“, wenn man aus der Runde genommen wurde.
  static const Key removedKey = Key('rally-play-removed');

  /// Baut die Schnitzeljagd. `onBackToStart` führt zurück zur Auswahl, `null`
  /// ohne Auswahl.
  final Widget Function(VoidCallback? onBackToStart) hunt;

  /// Wie oft der Tab erneut angetippt wurde. Dann beginnt er vorn.
  final int overviewRequests;

  /// Zur eigenen Runde.
  final VoidCallback onOpenRound;

  /// Eine Runde einrichten.
  final VoidCallback onNewRound;

  /// Mit einem Code beitreten.
  final VoidCallback onJoinRound;

  /// Zu einer Verabredung.
  final ValueChanged<RoundId> onOpenAppointment;

  /// Zum Planer, oder zu den eigenen Rallyes, wenn es schon welche gibt.
  final void Function({required bool hasPlans}) onPlanRound;

  @override
  ConsumerState<RallyPlayTab> createState() => _RallyPlayTabState();
}

class _RallyPlayTabState extends ConsumerState<RallyPlayTab> {
  /// Was die Person gewählt hat. `null`: noch nichts.
  bool? _isSolo;

  @override
  void didUpdateWidget(RallyPlayTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.overviewRequests != widget.overviewRequests) {
      _isSolo = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final CurrentRound? own = ref.watch(ownRoundProvider);
    if (own == null) {
      return widget.hunt(null);
    }
    // „Ergebnis ansehen“ auf der Karte führt hierher. Dann steht es auch da.
    ref.listen<bool>(
      huntRunProvider.select((HuntRun? run) => run?.isFinished ?? false),
      (_, _) => setState(() => _isSolo = null),
    );
    final bool hasHunt = ref.watch(
      huntRunProvider.select((HuntRun? run) => run != null),
    );
    final RoundSnapshot? round = own.snapshot;
    if (round != null && ref.watch(roundIsActiveProvider)) {
      _isSolo = null;
      return _page(
        subtitleKey: 'rally.app.quick.title',
        totalSteps: 1,
        children: <Widget>[
          OwnRoundCard(round: round, onOpen: widget.onOpenRound),
          ..._appointments(),
          if (hasHunt)
            RoundNotice(
              symbol: AppSymbols.target,
              text: ref.watch(appStringsProvider).text('round.join.huntWaits'),
            ),
        ],
      );
    }
    // Am Tag der Verabredung geht sie einer Jagd vor, die noch offen steht.
    final bool hasNews =
        round != null && !round.isAppointment ||
        own.wasRemoved ||
        _meetings.any(_isToday);
    if (_isSolo ?? (hasHunt && !hasNews)) {
      return widget.hunt(() => setState(() => _isSolo = false));
    }
    return _choice(own, hasHunt: hasHunt);
  }

  List<RoundSnapshot> get _meetings =>
      ref.watch(appointmentsProvider).value ?? const <RoundSnapshot>[];

  static bool _isToday(RoundSnapshot round) =>
      round.state == RoundState.running ||
      round.planned!.settings.appointment?.daysFrom(
            round.planned!.todayAt(round.serverNow),
          ) ==
          0;

  /// Sicher ist es erst, wenn die Liste da ist. Bis dahin lieber hinsehen, als
  /// jemanden am eigenen Plan vorbei von vorn anfangen zu lassen.
  bool get _mayHavePlans {
    final AsyncValue<List<SavedPlan>> plans = ref.read(allPlansProvider);
    return (plans.value?.isNotEmpty ?? plans.error is! RallySwitchedOff) ||
        ref.read(planDraftsProvider).any((DraftEntry each) => each.isLocal);
  }

  List<Widget> _appointments() => <Widget>[
    for (final RoundSnapshot round in _meetings)
      AppointmentCard(
        round: round,
        strings: ref.watch(appStringsProvider),
        onOpen: () => widget.onOpenAppointment(round.id),
      ),
  ];

  Widget _choice(CurrentRound own, {required bool hasHunt}) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Lädt die Liste schon hier, damit der Tipp auf „Rallye planen“ sie kennt.
    ref.watch(allPlansProvider);
    return _page(
      subtitleKey: 'challenge.step.friends',
      children: <Widget>[
        if (own.wasRemoved)
          RoundNotice(
            symbol: OutingSymbols.hand,
            title: strings.text('rally.play.removed.title'),
            text: strings.text('round.room.removed.body'),
            child: RoundQuietButton(
              key: RallyPlayTab.removedKey,
              label: strings.text('round.room.ok'),
              onPressed: () =>
                  ref.read(currentRoundProvider.notifier).acknowledgeRemoval(),
            ),
          ),
        if (own.snapshot case final RoundSnapshot round
            when !round.isAppointment)
          OwnRoundCard(round: round, onOpen: widget.onOpenRound),
        ..._appointments(),
        _PlayCard(
          key: RallyPlayTab.soloKey,
          symbol: AppSymbols.compass,
          title: strings.text('challenge.select.solo'),
          text: strings.text(
            hasHunt ? 'round.choice.huntRuns' : 'challenge.select.soloDesc',
          ),
          onTap: () => setState(() => _isSolo = true),
        ),
        _PlayCard(
          key: RallyPlayTab.friendsKey,
          symbol: AppSymbols.team,
          title: strings.text('rally.app.quick.title'),
          text: strings.text('rally.app.quick.desc'),
          onTap: widget.onNewRound,
        ),
        _PlayCard(
          key: RallyPlayTab.planKey,
          symbol: BookSymbols.calendar,
          title: strings.text('rally.plan.card.title'),
          text: strings.text('rally.meet.card.body'),
          onTap: () => widget.onPlanRound(hasPlans: _mayHavePlans),
        ),
        RoundQuietButton(
          key: RallyPlayTab.joinKey,
          symbol: OutingSymbols.key,
          label: strings.text('rally.play.join.title'),
          onPressed: widget.onJoinRound,
        ),
      ],
    );
  }

  Widget _page({
    required String subtitleKey,
    required List<Widget> children,
    int totalSteps = 3,
  }) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ChallengeBubble(
                title: strings.text('tab.challenge'),
                subtitle: strings.text(subtitleKey),
                step: 1,
                totalSteps: totalSteps,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eine Möglichkeit zu spielen, `:1723-1739`.
class _PlayCard extends StatelessWidget {
  const _PlayCard({
    required this.symbol,
    required this.title,
    required this.text,
    required this.onTap,
    super.key,
  });

  final AppSymbol symbol;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 15;
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: <Widget>[
        WholeWordText(title, style: roundHeading(colors, 19)),
        WholeWordText(text, style: roundText(colors, size: 13.5)),
      ],
    );
    final Widget sign = TonedSymbol(symbol, size: 38);
    return Semantics(
      button: true,
      container: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: colors.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: isLarge
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: <Widget>[sign, words],
                  )
                : Row(
                    spacing: 14,
                    children: <Widget>[
                      sign,
                      Expanded(child: words),
                      Icon(Icons.chevron_right, size: 20, color: colors.ink3),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
