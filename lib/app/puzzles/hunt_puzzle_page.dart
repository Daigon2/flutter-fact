import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Das Rätsel einer Station der Schnitzeljagd, `PuzzleSheet` aus der PWA mit
/// ihrem Übergang zur nächsten Station.
///
/// Hier treffen sich vier Features: die Jagd (`challenges`), das Rätsel
/// (`puzzles`), das Sammeln (`discovery`) und die Coins. Nur `lib/app/` darf
/// sie alle sehen (Regel 10).
///
/// Den Ausgang der Station trägt diese Seite ein, sobald der Server ihn
/// gemeldet hat, nicht erst beim Weitertippen. Wer sie vorher schließt,
/// verliert nichts.
class HuntPuzzlePage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const HuntPuzzlePage({
    required this.stopIndex,
    required this.onClose,
    required this.onSignIn,
    required this.onShowResult,
    required this.onOpenStory,
    super.key,
  });

  /// Weiter zur nächsten Station oder zum Ergebnis.
  static const Key nextKey = Key('hunt-puzzle-next');

  /// Öffnet die Geschichte des Orts, erst wenn das Rätsel erledigt ist.
  static const Key storyKey = Key('hunt-puzzle-story');

  /// Sammelt den Fakt der Station nach.
  static const Key collectKey = Key('hunt-puzzle-collect');

  /// Bestätigt das Überspringen.
  static const Key confirmSkipKey = Key('hunt-puzzle-skip-confirm');

  /// Die Station, ab 0.
  final int stopIndex;

  /// Zurück zur Karte.
  final VoidCallback onClose;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  /// Führt zum Ergebnis der Jagd.
  final VoidCallback onShowResult;

  /// Öffnet die Geschichte des Fakts. Zurück geht es genau hierher (E-520).
  final ValueChanged<int> onOpenStory;

  @override
  ConsumerState<HuntPuzzlePage> createState() => _HuntPuzzlePageState();
}

