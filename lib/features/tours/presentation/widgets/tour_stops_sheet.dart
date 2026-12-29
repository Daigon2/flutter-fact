/// Alle Stopps des laufenden Rundgangs. Wer die Karte nicht sieht, geht den
/// ganzen Rundgang von hier aus.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_guide.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stop_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class TourStopsSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const TourStopsSheet({
    required this.run,
    required this.wayTo,
    required this.onClose,
    required this.onEnd,
    super.key,
  });

  /// Der Rundgang.
  final TourRun run;

  /// Wie weit es zu einem Stopp ist.
  final TourWay? Function(Fact stop) wayTo;

  /// Zurück zur Karte unten.
  final VoidCallback onClose;

  /// „Beenden“.
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Map<int, Fact> facts = ref.watch(tourRunFactsProvider);
    final int? due = run.nextStopIndex;
    final Map<int, int> sealed = ref.watch(tourSealedStopsProvider);
    return TourSheet(
      maxHeightShare: 0.6,
      onDragDown: onClose,
      header: TourSheetTitle(
        title: strings.text('walk.allStops'),
        closeLabel: strings.text('walk.fewerStops'),
        onClose: onClose,
      ),
      body: <Widget>[
        for (final (int index, TourRunStop stop) in run.stops.indexed)
          _Row(
            number: index + 1,
            stop: stop,
            fact: facts[stop.factId],
            isDue: index == due,
            isSealed: sealed.containsKey(stop.factId),
            way: switch (facts[stop.factId]) {
              final Fact fact => wayTo(fact),
              null => null,
            },
          ),
      ],
      footer: <Widget>[
        TourQuietButton(
          label: strings.text(run.isCurated ? 'walk.endTour' : 'walk.end'),
          onPressed: onEnd,
        ),
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({
    required this.number,
    required this.stop,
    required this.fact,
    required this.isDue,
    required this.isSealed,
    required this.way,
  });

  final int number;
  final TourRunStop stop;
  final Fact? fact;
  final bool isDue;
  final bool isSealed;
  final TourWay? way;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Fact? fact = this.fact;
    final String detail = switch (stop.state) {
      TourStopState.reached => strings.text('walk.reached'),
      TourStopState.skipped => strings.text('walk.skipped'),
      TourStopState.open when fact == null => strings.text('walk.gone'),
      TourStopState.open => way == null ? '' : tourWayText(way!, strings),
    };
    final String category = fact == null ? '' : tourStopCategory(fact, strings);
    final String? hook = isSealed
        ? strings.text('walk.sealed')
        : fact == null
        ? null
        : tourStopHook(fact, strings.language);
    final Widget line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        container: true,
        excludeSemantics: true,
        selected: isDue,
        label: <String>[
          strings.text(
            'walk.row',
            params: <String, String>{
              'n': '$number',
              'category': category,
              'distance': detail,
            },
          ),
          ?hook,
        ].join('. '),
        child: TourStopLine(
          mark: TourNumber(
            number: number,
            color: switch (stop.state) {
              TourStopState.reached => tourDoneGreen,
              TourStopState.skipped => tourSkippedGray,
              TourStopState.open => null,
            },
            icon: stop.state == TourStopState.reached ? Icons.check : null,
          ),
          fact: fact,
          distance: detail,
          isSealed: isSealed,
        ),
      ),
    );
    final ActiveTourNotifier tour = ref.read(activeTourProvider.notifier);
    final FactId id = FactId(stop.factId);
    final Map<String, String> params = <String, String>{'n': '$number'};
    final Widget? button = switch (stop.state) {
      TourStopState.open when fact != null => _RowButton(
        label: strings.text('walk.skip'),
        spoken: strings.text('walk.skipAria', params: params),
        onTap: () => tour.skip(id),
      ),
      TourStopState.skipped => _RowButton(
        label: strings.text('walk.unskip'),
        spoken: strings.text('walk.unskipAria', params: params),
        onTap: () => tour.restore(id),
      ),
      _ => null,
    };
    final Widget row = hasTourLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[line, ?button],
          )
        : Row(
            children: <Widget>[
              Expanded(child: line),
              ?button,
            ],
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isDue ? context.factColors.surface2 : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: row,
      ),
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.label,
    required this.spoken,
    required this.onTap,
  });

  final String label;
  final String spoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: context.factColors.ink,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: TourQuietButton.style,
    ),
    child: Text(label, semanticsLabel: spoken),
  );
}
