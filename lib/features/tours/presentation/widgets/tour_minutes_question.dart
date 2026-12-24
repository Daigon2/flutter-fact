/// „Wie viel Zeit hast du?“: eine große Zahl, der Regler und höchstens ein Satz.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/step_number.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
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
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    return StepNumber(
      sliderKey: sliderKey,
      value: minutes,
      unit: strings.text('walk.time.unit'),
      min: tourShortestMinutes,
      max: tourLongestMinutes,
      step: tourMinutesStep,
      aside: (stops ?? '', distance ?? ''),
      sentence: tourMinutesSentence(wish, plan, strings),
      isSettled: !wish.isDragging,
      onChanged: planning.setMinutes,
      onChangeEnd: planning.finishMinutes,
      spoken: (int value) {
        final String spoken = tourMinutes(value, strings);
        return value == minutes && stops != null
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
    );
  }
}
