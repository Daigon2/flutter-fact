/// Die Vorschau der Route (RG6): was drin ist, was sich ändern lässt, und
/// „Losgehen“. Kein Titel vor dem Sammeln.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stop_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab hier sagt das Blatt vor dem Losgehen, wie weit der Startpunkt weg ist.
const double tourAwayMeters = 800;

/// Weiter weg geht es nicht los.
const double tourTooFarMeters = 10000;

/// Siehe Bibliothek.
class TourRouteSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt für [proposal].
  const TourRouteSheet({
    required this.proposal,
    required this.isPeeking,
    required this.onPeek,
    required this.onClose,
    required this.onAskLocation,
    super.key,
  });

  /// Der Vorschlag.
  final TourProposed proposal;

  /// Ob nur die Kopfzeile zu sehen ist, damit die Karte Platz hat.
  final bool isPeeking;

  /// Das Blatt wurde auf- oder zugeschoben.
  final ValueChanged<bool> onPeek;

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// Der Anteil am Schirm, den das Blatt höchstens nimmt.
  static const double heightShare = 0.52;

  /// „Losgehen“.
  static const Key goKey = Key('tour-go');

  /// „+ 1 Stopp“.
  static const Key addKey = Key('tour-add-stop');

  /// So lange nach dem Erscheinen zählt kein Tipp auf „Losgehen“: Wer
  /// „Planen“ doppelt tippt, will nicht gleich loslaufen (B9).
  static const Duration settling = Duration(milliseconds: 500);

  @override
  ConsumerState<TourRouteSheet> createState() => _TourRouteSheetState();
}

class _TourRouteSheetState extends ConsumerState<TourRouteSheet> {
  late final Timer _settled;

  @override
  void initState() {
    super.initState();
    _settled = Timer(TourRouteSheet.settling, () {});
  }

  @override
  void dispose() {
    _settled.cancel();
    super.dispose();
  }

  TourPlanningNotifier get _planning => ref.read(tourPlanningProvider.notifier);

  TourPlan get _plan => widget.proposal.plan;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final TourPlanning wish = ref.watch(tourPlanningProvider);
    return TourSheet(
      maxHeightShare: TourRouteSheet.heightShare,
      onDragDown: () => widget.onPeek(true),
      onDragUp: () => widget.onPeek(false),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TourSheetTitle(
            back: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TourRoundButton(
                icon: Icons.tune,
                label: strings.text('tour.plan.adjust'),
                onPressed: _planning.back,
              ),
            ),
            title: strings.text('tour.plan.previewTitle'),
            closeLabel: strings.text('common.close'),
            onClose: widget.onClose,
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              tourSummary(_plan, strings),
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                height: 1.3,
                color: colors.redText,
              ),
            ),
          ),
        ],
      ),
      body: widget.isPeeking
          ? const <Widget>[]
          : <Widget>[
              ..._notices(strings, wish),
              _StartRow(
                name: tourStartName(_plan.start, wish.startName, strings),
              ),
              for (final (int index, Fact stop) in _plan.stops.indexed)
                _StopRow(
                  number: index + 1,
                  fact: stop,
                  distance: _plan.legsInMeters[index],
                  isChosen: wish.focus == stop.id,
                  canRemove: _plan.stops.length > tourMinStops,
                  onTap: () => _planning.focus(stop.id),
                  onRemove: () => _planning.remove(stop.id),
                ),
              const SizedBox(height: 8),
              TourQuietButton(
                key: TourRouteSheet.addKey,
                label: strings.text('walk.addStop'),
                onPressed: _planning.addStop,
              ),
              const SizedBox(height: 14),
              for (final String note in const <String>[
                'walk.note.proposal',
                'walk.note.meters',
                'walk.note.open',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    strings.text(note),
                    style: tourText(colors, size: 13),
                  ),
                ),
            ],
      footer: _footer(strings, colors),
    );
  }

  List<Widget> _notices(AppStrings strings, TourPlanning wish) {
    final int? matching = _plan.matchingStops;
    final List<String> texts = <String>[
      if (widget.proposal.hasLostStops) strings.text('walk.stopsGone'),
      if (wish.notice case final TourPlanningNotice notice)
        strings.text(switch (notice) {
          TourPlanningNotice.nothingFits => 'walk.nothingFits',
          TourPlanningNotice.allCollected => 'walk.allCollected',
        }),
      // Wer selbst Stopps herausgenommen hat, weiß, warum es kürzer ist.
      if (_plan.fallsShort && !wish.hasEdits)
        strings.text(
          'walk.short',
          params: <String, String>{'n': '${_plan.totalMinutes.round()}'},
        ),
      // Der Satz nennt Themen. Den für Highlights bringt das neue Einrichten.
      if (matching != null &&
          _plan.highlights.isEmpty &&
          matching < _plan.stops.length)
        strings.text(
          'walk.matches',
          params: <String, String>{
            'n': '$matching',
            'total': '${_plan.stops.length}',
            'topics': tourTopicNames(_plan.topics, strings),
          },
        ),
    ];
    return <Widget>[
      for (final String text in texts)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TourNotice(text: text),
        ),
    ];
  }

  List<Widget> _footer(AppStrings strings, FactColors colors) {
    final TourFix? fix = ref.watch(tourFreshFixProvider(TourFix.freshFor));
    Widget reason(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(text, textAlign: TextAlign.center, style: tourText(colors)),
      ),
    );
    if (fix == null) {
      final TourLocationAccess access = ref.watch(tourLocationAccessProvider);
      return <Widget>[
        reason(strings.text('walk.needsLocation')),
        if (access == TourLocationAccess.granted)
          reason('${strings.text('walk.searching')} …')
        else
          TourQuietButton(
            label: strings.text(
              access == TourLocationAccess.askable
                  ? 'walk.start.share'
                  : 'walk.start.settings',
            ),
            onPressed: widget.onAskLocation,
          ),
      ];
    }
    final double away = fix.position.distanceInMetersTo(_plan.start.position);
    final Map<String, String> distance = <String, String>{
      'distance': distanceText(away, strings.language),
    };
    if (away > tourTooFarMeters) {
      return <Widget>[
        reason(strings.text('walk.tooFar', params: distance)),
        TourQuietButton(
          label: strings.text('walk.replanHere'),
          onPressed: _planning.replanHere,
        ),
      ];
    }
    return <Widget>[
      if (away > tourAwayMeters)
        reason(strings.text('walk.away', params: distance)),
      PrimaryButton(
        key: TourRouteSheet.goKey,
        label: strings.text('walk.go'),
        onPressed: () {
          if (!_settled.isActive) {
            _planning.setOff();
          }
        },
      ),
      const SizedBox(height: 5),
    ];
  }
}

