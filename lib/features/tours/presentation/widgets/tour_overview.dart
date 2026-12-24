/// „Dein Rundgang“: die Antworten zum Ändern, „Losgehen“ und die Stopps. Kein
/// Titel vor dem Sammeln.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_choices.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stop_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab hier sagt das Blatt vor dem Losgehen, wie weit der Startpunkt weg ist.
const double tourAwayMeters = 800;

/// Vier Zeilen, jede führt zu ihrer Frage, darunter die drei Hinweise.
class TourOverview extends ConsumerWidget {
  /// Erzeugt sie.
  const TourOverview({
    required this.wish,
    required this.proposal,
    required this.walk,
    super.key,
  });

  /// Die Antworten.
  final TourPlanning wish;

  /// Der Vorschlag.
  final TourProposed proposal;

  /// Der echte Weg dazu. Ohne ihn stehen die geschätzten Zahlen da.
  final TourWalk? walk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourPlan plan = proposal.plan;
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final TourStartSpot? spot = switch (plan.start.spotId) {
      null => null,
      final String id => ref.watch(tourSpotProvider(id)),
    };
    final TourWalk? walk = this.walk;
    final double minutes = walk?.minutes ?? plan.totalMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final String notice in <String>[
          if (proposal.hasLostStops) 'walk.stopsGone',
          if (wish.allWasCollected) 'walk.allCollected',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TourNotice(text: strings.text(notice)),
          ),
        for (final (String label, String value, TourStep step)
            in <(String, String, TourStep)>[
              ('topics', _topics(plan, strings), TourStep.wish),
              (
                'start',
                tourStartName(
                  plan.start,
                  spot?.nameIn(strings.language.code) ?? wish.startName,
                  strings,
                ),
                TourStep.start,
              ),
              (
                'time',
                // Wird es kürzer als gewünscht, steht beides da.
                minutes < plan.minutes * tourShortfallShare
                    ? strings.text(
                        'walk.minutes',
                        params: <String, String>{
                          'n': strings.text(
                            'walk.result.ofTotal',
                            params: <String, String>{
                              'n': '${minutes.round()}',
                              'total': '${plan.minutes}',
                            },
                          ),
                        },
                      )
                    : tourMinutes(
                        walk == null ? plan.minutes : minutes.round(),
                        strings,
                      ),
                TourStep.minutes,
              ),
              (
                'stops',
                '${plan.stops.length} · '
                    '${distanceText(walk?.meters ?? plan.walkInMeters, strings.language)}',
                TourStep.stops,
              ),
            ])
          _AnswerRow(
            label: strings.text('walk.overview.$label'),
            value: value,
            onTap: () => planning.edit(step),
          ),
        const SizedBox(height: 8),
        for (final (String note, bool isNews) in <(String, bool)>[
          (strings.text('walk.note.proposal'), false),
          // Der echte Weg kommt nach. Der Satz sagt es auch dem, der die
          // neuen Zahlen oben nicht sieht.
          (_basis(plan, walk, strings), walk != null),
          (strings.text('walk.note.open'), false),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Semantics(
              container: isNews,
              liveRegion: isNews,
              child: WholeWordText(
                note,
                style: tourText(context.factColors, size: 13),
              ),
            ),
          ),
      ],
    );
  }

  /// Woher Meter und Minuten kommen, oder dass es deutlich länger dauert.
  static String _basis(TourPlan plan, TourWalk? walk, AppStrings strings) =>
      walk == null
      ? strings.text('walk.note.meters')
      : walk.isMuchLongerThan(plan.minutes)
      ? strings.text(
          'walk.note.longer',
          params: <String, String>{
            'n': '${walk.minutes.round() - plan.minutes}',
          },
        )
      : strings.text('walk.note.onFoot');

  static String _topics(TourPlan plan, AppStrings strings) {
    final List<String> chosen = <String>[
      if (plan.highlights.isNotEmpty) strings.text('walk.wish.highlights'),
      if (plan.topics.isNotEmpty) tourTopicNames(plan.topics, strings),
    ];
    return chosen.isEmpty ? strings.text('walk.wish.all') : chosen.join(', ');
  }
}

