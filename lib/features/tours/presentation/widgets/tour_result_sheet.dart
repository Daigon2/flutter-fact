/// Das Ergebnis eines beendeten Rundgangs. Coins kommen darin nicht vor: Es
/// gibt keine für den Abschluss.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef _Figure = ({String value, String label});

/// Siehe Bibliothek.
class TourResultSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const TourResultSheet({required this.run, required this.onDone, super.key});

  /// Der beendete Rundgang.
  final TourRun run;

  /// „Fertig“.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final int detours = run.detours.length;
    final Duration? time = run.duration;
    final List<_Figure> figures = <_Figure>[
      (
        value: strings.text(
          'walk.result.ofTotal',
          params: <String, String>{
            'n': '${run.reachedCount}',
            'total': '${run.stops.length}',
          },
        ),
        label: strings.text('walk.result.stops'),
      ),
      (
        value: '$detours',
        label: strings.plural('walk.result.detours', detours),
      ),
      (
        value: strings.text(
          'walk.result.about',
          params: <String, String>{
            'distance': distanceText(run.walkedInMeters, strings.language),
          },
        ),
        label: strings.text('walk.result.walked'),
      ),
      if (time != null)
        (
          value: strings.text(
            'walk.result.minutes',
            params: <String, String>{'n': '${time.inMinutes}'},
          ),
          label: strings.text(
            'walk.result.time',
            params: <String, String>{'n': '${run.plannedMinutes}'},
          ),
        ),
    ];
    final bool isLarge = hasTourLargeText(context);
    return TourSheet(
      maxHeightShare: 0.6,
      header: Padding(
        padding: const EdgeInsets.only(top: 6, right: 10),
        child: Row(
          children: <Widget>[
            const TourFlag(size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: WholeWordText(
                  strings.text('walk.result.title'),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 19,
                    height: 1.2,
                    color: context.factColors.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: <Widget>[
        const SizedBox(height: 8),
        Semantics(
          label: <String>[
            for (final _Figure figure in figures)
              '${figure.value} ${figure.label}',
          ].join(', '),
          excludeSemantics: true,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final _Figure figure in figures)
                  SizedBox(
                    width: isLarge ? box.maxWidth : (box.maxWidth - 8) / 2,
                    child: _Tile(figure: figure),
                  ),
              ],
            ),
          ),
        ),
      ],
      footer: <Widget>[
        PrimaryButton(
          label: strings.text('tour.done.finish'),
          onPressed: onDone,
        ),
        const SizedBox(height: 5),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.figure});

  final _Figure figure;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            WholeWordText(
              figure.value,
              style: FactTypography.emphasis.copyWith(
                fontSize: 20,
                height: 1.2,
                color: colors.ink,
              ),
            ),
            WholeWordText(figure.label, style: tourText(colors, size: 13)),
          ],
        ),
      ),
    );
  }
}
