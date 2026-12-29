/// Eine fertige Tour von der Tourseite aus gehen (P170): verbindet
/// `discover_home` mit `tours`, die sich nicht kennen.
library;

import 'dart:async';

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/tours/hunt_or_tour.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_stop_lines.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Knopf zur Tour, `null`, wenn ihr alles zum Gehen fehlt. Ohne [TourDetail.walk] wird
/// nichts gelesen.
Widget? curatedTourStartOf(TourDetail tour) =>
    tour.walk == null ? null : CuratedTourStart(tour: tour);

/// Die Zeile vor dem Halt, für `tourStopLineProvider`.
String? curatedStopLine(Ref ref, TourStopKey key) => ref
    .watch(
      discoverTourProvider((
        id: key.curatedId,
        languageCode: ref.watch(appLanguageProvider).code,
      )),
    )
    .value
    ?.walk
    ?.stops
    .where((DiscoverWalkStop stop) => stop.factId == key.factId)
    .firstOrNull
    ?.line;

/// „Tour starten“. Steht nur da, wenn die Tour gehbar ist: Schalter
/// `walking-tour` an und mindestens drei Halte, deren Geschichten es gibt.
class CuratedTourStart extends ConsumerWidget {
  /// Erzeugt den Knopf.
  const CuratedTourStart({required this.tour, super.key});

  /// Der Knopf selbst.
  static const Key buttonKey = Key('curated-tour-start');

  /// Die Tour.
  final TourDetail tour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DiscoverWalk? walk = tour.walk;
    // A1: Ohne Schalter fragt hier niemand nach Fakten oder einem Stand.
    // Eine Runde mit Freunden lässt sich von hier aus nicht beenden.
    if (walk == null ||
        !ref.watch(newFeaturesProvider).contains(NewFeature.walkingTour) ||
        ref.watch(groupRoundRunningProvider)) {
      return const SizedBox.shrink();
    }
    final Set<int> stories = <int>{
      for (final Fact fact in tourCandidates(
        ref.watch(allFactsProvider).value ?? const <Fact>[],
        collected: const <FactId>{},
      ))
        fact.id.value,
    };
    final List<int> factIds = <int>[
      for (final DiscoverWalkStop stop in walk.stops) stop.factId,
    ];
    if (factIds.where(stories.contains).length < tourMinStops ||
        !isTourStopList(factIds)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: PrimaryButton(
        key: buttonKey,
        label: ref.watch(appStringsProvider).text('walk.startTour'),
        onPressed: () => unawaited(_start(context, ref, walk, factIds)),
      ),
    );
  }

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    DiscoverWalk walk,
    List<int> factIds,
  ) async {
    if (!await mayStartTour(context, ref) || !context.mounted) {
      return;
    }
    final bool started = ref
        .read(activeTourProvider.notifier)
        .startCurated(
          curatedId: tour.id,
          start: TourStart(
            latitude: walk.start.latitude,
            longitude: walk.start.longitude,
            kind: TourStartKind.mapPoint,
          ),
          goal: TourGoal(
            latitude: walk.goal.latitude,
            longitude: walk.goal.longitude,
            name: walk.goal.name,
          ),
          factIds: factIds,
          minutes: tour.minutes,
          meters: tour.lengthMeters.toDouble(),
        );
    if (started) {
      ref.read(mapModeProvider.notifier).select(MapMode.factFinder);
      const MapRoute().go(context);
    }
  }
}