class _HuntPuzzlePageState extends ConsumerState<HuntPuzzlePage> {
  @override
  Widget build(BuildContext context) {
    final HuntRun? run = ref.watch(huntRunProvider);
    if (run == null ||
        widget.stopIndex < 0 ||
        widget.stopIndex >= run.stops.length) {
      // Die Jagd ist inzwischen zu Ende, etwa durch ein Abmelden.
      return _ended();
    }
    final HuntRunStop stop = run.stops[widget.stopIndex];
    final String? puzzleId = stop.stop.puzzle.id;
    if (puzzleId != null) {
      final PuzzleSession session = ref.watch(
        puzzleSessionProvider((
          account: ref.watch(progressionAccountProvider),
          puzzleId: puzzleId,
        )),
      );
      final bool isLocked = session.isLockedAt(ref.read(puzzleClockProvider)());
      if (stop.status == HuntStopStatus.pending &&
          (session.isSolved || isLocked)) {
        // Nach dem Bild: ein Notifier darf nicht beim Bauen geändert werden.
        // Läuft das zweimal, zählt es einmal (`HuntRun._settle`).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _settle(run, session);
          }
        });
      }
    }
    return Scaffold(
      body: PuzzleView(
        factId: stop.stop.fact.id.value,
        puzzleId: puzzleId,
        number: widget.stopIndex + 1,
        stationNumber: widget.stopIndex + 1,
        onClose: widget.onClose,
        onSignIn: widget.onSignIn,
        onSkip: _askToSkip,
        coinsSince: run.startedAt,
        outcome: (BuildContext context, {required bool solved}) =>
            _outcome(run, stop, solved: solved),
      ),
    );
  }

  Widget _ended() {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                strings.text('hunt.result.title'),
                textAlign: TextAlign.center,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 22,
                  color: context.factColors.ink,
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: strings.text('common.close'),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _settle(HuntRun run, PuzzleSession session) {
    final HuntRunNotifier hunt = ref.read(huntRunProvider.notifier);
    // Vor der Jagd an der Akte gelöst: die Coins gab es dort schon.
    final bool belongsToHunt =
        session.resultAt != null && !session.resultAt!.isBefore(run.startedAt);
    reportDetached(
      session.isSolved
          ? hunt.solveStop(
              widget.stopIndex,
              coins: belongsToHunt ? session.result?.creditedCoins ?? 0 : 0,
            )
          : hunt.missStop(widget.stopIndex),
      origin: 'app.hunt_puzzle.settle',
    );
    // Richtig oder falsch, den Fakt gibt es an der Station dazu. Ist er gerade
    // nicht zu sammeln, steht dafür ein Knopf da.
    _collect();
  }

  FactTapDecision _decide(HuntRunStop stop) {
    final DevicePosition? fix = ref.read(userLocationProvider).fix;
    return decideFactTap(
      user: fix == null ? null : mapPositionOf(fix),
      accuracyInMeters: fix?.accuracyInMeters,
      speedInMetersPerSecond: fix?.speedInMetersPerSecond,
      fact: stop.stop.position,
    );
  }

  /// Sammelt den Fakt der Station über denselben Weg wie die Karte.
  void _collect() {
    final HuntRun? run = ref.read(huntRunProvider);
    if (run == null) {
      return;
    }
    final HuntRunStop stop = run.stops[widget.stopIndex];
    final FactId factId = stop.stop.fact.id;
    if (ref.read(collectedFactsProvider).contains(factId) ||
        !_decide(stop).collects) {
      return;
    }
    final HuntRunNotifier hunt = ref.read(huntRunProvider.notifier);
    bookFactCollect(
      ref,
      factId: factId.value,
      fix: ref.read(userLocationProvider).fix,
      messenger: ScaffoldMessenger.maybeOf(context),
      onConfirmed: (CollectOutcome outcome) => reportDetached(
        hunt.addFactCoins(factId.value, outcome.creditedCoins),
        origin: 'app.hunt_puzzle.fact_coins',
      ),
    );
  }

  Widget _outcome(HuntRun run, HuntRunStop stop, {required bool solved}) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.5,
      color: context.factColors.ink2,
    );
    final bool isCollected = ref.watch(
      collectedFactsProvider.select(
        (List<FactId> facts) => facts.contains(stop.stop.fact.id),
      ),
    );
    // Beobachtet, damit der Knopf aufgeht, sobald man nah genug ist.
    ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    final FactTapDecision decision = _decide(stop);
    final bool needsLocation =
        !decision.collects &&
        !decision.gpsTooInaccurate &&
        !decision.tooFast &&
        decision.distanceInMeters == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (isCollected)
          SymbolText(
            <String>[
              strings.text('puzzle.factCollected'),
              if (stop.coinsEarned > 0)
                strings.plural('hunt.station.total', stop.coinsEarned),
            ].join('\n'),
            symbol: TextSymbols.check,
            textAlign: TextAlign.center,
            style: body.copyWith(fontWeight: FontWeight.w700),
          )
        else ...<Widget>[
          if (needsLocation)
            SymbolText(
              strings.text('fact.gpsRequired'),
              symbol: AppSymbols.pin,
              textAlign: TextAlign.center,
              style: body,
            )
          else
            Text(
              strings.text(
                decision.collects
                    ? 'hunt.station.factHere'
                    : decision.gpsTooInaccurate
                    ? 'map.teaser.gpsTooInaccurate'
                    : decision.tooFast
                    ? 'map.tooFast'
                    : 'tour.hint.walkCloser',
              ),
              textAlign: TextAlign.center,
              style: body,
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: HuntPuzzlePage.collectKey,
            onPressed: decision.collects ? _collect : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(strings.text('tour.hint.collectCta')),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          key: HuntPuzzlePage.nextKey,
          label: strings.text(
            run.isFinished ? 'puzzle.seeResults' : 'puzzle.toNextStation',
          ),
          trailing: TextSymbols.arrow,
          onPressed: run.isFinished ? widget.onShowResult : widget.onClose,
        ),
        if (stop.opensStory(isCollected: isCollected)) ...<Widget>[
          const SizedBox(height: 12),
          OutlinedButton(
            key: HuntPuzzlePage.storyKey,
            onPressed: () => widget.onOpenStory(stop.stop.fact.id.value),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(
              strings.text('hunt.story.read'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _askToSkip() async {
    final AppStrings strings = ref.read(appStringsProvider);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        content: Text(strings.text('hunt.pill.skipConfirm')),
        actions: <Widget>[
          TextButton(
            onPressed: () => context.pop(false),
            child: Text(strings.text('common.cancel')),
          ),
          TextButton(
            key: HuntPuzzlePage.confirmSkipKey,
            onPressed: () => context.pop(true),
            child: Text(strings.text('hunt.pill.skipYes')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    reportDetached(
      ref.read(huntRunProvider.notifier).skipStop(widget.stopIndex),
      origin: 'app.hunt_puzzle.skip',
    );
    widget.onClose();
  }
}
