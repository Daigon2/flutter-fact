/// Welche Geschichten Highlights sind: Orte, die man in der Stadt gesehen haben
/// muss (`docs/rebuild/p133-einrichten.md`, Abschnitt 5).
///
/// Das Merkmal steht noch nicht an der Geschichte (D66). Bis dahin liefert die
/// App eine Liste bekannter Orte mit, und eine Geschichte gehört dazu, wenn sie
/// nah genug an einem davon liegt. Wie die Liste entsteht, steht in
/// `tool/generate_curated_data.dart` und `tool/highlights.js`.
library;

import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So nah liegt eine Geschichte an einem Highlight-Ort, die Grenze zählt mit.
const double tourHighlightReachInMeters = 60;

/// Mehr Breitengrade sind immer weiter weg als [tourHighlightReachInMeters].
/// Spart bei 5.000 Geschichten fast alle Entfernungen.
const double _reachInDegrees = 0.001;

/// Die Orte der Liste in allen Städten, auch die abgelehnten.
final Provider<List<TourHighlightRecord>> tourHighlightRecordsProvider =
    Provider<List<TourHighlightRecord>>(
      (ref) => <TourHighlightRecord>[
        for (final List<TourHighlightRecord> places
            in tourHighlightRecordsByCityName.values)
          ...places,
      ],
    );

/// Die Geschichten, die Highlights sind, gesammelte eingeschlossen.
final Provider<Set<FactId>> tourHighlightIdsProvider = Provider<Set<FactId>>(
  (ref) => tourHighlightsIn(
    ref.watch(allFactsProvider).value ?? const <Fact>[],
    ref.watch(tourHighlightRecordsProvider),
  ),
);

/// Welche von [facts] an einem der [records] liegen. Es zählen nur bestätigte
/// Orte.
Set<FactId> tourHighlightsIn(
  List<Fact> facts,
  List<TourHighlightRecord> records,
) {
  final List<MapPosition> places = <MapPosition>[
    for (final TourHighlightRecord place in records)
      if (place.isConfirmed)
        MapPosition(latitude: place.latitude, longitude: place.longitude),
  ];
  return places.isEmpty
      ? const <FactId>{}
      : <FactId>{
          for (final Fact fact in facts)
            if (fact.hasLocation && _isNear(tourStopPosition(fact), places))
              fact.id,
        };
}

bool _isNear(MapPosition at, List<MapPosition> places) => places.any(
  (MapPosition place) =>
      (place.latitude - at.latitude).abs() <= _reachInDegrees &&
      place.distanceInMetersTo(at) <= tourHighlightReachInMeters,
);

/// Ob es das Feld „Highlights“ gibt: Die Stadt hat noch mindestens eines.
///
/// Mehr braucht es nicht, auch nicht drei für einen Rundgang: Der Planer füllt
/// mit anderen Geschichten auf. Ein Dorf mit einem Highlight soll keine zwei
/// dazuerfinden müssen (E-833).
final Provider<bool> tourOffersHighlightsProvider = Provider<bool>((ref) {
  final Set<FactId> highlights = ref.watch(tourHighlightIdsProvider);
  return highlights.isNotEmpty &&
      ref
          .watch(tourCityStoriesProvider)
          .any((Fact fact) => highlights.contains(fact.id));
});
