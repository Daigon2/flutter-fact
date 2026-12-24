import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/quick_start.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_start_picker.dart';
import 'package:fact_app/features/rally/presentation/widgets/route_ticket.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Runde mit Freunden einrichten (R3): Route ansehen, Dauer und Teams
/// wählen, Namen sagen, einladen.
///
/// Was die Seite von außen braucht, steht in `round_setup_providers.dart`,
/// dazu diese Rückrufe. Eingehängt wird sie in R7.
class QuickStartPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const QuickStartPage({
    required this.map,
    required this.attribution,
    required this.mapStart,
    required this.onClose,
    required this.onSignIn,
    required this.onAllowLocation,
    required this.onShowRound,
    this.nameSuggestion,
    super.key,
  });

  /// „Freunde einladen“, für Gäste „Anmelden“.
  static const Key goKey = Key('round-setup-go');

  /// „Andere Route“.
  static const Key anotherKey = Key('round-setup-another');

  /// Öffnet die Karte.
  static const Key pickStartKey = Key('round-setup-pick-start');

  /// Zurück zum eigenen Standort als Start.
  static const Key ownStartKey = Key('round-setup-own-start');

  /// Fragt nach dem Standort.
  static const Key allowKey = Key('round-setup-allow');

  /// Zur Runde, in der man schon ist.
  static const Key existingKey = Key('round-setup-existing');

  /// Die Karte zu [duration].
  static Key durationKey(RoundDuration duration) =>
      Key('round-setup-${duration.minutes}');

  /// Zusammen (1) oder gegeneinander (2).
  static Key teamsKey(int count) => Key('round-setup-teams-$count');

  /// Baut die Karte unter der Fahne, siehe [RoundStartPicker.map].
  final Widget Function(MapSpotPicker picker) map;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Wo die Karte beginnt, wenn das Handy den Standort nicht kennt.
  final RoundPoint mapStart;

  /// Zurück.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden. Das Formular bleibt stehen.
  final VoidCallback onSignIn;

  /// Fragt nach der Freigabe des Standorts.
  final VoidCallback onAllowLocation;

  /// Die Runde ist da, oder man war schon in einer.
  final VoidCallback onShowRound;

  /// Der eigene Name, zum Antippen.
  final String? nameSuggestion;

  @override
  ConsumerState<QuickStartPage> createState() => _QuickStartPageState();
}

class _QuickStartPageState extends ConsumerState<QuickStartPage> {
  bool _isPicking = false;

