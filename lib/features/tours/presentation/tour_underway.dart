/// Alles unten auf der Karte, solange ein Rundgang läuft (RG7): die Karte zum
/// nächsten Stopp, die Liste und das Ergebnis. Immer nur eines davon.
library;

import 'dart:async';

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_guide.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_stop_lines.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_result_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stop_line.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stops_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/walked_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die übrige Karte für den Rundgang tut. `lib/app/tours/` verbindet es.
class TourMapLink {
  /// Erzeugt die Verbindung.
  const TourMapLink({
    this.isCardOpen = false,
    this.wayTo,
    this.isHomeWayShown = false,
    this.wayLength,
    this.canCollect,
    this.onWay,
    this.onRead,
    this.onCollect,
    this.onHomeWay,
  });

  /// Ob gerade die Karte zu einem Ballon offen ist. Dann macht die des
  /// Rundgangs Platz.
  final bool isCardOpen;

  /// Zu welchem Fakt ein Weg gezeigt wird.
  final int? wayTo;

  /// Ob der Weg zurück zum Start gezeigt wird.
  final bool isHomeWayShown;

  /// Wie lang dieser Weg ist, etwa „310 m zu Fuß“.
  final String? wayLength;

  /// Ob sich der Fakt von hier aus einsammeln lässt.
  final bool Function(FactId id)? canCollect;

  /// Zeigt den Weg zum Fakt oder blendet ihn aus.
  final ValueChanged<FactId>? onWay;

  /// Öffnet die Geschichte eines geschlossenen Halts, ohne zu sammeln.
  final ValueChanged<FactId>? onRead;

  /// Sammelt den Fakt ein.
  final ValueChanged<FactId>? onCollect;

  /// Zeigt den Weg zurück zum Start oder blendet ihn aus.
  final ValueChanged<MapPosition>? onHomeWay;
}

/// Siehe Bibliothek.
class TourUnderway extends ConsumerStatefulWidget {
  /// Erzeugt die Ebene.
  const TourUnderway({
    required this.map,
    required this.onPlanAgain,
    required this.onAskLocation,
    this.cardAnchor,
    super.key,
  });

  /// Was die übrige Karte beiträgt.
  final TourMapLink map;

  /// Öffnet das Planungsblatt.
  final VoidCallback onPlanAgain;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// Unter welcher Kennung sich meldet, was unten steht.
  final AnchorId? cardAnchor;

  /// „Auslassen“.
  static const Key skipKey = Key('tour-skip');

  /// „Trotzdem lesen“.
  static const Key readKey = Key('tour-read');

  /// „Weg zeigen“ oder „Einsammeln“.
  static const Key wayKey = Key('tour-way');

  @override
  ConsumerState<TourUnderway> createState() => _TourUnderwayState();
}

class _TourUnderwayState extends ConsumerState<TourUnderway> {
  bool _isListOpen = false;
  bool _isEnding = false;

