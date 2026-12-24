/// „Wie viel Zeit hast du?“: eine große Zahl, der Regler und höchstens ein Satz.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der eine Satz unter dem Regler, `null`, wenn es nichts zu sagen gibt. Der
/// erste, der zutrifft (`docs/rebuild/p133-einrichten.md`, Abschnitt 4).
String? tourMinutesSentence(
  TourPlanning wish,
  TourPlan? plan,
  AppStrings strings,
) {
  if (wish.draft case TooFewStories(:final int? enoughFromMinutes)) {
    final Map<String, String> params = <String, String>{
      'n': '${wish.minutes}',
      'from': '$enoughFromMinutes',
    };
    return enoughFromMinutes != null
        ? strings.text('walk.tooShort', params: params)
        : wish.isDragging
        // Ob mehr Zeit hülfe, steht erst nach dem Loslassen fest.
        ? strings.text('walk.tooShort.now', params: params)
        : strings.text('walk.tooFew');
  }
  if (plan == null) {
    return null;
  }
  final int total = plan.stops.length;
  if (plan.matchingStops case final int matching when matching < total) {
    final String others = strings.plural(
      'walk.filled.others',
      total - matching,
    );
    return matching == 0
        ? strings.text(
            'walk.filled.none',
            params: <String, String>{'n': '$total'},
          )
        : plan.highlights.isEmpty
        ? strings.text(
            'walk.matches',
            params: <String, String>{
              'n': '$matching',
              'total': '$total',
              'topics': tourTopicNames(plan.topics, strings),
            },
          )
        : strings.text(
            'walk.filled',
            params: <String, String>{
              'matching': strings.plural(
                plan.topics.isEmpty
                    ? 'walk.filled.highlights'
                    : 'walk.filled.matching',
                matching,
              ),
              'others': others,
            },
          );
  }
  // Wer selbst Stopps herausgenommen hat, weiß, warum es kürzer ist.
  return plan.fallsShort && !(wish.hasEdits && wish.draft == null)
      ? strings.text(
          'walk.short',
          params: <String, String>{'n': '${plan.totalMinutes.round()}'},
        )
      : null;
}

/// Siehe Bibliothek.
class TourMinutesQuestion extends ConsumerWidget {
  /// Erzeugt sie.
  const TourMinutesQuestion({
    required this.wish,
    required this.plan,
    super.key,
  });

  /// Die Antworten.
  final TourPlanning wish;

  /// Die Route, die zu sehen ist.
  final TourPlan? plan;

  /// Der Regler.
  static const Key sliderKey = Key('tour-minutes');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    final bool isDense = StepSheet.roomOf(context).isDense;
    final TourPlan? plan = this.plan;
    // Ein alter Vorschlag darf 30 Minuten haben, der Regler beginnt bei 40.
    final int minutes = wish.minutes.clamp(
      tourShortestMinutes,
      tourLongestMinutes,
    );
    final String? stops = plan == null
        ? null
        : strings.plural('tour.plan.stopsN', plan.stops.length);
    final String? distance = plan == null
        ? null
        : distanceText(plan.walkInMeters, strings.language);
    // Der Regler sagt beides, sonst läse eine Vorlesehilfe alles doppelt (F4).
    final Widget number = ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 7,
        children: <Widget>[
          Text(
            '$minutes',
            style: FactTypography.emphasis.copyWith(
              fontSize: isLarge
                  ? 34
                  : isDense
                  ? 46
                  : 54,
              height: 1,
              color: colors.ink,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          Text(
            strings.text('walk.time.unit'),
            style: tourHeading(colors, size: 16),
          ),
        ],
      ),
    );
    final Widget route = ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: isLarge
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: <Widget>[
          // Leer bleibt der Platz stehen, sonst hüpfte der Regler.
          Text(stops ?? '', style: tourHeading(colors, size: 16)),
          Text(distance ?? '', style: tourText(colors)),
        ],
      ),
    );
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final String? sentence = tourMinutesSentence(wish, plan, strings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (isLarge)
          KeepWordsWhole(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[number, route],
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(child: FittedBox(child: number)),
              route,
            ],
          ),
        SizedBox(height: isDense ? 6 : 12),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 8,
            activeTrackColor: colors.redFill,
            inactiveTrackColor: colors.surfaceEdge,
            thumbColor: colors.redFill,
            overlayColor: colors.redSoft,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
            // Zwanzig Striche auf der Schiene helfen niemandem.
            tickMarkShape: SliderTickMarkShape.noTickMark,
            showValueIndicator: ShowValueIndicator.never,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          ),
          child: Slider(
            key: sliderKey,
            value: minutes.toDouble(),
            min: tourShortestMinutes.toDouble(),
            max: tourLongestMinutes.toDouble(),
            divisions:
                (tourLongestMinutes - tourShortestMinutes) ~/ tourMinutesStep,
            onChanged: (double value) => planning.setMinutes(value.round()),
            onChangeEnd: (_) => planning.finishMinutes(),
            semanticFormatterCallback: (double value) {
              final String spoken = tourMinutes(value.round(), strings);
              return value.round() == minutes && stops != null
                  ? strings.text(
                      'walk.time.spoken',
                      params: <String, String>{
                        'minutes': spoken,
                        'stops': stops,
                        'distance': distance!,
                      },
                    )
                  : spoken;
            },
          ),
        ),
        const SizedBox(height: 8),
        // Platz für zwei Zeilen, damit das Blatt beim Ziehen nicht atmet.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(14) * 1.4 * 2,
          ),
          child: Semantics(
            container: true,
            liveRegion: !wish.isDragging,
            child: WholeWordText(
              sentence ?? '',
              style: tourText(colors).copyWith(color: colors.ink),
            ),
          ),
        ),
      ],
    );
  }
}