  QuickStartNotifier get _form => ref.read(quickStartProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Beim Aufbau darf kein Provider geschrieben werden.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _form.reopen();
      }
    });
  }

  Future<void> _go() async {
    if (await _form.open() && mounted) {
      widget.onShowRound();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final QuickStart form = ref.watch(quickStartProvider);
    if (_isPicking) {
      return _picker();
    }
    final RoundSnapshot? round = ref.watch(currentRoundProvider).snapshot;
    final bool isInRound =
        round?.state == RoundState.open || round?.state == RoundState.running;
    return RoundPageFrame(
      title: strings.text('rally.quick.kicker'),
      backLabel: strings.text('rally.quick.back'),
      onBack: widget.onClose,
      children: isInRound
          ? <Widget>[_existing(strings)]
          : <Widget>[
              RouteTicket(
                title: strings.text('rally.quick.title'),
                text: strings.text('round.setup.body'),
                child: _route(strings, form),
              ),
              RoundQuestionBlock(
                question: strings.text('rally.quick.duration'),
                child: _Durations(
                  selected: form.duration,
                  unit: strings.text('round.setup.minutes'),
                  onSelect: _form.chooseDuration,
                ),
              ),
              RoundQuestionBlock(
                question: strings.text('rally.quick.how'),
                child: Column(
                  spacing: 12,
                  children: <Widget>[
                    RoundOption(
                      key: QuickStartPage.teamsKey(1),
                      symbol: AppSymbols.team,
                      title: strings.text('rally.quick.together'),
                      text: strings.text('rally.quick.togetherDesc'),
                      isSelected: form.teamCount == 1,
                      onSelect: () => _form.chooseTeams(1),
                    ),
                    RoundOption(
                      key: QuickStartPage.teamsKey(2),
                      symbol: OutingSymbols.flags,
                      title: strings.text('rally.quick.versus'),
                      text: strings.text('rally.quick.versusDesc'),
                      isSelected: form.teamCount == 2,
                      onSelect: () => _form.chooseTeams(2),
                    ),
                  ],
                ),
              ),
              RoundNameField(
                value: form.name,
                label: strings.text('rally.quick.name'),
                hint: strings.text('rally.quick.nameHint'),
                placeholder: strings.text('rally.quick.namePh'),
                error: roundNameErrorText(
                  strings,
                  problem: form.nameProblem,
                  failure: form.failure,
                ),
                suggestion: widget.nameSuggestion,
                suggestionLabel: strings.text(
                  'rally.play.join.suggest',
                  params: <String, String>{'name': widget.nameSuggestion ?? ''},
                ),
                onChanged: _form.rename,
                onDone: () {},
              ),
              _goBlock(strings, form),
            ],
    );
  }

  Widget _picker() {
    final RoundPosition position = ref.read(roundPositionProvider);
    final QuickStart form = ref.read(quickStartProvider);
    // Was hier bestätigt wird, sehen alle mit dem Code. Die Karte beginnt
    // deshalb nur in der Nähe; genauer wird es erst, wer sie selbst schiebt.
    final RoundPoint? near = switch (position) {
      PositionKnown(:final RoundPoint point) => point.coarse,
      _ => null,
    };
    return RoundStartPicker(
      map: widget.map,
      attribution: widget.attribution,
      initial:
          (form.route?.isMoved ?? true ? null : form.sharedStart) ??
          // Zu ungenau für einen Start, für den Ausschnitt reicht es.
          near ??
          widget.mapStart,
      own: position is PositionKnown && position.isGoodEnough ? near : null,
      onBack: () => setState(() => _isPicking = false),
      onDone: (RoundPoint point) {
        _form.chooseStart(point);
        setState(() => _isPicking = false);
      },
    );
  }

  Widget _route(AppStrings strings, QuickStart form) {
    final RoundPosition position = ref.watch(roundPositionProvider);
    final AsyncValue<RoundRoutePlanner> planner = ref.watch(
      roundRoutePlannerProvider,
    );
    final Widget pick = TicketButton(
      key: QuickStartPage.pickStartKey,
      label: strings.text(
        form.route == null
            ? 'round.setup.start.pick'
            : 'round.setup.start.other',
      ),
      onPressed: () => setState(() => _isPicking = true),
    );
    final bool hasOwn = position is PositionKnown && position.isGoodEnough;
    final Widget own = TicketButton(
      key: QuickStartPage.ownStartKey,
      label: strings.text('round.setup.start.own'),
      onPressed: () => _form.chooseStart(null),
    );
    if (form.route case final RoundRoute route) {
      return RouteOverview(
        route: route,
        hasChosenStart: form.hasChosenStart,
        strings: strings,
        language: ref.watch(appLanguageProvider),
        note: form.hasNoOther ? strings.text('round.setup.noOther') : null,
        actions: <Widget>[
          TicketButton(
            key: QuickStartPage.anotherKey,
            label: strings.text('round.setup.another'),
            onPressed: _form.another,
          ),
          pick,
          if (form.hasChosenStart && hasOwn) own,
        ],
      );
    }
    if (form.isTooThin) {
      return TicketStatus(
        symbol: AppSymbols.compass,
        text: strings.text(
          form.duration == RoundDuration.ninety
              ? 'round.setup.tooThin'
              : 'round.setup.tooThinLonger',
          params: <String, String>{'n': '${form.duration.minutes}'},
        ),
        actions: <Widget>[pick, if (form.hasChosenStart && hasOwn) own],
      );
    }
    if (!form.hasChosenStart) {
      switch (position) {
        case PositionSearching():
          return TicketStatus(
            symbol: OutingSymbols.position,
            text: strings.text('rally.quick.start.waiting'),
            actions: <Widget>[pick],
          );
        case PositionMissing(:final bool canAsk):
          return TicketStatus(
            symbol: AppSymbols.foldedMap,
            text: strings.text('round.setup.start.missing'),
            actions: <Widget>[
              pick,
              if (canAsk)
                TicketButton(
                  key: QuickStartPage.allowKey,
                  label: strings.text('round.setup.start.allow'),
                  onPressed: widget.onAllowLocation,
                ),
            ],
          );
        case PositionKnown(isGoodEnough: false):
          return TicketStatus(
            symbol: AppSymbols.foldedMap,
            text: strings.text('round.setup.start.vague'),
            actions: <Widget>[pick],
          );
        case PositionKnown():
      }
    }
    return TicketStatus(
      symbol: planner.hasError ? OutingSymbols.offline : AppSymbols.compass,
      text: strings.text(
        planner.hasError && !planner.isLoading
            ? 'round.setup.start.loadFailed'
            : 'round.setup.start.loading',
      ),
    );
  }

  Widget _goBlock(AppStrings strings, QuickStart form) {
    if (RoundAccess.standard.openNeedsAccount &&
        ref.watch(roundAccountProvider) == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          RoundNotice(
            symbol: OutingSymbols.key,
            tone: RoundTone.gold,
            text: strings.text('round.setup.needsAccount'),
          ),
          RoundMainButton(
            key: QuickStartPage.goKey,
            label: strings.text('auth.signIn'),
            onPressed: widget.onSignIn,
          ),
        ],
      );
    }
    final RallyFailure? failure = form.failure;
    final bool canGo =
        form.route != null && form.sending != SendingPhase.sending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: <Widget>[
        if (failure != null && failure is! NameNotAllowed)
          RoundNotice(
            symbol: OutingSymbols.warning,
            tone: RoundTone.warning,
            isLive: true,
            text: roundFailureText(context, failure, strings),
          ),
        RoundMainButton(
          key: QuickStartPage.goKey,
          label: strings.text(switch (form.sending) {
            SendingPhase.idle =>
              failure is RallyOffline || failure is RallyUnavailable
                  ? 'round.retry'
                  : 'round.setup.invite',
            SendingPhase.sending => 'round.sending',
            SendingPhase.slow => 'round.retry',
          }),
          onPressed: canGo
              ? () => reportDetached(_go(), origin: 'rally.quick_start.open')
              : null,
        ),
      ],
    );
  }

  Widget _existing(AppStrings strings) => RoundCard(
    isAccent: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        WholeWordText(
          strings.text('round.setup.existing.title'),
          style: roundHeading(context.factColors, 22),
        ),
        const SizedBox(height: 6),
        WholeWordText(
          strings.text('round.setup.existing.body'),
          style: roundText(context.factColors),
        ),
        const SizedBox(height: 18),
        RoundMainButton(
          key: QuickStartPage.existingKey,
          label: strings.text('round.existing.back'),
          onPressed: widget.onShowRound,
        ),
      ],
    ),
  );
}

/// 30, 60 oder 90 Minuten.
class _Durations extends StatelessWidget {
  const _Durations({
    required this.selected,
    required this.unit,
    required this.onSelect,
  });

  final RoundDuration selected;
  final String unit;
  final ValueChanged<RoundDuration> onSelect;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TextStyle number = FactTypography.emphasis.copyWith(
      fontSize: 24,
      height: 1.1,
      color: colors.ink,
    );
    final TextStyle small = roundText(colors, size: 13);
    return Row(
      spacing: 10,
      children: <Widget>[
        for (final RoundDuration duration in RoundDuration.values)
          Expanded(
            child: RoundPick(
              key: QuickStartPage.durationKey(duration),
              isSelected: duration == selected,
              onSelect: () => onSelect(duration),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                // Bei dreifacher Schrift passt „Min“ nicht mehr in ein
                // Drittel. Dann wird es etwas kleiner, bricht aber nicht.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: <Widget>[
                      Text('${duration.minutes}', style: number),
                      Text(unit, style: small),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