  @override
  void initState() {
    super.initState();
    ref
      ..listenManual<TourFix?>(tourFixProvider, (_, TourFix? fix) {
        // Nicht mitten im Neuberechnen der Provider: Der Stand hängt an
        // denselben, und Riverpod lehnt ein zweites Mal im selben Bild ab.
        scheduleMicrotask(() {
          if (mounted) {
            _locate(fix);
          }
        });
      })
      ..listenManual<ActiveTour?>(activeTourProvider, _announce)
      // P170: eine fertige Tour hat keine Übersicht, die den Weg erfragt.
      ..listenManual<TourPlan?>(tourCuratedPlanProvider, (_, TourPlan? plan) {
        if (plan != null) {
          scheduleMicrotask(() {
            if (mounted) {
              ref.read(tourWalksProvider.notifier).follow(plan);
            }
          });
        }
      }, fireImmediately: true);
    // Wer steht, bekommt vielleicht keine neue Ortung mehr.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _locate(ref.read(tourFixProvider));
      }
    });
  }

  @override
  void didUpdateWidget(TourUnderway oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Wer neben der Liste einen Ballon antippt, will dessen Karte sehen.
    if (widget.map.isCardOpen && !oldWidget.map.isCardOpen) {
      _isListOpen = false;
      _isEnding = false;
    }
  }

  ActiveTourNotifier get _tour => ref.read(activeTourProvider.notifier);

  void _locate(TourFix? fix) {
    if (fix != null && fix.isFreshAt(ref.read(tourClockProvider)())) {
      _tour.locate(
        fix.position,
        accuracyInMeters: fix.accuracyInMeters,
        isWalking: fix.isWalking,
      );
    }
  }

  /// Sagt an, was sonst nur auf der Karte zu sehen wäre (U11).
  void _announce(ActiveTour? before, ActiveTour? after) {
    if (before is! TourRunning || after is! TourRunning) {
      return;
    }
    final AppStrings strings = ref.read(appStringsProvider);
    final TourRun run = after.run;
    if (run.reachedCount > before.run.reachedCount) {
      final int index = run.stops.indexWhere(
        (TourRunStop stop) =>
            stop.state == TourStopState.reached &&
            !before.run.stops.contains(stop),
      );
      _say(
        strings.text(
          'walk.reachedAnnounce',
          params: <String, String>{
            'n': '${index + 1}',
            'total': '${run.stops.length}',
          },
        ),
      );
    }
    if (run.phase == TourPhase.arrived &&
        before.run.phase != TourPhase.arrived) {
      _say(
        strings.text(run.isCurated ? 'walk.goalAnnounce' : 'walk.homeAnnounce'),
      );
    }
  }

  void _say(String text) => unawaited(
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    ),
  );

  void _askToEnd() => setState(() {
    _isListOpen = false;
    _isEnding = true;
  });

  void _closeAll() => setState(() {
    _isListOpen = false;
    _isEnding = false;
  });

  void _planAgain() {
    _tour.finish();
    widget.onPlanAgain();
  }

  @override
  Widget build(BuildContext context) {
    final ActiveTour? tour = ref.watch(tourOnMapProvider);
    final TourRun? run = switch (tour) {
      TourRunning(:final TourRun run) => run,
      TourWaiting(saved: SavedTourRun(:final TourRun run)) => run,
      _ => null,
    };
    if (run == null) {
      return const SizedBox.shrink();
    }
    final Widget? bottom = _bottom(tour!, run);
    final TourWalk? walk = ref.watch(tourWalkOnMapProvider);
    return PopScope(
      canPop: !_isListOpen && !_isEnding,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          _closeAll();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (run.phase != TourPhase.ended)
            TourMapMarkers(
              points: tourRunPoints(run, ref.watch(tourRunFactsProvider)),
              hasFixedSize: false,
            ),
          // Zwei Wege auf einmal liest niemand.
          if (walk != null && widget.map.wayTo == null)
            TourWalkLine(walk: walk),
          if (bottom != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: switch (widget.cardAnchor) {
                null => bottom,
                final AnchorId id => AnchorTarget(anchorId: id, child: bottom),
              },
            ),
        ],
      ),
    );
  }

  Widget? _bottom(ActiveTour tour, TourRun run) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Das Ergebnis braucht keine Fakten und kommt auch ohne Netz wieder.
    if (run.phase == TourPhase.ended) {
      return TourResultSheet(run: run, onDone: _tour.finish);
    }
    if (_isListOpen && tour is TourRunning) {
      return TourStopsSheet(
        run: run,
        wayTo: (Fact stop) => _way(tourStopPosition(stop)),
        onClose: _closeAll,
        onEnd: _askToEnd,
      );
    }
    if (widget.map.isCardOpen) {
      return null;
    }
    if (_isEnding) {
      return TourWalkCard(
        title: tourEndQuestion(tour, strings),
        primary: (
          label: strings.text('walk.goOn'),
          onTap: _closeAll,
          key: null,
        ),
        secondary: (
          label: strings.text('walk.end'),
          onTap: () {
            _closeAll();
            _tour.end();
          },
          key: null,
        ),
      );
    }
    if (tour is! TourRunning) {
      return _waiting(strings);
    }
    if (tour.isAsking) {
      return TourWalkCard(
        title: strings.text('walk.stillGoing'),
        primary: (
          label: strings.text('walk.goOn'),
          onTap: _tour.continueWalking,
          key: null,
        ),
        secondary: (
          label: strings.text('walk.end'),
          onTap: _tour.end,
          key: null,
        ),
      );
    }
    if (run.hasOnlyLostStops) {
      return TourWalkCard(
        title: strings.text('walk.storiesGone'),
        // Eine fertige Tour plant niemand neu.
        primary: run.isCurated
            ? (label: strings.text('walk.endTour'), onTap: _tour.end, key: null)
            : (
                label: strings.text('walk.replan'),
                onTap: _planAgain,
                key: null,
              ),
        secondary: run.isCurated
            ? null
            : (label: strings.text('walk.end'), onTap: _tour.end, key: null),
      );
    }
    return switch (run.nextStopIndex) {
      final int index => _nextStop(tour, index, strings),
      null when run.phase == TourPhase.arrived => TourWalkCard(
        title: strings.text('walk.done'),
        corner: _corner(run, strings, canEnd: false),
        lines: <Widget>[
          Text(
            strings.text(run.isCurated ? 'walk.doneAtGoal' : 'walk.doneSub'),
            style: TourWalkCard.text,
          ),
          ..._stopLine(run),
        ],
        primary: (
          label: strings.text('walk.showResult'),
          onTap: _tour.end,
          key: null,
        ),
      ),
      null => _toStart(run, strings),
    };
  }

  Widget _waiting(AppStrings strings) {
    final bool hasFailed = ref.watch(
      allFactsProvider.select(
        (AsyncValue<List<Fact>> facts) => facts.hasError && !facts.isLoading,
      ),
    );
    return TourWalkCard(
      title: strings.text(hasFailed ? 'walk.waiting' : 'walk.loading'),
      primary: hasFailed
          ? (
              label: strings.text('creator.locationRetry'),
              onTap: () => ref
                  .read(loadRecoveryProvider)
                  .retryNow(also: allFactsProvider),
              key: null,
            )
          : null,
      secondary: hasFailed
          ? (label: strings.text('walk.end'), onTap: _askToEnd, key: null)
          : null,
    );
  }

  List<Widget> _corner(TourRun run, AppStrings strings, {bool canEnd = true}) =>
      <Widget>[
        if (canEnd)
          TourCornerButton(
            label: strings.text(run.isCurated ? 'walk.endTour' : 'walk.end'),
            onPressed: _askToEnd,
          ),
        TourCornerButton(
          label: strings.text('walk.allStops'),
          icon: Icons.format_list_numbered,
          onPressed: () => setState(() => _isListOpen = true),
        ),
      ];

  Widget _nextStop(TourRunning tour, int index, AppStrings strings) {
    final TourRun run = tour.run;
    final FactId id = FactId(run.stops[index].factId);
    final Fact? fact = ref.watch(tourRunFactsProvider)[id.value];
    final TourWay? way = fact == null ? null : _way(tourStopPosition(fact));
    final int leftOut = ref.watch(
      tourPlanningProvider.select((TourPlanning wish) => wish.leftOut),
    );
    final bool isUntouched = run.stops.every(
      (TourRunStop stop) => stop.state == TourStopState.open,
    );
    final bool isWayShown = widget.map.wayTo == id.value;
    final bool canCollect = widget.map.canCollect?.call(id) ?? false;
    final bool isSealed = ref
        .watch(tourSealedStopsProvider)
        .containsKey(id.value);
    return TourWalkCard(
      title: strings.text(
        tour.isResumed ? 'walk.resume' : 'walk.stop',
        params: <String, String>{
          'n': '${index + 1}',
          'total': '${run.stops.length}',
        },
      ),
      corner: _corner(run, strings),
      lines: <Widget>[
        if (!run.isCurated && leftOut > 0 && isUntouched)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              strings.plural('walk.collected', leftOut),
              style: TourWalkCard.text,
            ),
          ),
        if (fact != null)
          TourStopLine(
            mark: _mark(way),
            fact: fact,
            isSealed: isSealed,
            distance: way == null ? '' : tourWayText(way, strings),
            inks: (
              hook: Colors.white,
              distance: way?.isStale ?? false
                  ? TourWalkCard.staleText
                  : Colors.white,
            ),
          ),
        if (isSealed && fact != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(strings.text('walk.sealed'), style: TourWalkCard.text),
          Align(
            alignment: Alignment.centerLeft,
            child: TourCornerButton(
              key: TourUnderway.readKey,
              label: strings.text('walk.readAnyway'),
              onPressed: () => widget.map.onRead?.call(id),
            ),
          ),
        ],
        ..._stopLine(run),
        if (isWayShown) ..._wayLength(),
        ..._signal(strings, way),
      ],
      primary:
          _locationAction(strings) ??
          (canCollect
              ? (
                  label: strings.text('walk.collect'),
                  onTap: () => widget.map.onCollect?.call(id),
                  key: TourUnderway.wayKey,
                )
              : (
                  label: strings.text(
                    isWayShown ? 'map.cta.hideWay' : 'tour.cta.showWay',
                  ),
                  onTap: () => widget.map.onWay?.call(id),
                  key: TourUnderway.wayKey,
                )),
      secondary: (
        label: strings.text('walk.skip'),
        onTap: () => _tour.skip(id),
        key: TourUnderway.skipKey,
      ),
    );
  }

  /// Die eine Zeile zu dem Halt, an dem jemand gerade steht (P170): der zuletzt
  /// erreichte, sonst der, der dran ist.
  List<Widget> _stopLine(TourRun run) {
    final String? id = run.curatedId;
    final TourFix? fix = ref.watch(tourFreshFixProvider(tourSignalLostAfter));
    // Dieselbe brauchbare Ortung, mit der ein Halt aufgeht.
    if (id == null ||
        fix == null ||
        !isUsableForWalking(fix.accuracyInMeters)) {
      return const <Widget>[];
    }
    final Map<int, Fact> facts = ref.watch(tourRunFactsProvider);
    for (final int? index in <int?>[run.lastReachedIndex, run.nextStopIndex]) {
      final Fact? fact = index == null ? null : facts[run.stops[index].factId];
      if (fact != null &&
          ref.watch(tourIsAtStopProvider)(
            fix.position,
            fix.accuracyInMeters,
            tourStopPosition(fact),
          )) {
        final String? line = ref.watch(
          tourStopLineProvider((curatedId: id, factId: fact.id.value)),
        );
        return <Widget>[
          if (line != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(line, style: TourWalkCard.text),
            ),
        ];
      }
    }
    return const <Widget>[];
  }

  /// Wie lang der gezeigte Weg ist.
  List<Widget> _wayLength() => <Widget>[
    if (widget.map.wayLength case final String length)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(length, style: TourWalkCard.text),
      ),
  ];

  /// Der Rückweg, oder der Weg zum Ziel: Entfernung und Richtung, der Fußweg
  /// auf Wunsch.
  Widget _toStart(TourRun run, AppStrings strings) {
    final TourGoal? goal = run.goal;
    final MapPosition end = goal == null
        ? run.start.position
        : MapPosition(latitude: goal.latitude, longitude: goal.longitude);
    final TourWay? way = _way(end);
    return TourWalkCard(
      title: strings.text(goal == null ? 'walk.toStart' : 'walk.toGoal'),
      corner: _corner(run, strings, canEnd: false),
      lines: <Widget>[
        Row(
          children: <Widget>[
            _mark(way),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (way != null)
                    Text(
                      tourWayText(way, strings),
                      style: TourWalkCard.text.copyWith(
                        fontWeight: FontWeight.w800,
                        color: way.isStale ? TourWalkCard.staleText : null,
                      ),
                    ),
                  if (goal != null) Text(goal.name, style: TourWalkCard.text),
                  Text(
                    strings.text('walk.toStartSub'),
                    style: TourWalkCard.text,
                  ),
                ],
              ),
            ),
          ],
        ),
        ..._stopLine(run),
        if (widget.map.isHomeWayShown) ..._wayLength(),
        ..._signal(strings, way),
      ],
      primary:
          _locationAction(strings) ??
          (
            label: strings.text(
              widget.map.isHomeWayShown
                  ? 'map.cta.hideWay'
                  : 'tour.cta.showWay',
            ),
            onTap: () => widget.map.onHomeWay?.call(end),
            key: TourUnderway.wayKey,
          ),
      secondary: (
        label: strings.text('walk.endHere'),
        onTap: _tour.end,
        key: null,
      ),
    );
  }

  static Widget _mark(TourWay? way) => switch (way?.bearing) {
    final double bearing => TourArrow(bearing: bearing),
    null => const SizedBox.square(
      dimension: 40,
      child: InkSymbol(AppSymbols.pin, color: Colors.white, size: 28),
    ),
  };

  /// Der Satz, wenn die Ortung fehlt (U3).
  List<Widget> _signal(AppStrings strings, TourWay? way) {
    final bool isGranted =
        ref.watch(tourLocationAccessProvider) == TourLocationAccess.granted;
    return <Widget>[
      if (!isGranted || way == null || way.isStale)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Semantics(
            liveRegion: true,
            child: Text(
              isGranted
                  ? '${strings.text('walk.searching')} …'
                  : strings.text('walk.start.off'),
              style: TourWalkCard.text,
            ),
          ),
        ),
    ];
  }

  TourCardAction? _locationAction(AppStrings strings) =>
      switch (ref.watch(tourLocationAccessProvider)) {
        TourLocationAccess.granted => null,
        final TourLocationAccess access => (
          label: strings.text(
            access == TourLocationAccess.askable
                ? 'walk.start.share'
                : 'walk.start.settings',
          ),
          onTap: widget.onAskLocation,
          key: null,
        ),
      };

  TourWay? _way(MapPosition target) => tourWayTo(
    target,
    fresh: ref.watch(tourFreshFixProvider(tourSignalLostAfter)),
    last: ref.watch(tourFixProvider),
  );
}