class _StartRow extends ConsumerWidget {
  const _StartRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          const TourFlag(size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: tourHeading(colors, size: 14)),
                Text(
                  ref.watch(appStringsProvider).text('tour.plan.startFinish'),
                  style: tourText(colors, size: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StopRow extends ConsumerStatefulWidget {
  const _StopRow({
    required this.number,
    required this.fact,
    required this.distance,
    required this.isChosen,
    required this.canRemove,
    required this.onTap,
    required this.onRemove,
  });

  final int number;
  final Fact fact;
  final double distance;
  final bool isChosen;
  final bool canRemove;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  ConsumerState<_StopRow> createState() => _StopRowState();
}

class _StopRowState extends ConsumerState<_StopRow> {
  @override
  void didUpdateWidget(_StopRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isChosen && !oldWidget.isChosen) {
      // Wer die Nummer auf der Karte antippt, soll die Zeile sehen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          reportDetached(
            Scrollable.ensureVisible(
              context,
              alignment: 0.3,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
            ),
            origin: 'tours.show_row',
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final _StopRow(
      :int number,
      :Fact fact,
      :double distance,
      :bool isChosen,
      :bool canRemove,
      :VoidCallback onTap,
      :VoidCallback onRemove,
    ) = widget;
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String category = tourStopCategory(fact, strings);
    final String meters = distanceText(distance, strings.language);
    final String? hook = tourStopHook(fact, strings.language);
    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            selected: isChosen,
            excludeSemantics: true,
            onTap: onTap,
            label: <String>[
              strings.text(
                'walk.row',
                params: <String, String>{
                  'n': '$number',
                  'category': category,
                  'distance': meters,
                },
              ),
              ?hook,
            ].join('. '),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    width: 1.5,
                    color: isChosen ? colors.redText : Colors.transparent,
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 34),
                  child: TourStopLine(
                    mark: TourNumber(number: number),
                    fact: fact,
                    distance: meters,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (canRemove)
          IconButton(
            onPressed: onRemove,
            tooltip: strings.text(
              'tour.plan.removeAria',
              params: <String, String>{'n': '$number'},
            ),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.close, size: 18, color: colors.ink2),
          ),
      ],
    );
  }
}