/// Links die Frage, rechts die Antwort.
class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    final Widget question = WholeWordText(label, style: tourText(colors));
    final Widget answer = WholeWordText(
      value,
      style: tourHeading(colors),
      textAlign: isLarge ? TextAlign.start : TextAlign.end,
    );
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                spacing: 8,
                children: <Widget>[
                  if (isLarge)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[question, answer],
                      ),
                    )
                  else ...<Widget>[
                    question,
                    const SizedBox(width: 8),
                    Expanded(child: answer),
                  ],
                  Icon(Icons.chevron_right, size: 20, color: colors.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// „Losgehen“, oder warum es gerade nicht geht.
class TourGoAction extends ConsumerWidget {
  /// Erzeugt ihn.
  const TourGoAction({
    required this.plan,
    required this.onAskLocation,
    super.key,
  });

  /// Die Route.
  final TourPlan plan;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// „Losgehen“.
  static const Key goKey = Key('tour-go');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final TourFix? fix = ref.watch(tourFreshFixProvider(TourFix.freshFor));
    Widget reason(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: WholeWordText(
          text,
          textAlign: TextAlign.center,
          style: tourText(context.factColors),
        ),
      ),
    );
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    if (fix == null) {
      final TourLocationAccess access = ref.watch(tourLocationAccessProvider);
      return column(<Widget>[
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
            onPressed: onAskLocation,
          ),
      ]);
    }
    final double away = fix.position.distanceInMetersTo(plan.start.position);
    final Map<String, String> distance = <String, String>{
      'distance': distanceText(away, strings.language),
    };
    if (away > tourTooFarMeters) {
      return column(<Widget>[
        reason(strings.text('walk.tooFar', params: distance)),
        TourQuietButton(
          label: strings.text('walk.replanHere'),
          onPressed: planning.replanHere,
        ),
      ]);
    }
    return column(<Widget>[
      if (away > tourAwayMeters)
        reason(strings.text('walk.away', params: distance)),
      PrimaryButton(
        key: goKey,
        label: strings.text('walk.go'),
        onPressed: planning.setOff,
      ),
    ]);
  }
}

/// Die Stopps in ihrer Reihenfolge. Herausnehmen geht, bis drei übrig sind.
class TourStopsQuestion extends ConsumerWidget {
  /// Erzeugt sie.
  const TourStopsQuestion({required this.wish, required this.plan, super.key});

  /// Die Antworten.
  final TourPlanning wish;

  /// Die Route.
  final TourPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final Set<FactId> highlights = ref.watch(tourHighlightIdsProvider);
    final bool canRemove = plan.stops.length > tourMinStops;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Oben: Der Grund, warum die Kreuze grau sind, darf nicht erst nach
        // dem Rollen kommen.
        if (!canRemove)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: WholeWordText(
                strings.text('walk.stops.least'),
                style: tourText(context.factColors),
              ),
            ),
          ),
        for (final (int index, Fact stop) in plan.stops.indexed)
          _StopRow(
            key: ValueKey<int>(stop.id.value),
            number: index + 1,
            fact: stop,
            distance: plan.legsInMeters[index],
            isHighlight: highlights.contains(stop.id),
            isChosen: wish.focus == stop.id,
            onTap: () => planning.focus(stop.id),
            onRemove: canRemove ? () => planning.remove(stop.id) : null,
          ),
      ],
    );
  }
}

class _StopRow extends ConsumerStatefulWidget {
  const _StopRow({
    required this.number,
    required this.fact,
    required this.distance,
    required this.isHighlight,
    required this.isChosen,
    required this.onTap,
    required this.onRemove,
    super.key,
  });

  final int number;
  final Fact fact;
  final double distance;
  final bool isHighlight;
  final bool isChosen;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  ConsumerState<_StopRow> createState() => _StopRowState();
}

class _StopRowState extends ConsumerState<_StopRow> {
  @override
  void didUpdateWidget(_StopRow old) {
    super.didUpdateWidget(old);
    if (widget.isChosen && !old.isChosen) {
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
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Fact fact = widget.fact;
    final String category = tourStopCategory(fact, strings);
    final String meters = distanceText(widget.distance, strings.language);
    final String? hook = tourStopHook(fact, strings.language);
    final String highlight = strings.text('walk.stops.highlight');
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    final Widget number = TourNumber(number: widget.number);
    final Widget texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: <Widget>[
        Row(
          spacing: 6,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tourCategoryColor(FactCategory.ofId(fact.categoryId)),
              ),
              child: const SizedBox.square(dimension: 9),
            ),
            Expanded(
              child: WholeWordText(
                '$category · $meters',
                style: hook == null
                    ? tourHeading(colors)
                    : tourText(colors, size: 13),
              ),
            ),
          ],
        ),
        if (hook != null)
          Text(
            hook,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tourHeading(colors),
          ),
        if (widget.isHighlight)
          Row(
            spacing: 4,
            children: <Widget>[
              InkSymbol(BookSymbols.star, size: 18, color: colors.ink2),
              Expanded(
                child: WholeWordText(
                  highlight,
                  style: tourText(colors, size: 13),
                ),
              ),
            ],
          ),
      ],
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            selected: widget.isChosen,
            excludeSemantics: true,
            onTap: widget.onTap,
            label: <String>[
              strings.text(
                'walk.row',
                params: <String, String>{
                  'n': '${widget.number}',
                  'category': category,
                  'distance': meters,
                },
              ),
              if (widget.isHighlight) highlight,
              ?hook,
            ].join('. '),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(14),
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    width: 1.5,
                    color: widget.isChosen
                        ? colors.redText
                        : Colors.transparent,
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 34),
                  child: isLarge
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: <Widget>[number, texts],
                        )
                      : Row(
                          spacing: 10,
                          children: <Widget>[
                            number,
                            Expanded(child: texts),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: widget.onRemove,
          tooltip: strings.text(
            'tour.plan.removeAria',
            params: <String, String>{'n': '${widget.number}'},
          ),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.close, size: 18),
          color: colors.ink2,
          disabledColor: colors.surfaceEdge,
        ),
      ],
    );
  }
}
