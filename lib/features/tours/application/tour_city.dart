/// Die Stadt, für die jemand einen Rundgang plant, und was sie noch hergibt.
library;

import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_candidates.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool _isIn(City city, Fact fact) =>
    fact.city?.isIn(city.id, slug: city.slug) ?? false;

/// Die Stadt, in der jemand steht, sonst die der Karte.
///
/// Gibt die eigene Stadt keinen Rundgang mehr her, gilt die der Karte: Dorthin
/// führt „Woanders“.
final Provider<City?> tourCityProvider = Provider<City?>((ref) {
  final City? here = ref.watch(positionCityProvider);
  final City? onMap = ref.watch(currentCityProvider);
  if (here == null || onMap == null || here.id == onMap.id) {
    return here ?? onMap;
  }
  final bool isEnough =
      !ref.watch(allFactsProvider).hasValue ||
      ref
              .watch(tourCandidatesProvider)
              .where((Fact fact) => _isIn(here, fact))
              .take(tourMinStops)
              .length ==
          tourMinStops;
  return isEnough ? here : onMap;
});

/// Die freien Geschichten dieser Stadt, ohne Stadt keine.
final Provider<List<Fact>> tourCityStoriesProvider = Provider<List<Fact>>((
  ref,
) {
  final City? city = ref.watch(tourCityProvider);
  return <Fact>[
    if (city != null)
      for (final Fact fact in ref.watch(tourCandidatesProvider))
        if (_isIn(city, fact)) fact,
  ];
});

/// Der eigene Standort, wenn dort welche von [stories] liegen. Wer für eine
/// andere Stadt plant, will die sehen und nicht sein Sofa.
MapPosition? tourHomeAmong(List<Fact> stories, TourFix? fix) =>
    fix != null &&
        stories.any(
          (Fact story) =>
              fix.position.distanceInMetersTo(tourStopPosition(story)) <=
              tourTooFarMeters,
        )
    ? fix.position
    : null;

/// Die Themen, zu denen es hier noch freie Geschichten gibt.
final Provider<List<FactTopic>> tourTopicsProvider = Provider<List<FactTopic>>((
  ref,
) {
  final List<Fact> stories = ref.watch(tourCityStoriesProvider);
  return <FactTopic>[
    for (final FactTopic topic in FactTopic.values)
      if (stories.any((Fact fact) => tourTopicsMatch(fact, <FactTopic>{topic})))
        topic,
  ];
});

/// Ob in der Stadt ein Rundgang möglich ist.
enum TourCityStand {
  /// Die Geschichten laden noch.
  loading,

  /// Die Geschichten sind nicht zu laden.
  failed,

  /// Die Stadt hat zu wenige Geschichten, oder hier ist keine Stadt.
  noTours,

  /// Alle Geschichten der Stadt sind gesammelt.
  allKnown,

  /// Bis auf eine oder zwei sind alle gesammelt.
  almostAllKnown,

  /// Ja.
  ready,
}

/// Siehe [TourCityStand].
final Provider<TourCityStand> tourCityStandProvider = Provider<TourCityStand>((
  ref,
) {
  final AsyncValue<List<Fact>> facts = ref.watch(allFactsProvider);
  final List<Fact>? all = facts.value;
  if (all == null) {
    return facts.hasError && !facts.isLoading
        ? TourCityStand.failed
        : TourCityStand.loading;
  }
  final int free = ref.watch(tourCityStoriesProvider).length;
  if (free >= tourMinStops) {
    return TourCityStand.ready;
  }
  final City? city = ref.watch(tourCityProvider);
  final bool hadEnough =
      city != null &&
      tourCandidates(
            all,
            collected: const <FactId>{},
          ).where((Fact fact) => _isIn(city, fact)).take(tourMinStops).length ==
          tourMinStops;
  return !hadEnough
      ? TourCityStand.noTours
      : free == 0
      ? TourCityStand.allKnown
      : TourCityStand.almostAllKnown;
});
