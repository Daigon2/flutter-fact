/// Welche Startpunkte die Frage „Wo geht’s los?“ vorschlägt
/// (`docs/rebuild/p133-einrichten.md`, Abschnitt 4).
library;

import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_first_choice.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So nah am Startpunkt zählt eine Geschichte.
const double _storiesReachInMeters = 500;

/// So nah am Startpunkt zählt ein Highlight.
const double _highlightsReachInMeters = 600;

/// So nah an der Nadel zählt eine Geschichte.
const double _pinReachInMeters = 800;

/// Ein bekannter Startpunkt und wie weit er entfernt ist. Ohne Standort in
/// dieser Stadt fehlt die Entfernung.
typedef TourSpotChoice = ({TourStartSpot spot, double? meters});

/// Was die Startfrage vorschlägt.
typedef TourStartChoices = ({
  /// Mitten in den Highlights, wenn beim eigenen Standort keine sind.
  TourSpotChoice? highlights,

  /// Die nächsten Orte mit genug Geschichten.
  List<TourSpotChoice> near,
});

/// Die bekannten Startpunkte der Stadt, nach der Reihenfolge der Liste.
final Provider<List<TourStartSpot>> tourSpotsProvider =
    Provider<List<TourStartSpot>>((ref) {
      final City? city = ref.watch(tourCityProvider);
      return city == null
          ? const <TourStartSpot>[]
          : ref.watch(tourStartSpotsProvider(city.slug));
    });

/// Der bekannte Startpunkt mit dieser Kennung. Ein Vorschlag merkt sich nur
/// sie, und er kann in einer anderen Stadt beginnen.
final tourSpotProvider = Provider.autoDispose.family<TourStartSpot?, String>(
  (ref, String id) =>
      ref
          .watch(tourSpotsProvider)
          .where((TourStartSpot spot) => spot.id == id)
          .firstOrNull ??
      tourStartSpotOf(id),
);

/// Die Vorschläge, je nachdem ob Highlights gewünscht sind.
///
/// Der Standort und die Startpunkte zählen so, wie sie beim Öffnen waren. Sonst
/// tauschten Zeilen unter dem Finger die Plätze, sobald eine Ortung oder der
/// Server antwortet (E-525).
final tourStartChoicesProvider = Provider.autoDispose
    .family<TourStartChoices, bool>((ref, bool wantsHighlights) {
      final List<Fact> stories = ref.watch(tourCityStoriesProvider);
      final TourFix? fix = ref.read(tourFixProvider);
      final MapPosition? here =
          ref.read(positionCityProvider)?.id == ref.watch(tourCityProvider)?.id
          ? fix?.position
          : null;
      TourSpotChoice choice(TourStartSpot spot) =>
          (spot: spot, meters: here?.distanceInMetersTo(spot.start.position));

      final List<TourStartSpot> spots = ref.read(tourSpotsProvider);
      final Set<FactId> ids = ref.watch(tourHighlightIdsProvider);
      final List<Fact> highlights = <Fact>[
        if (wantsHighlights)
          for (final Fact fact in stories)
            if (ids.contains(fact.id)) fact,
      ];
      final bool hasHighlightsHere =
          here != null &&
          fix!.canStartAt(ref.read(tourClockProvider)()) &&
          _countAround(here, highlights, tourHighlightsAroundInMeters) > 0;
      final TourStartSpot? center = hasHighlightsHere
          ? null
          : _ranked(
              spots,
              highlights,
              _highlightsReachInMeters,
              atLeast: 1,
            ).firstOrNull;

      final List<TourSpotChoice> near = <TourSpotChoice>[
        for (final TourStartSpot spot in _ranked(
          spots,
          stories,
          _storiesReachInMeters,
          atLeast: tourMinStops,
        ))
          if (spot.id != center?.id) choice(spot),
      ];
      if (here != null) {
        near.sort(
          (TourSpotChoice a, TourSpotChoice b) =>
              a.meters!.compareTo(b.meters!),
        );
      }
      return (
        highlights: center == null ? null : choice(center),
        near: near.take(center == null ? 2 : 1).toList(),
      );
    });

/// Die [spots] mit [atLeast] von [stories] ringsum, die meisten zuerst, dann
/// nach Kennung.
List<TourStartSpot> _ranked(
  List<TourStartSpot> spots,
  List<Fact> stories,
  double reachInMeters, {
  required int atLeast,
}) {
  final List<(TourStartSpot, int)> counted =
      <(TourStartSpot, int)>[
        for (final TourStartSpot spot in spots)
          if (_countAround(spot.start.position, stories, reachInMeters)
              case final int count when count >= atLeast)
            (spot, count),
      ]..sort(((TourStartSpot, int) a, (TourStartSpot, int) b) {
        final int byCount = b.$2.compareTo(a.$2);
        return byCount != 0 ? byCount : a.$1.id.compareTo(b.$1.id);
      });
  return <TourStartSpot>[for (final (TourStartSpot spot, _) in counted) spot];
}

int _countAround(MapPosition at, List<Fact> stories, double reachInMeters) =>
    stories
        .where(
          (Fact fact) =>
              at.distanceInMetersTo(tourStopPosition(fact)) <= reachInMeters,
        )
        .length;

/// Wie viel rund um die Nadel zu erzählen ist. Eine Zahl nennt die App nicht.
enum TourStoriesAround {
  /// Ab sechs.
  many,

  /// Ab drei, genug für einen Rundgang.
  some,

  /// Eine oder zwei.
  few,

  /// Nichts.
  none,
}

/// Siehe [TourStoriesAround].
TourStoriesAround tourStoriesAround(MapPosition at, List<Fact> stories) =>
    switch (_countAround(at, stories, _pinReachInMeters)) {
      >= 6 => TourStoriesAround.many,
      >= tourMinStops => TourStoriesAround.some,
      > 0 => TourStoriesAround.few,
      _ => TourStoriesAround.none,
    };
