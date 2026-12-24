/// Was beim Öffnen schon gewählt ist (`docs/rebuild/p133-einrichten.md`,
/// Abschnitt 5).
library;

import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So weit weg dürfen Highlights sein, um beim ersten Mal vorgewählt zu sein,
/// die Grenze zählt mit.
const double tourHighlightsAroundInMeters = 1500;

/// Der Speicher der letzten Wahl je Konto. `bootstrap()` setzt den
/// Gerätespeicher ein.
final tourChoiceStoreForAccountProvider =
    Provider.family<TourChoiceStore, String?>(
      (Ref ref, String? account) => InMemoryTourChoiceStore(),
    );

/// Highlights und Themen, wie sie das Blatt zeigt.
typedef TourFirstChoice = ({bool wantsHighlights, Set<FactTopic> topics});

/// Womit das Blatt aufgeht: mit der letzten Wahl, soweit die Stadt sie hergibt.
/// Beim ersten Rundgang mit Highlights, wenn sie allein für einen reichen.
/// Sind es weniger, lassen sie sich trotzdem wählen.
///
/// Nur aufrufen, wenn die Fakten da sind.
TourFirstChoice tourFirstChoice(Ref ref) {
  final bool offersHighlights = ref.read(tourOffersHighlightsProvider);
  final TourChoice? last = ref
      .read(tourChoiceStoreForAccountProvider(ref.read(tourAccountProvider)))
      .read();
  if (last == null) {
    return (
      wantsHighlights: offersHighlights && _hasHighlightsAround(ref),
      topics: const <FactTopic>{},
    );
  }
  return (
    wantsHighlights: last.hasHighlights && offersHighlights,
    topics: <FactTopic>{
      for (final FactTopic topic in ref.read(tourTopicsProvider))
        if (last.topics.contains(topic.name)) topic,
    },
  );
}

/// Ob in der Nähe [tourMinStops] Highlights liegen. Ohne brauchbare Ortung
/// zählt die ganze Stadt.
bool _hasHighlightsAround(Ref ref) {
  final TourFix? fix = ref.read(tourFixProvider);
  final MapPosition? here =
      fix != null && fix.canStartAt(ref.read(tourClockProvider)())
      ? fix.position
      : null;
  final Set<FactId> highlights = ref.read(tourHighlightIdsProvider);
  return ref
          .read(tourCityStoriesProvider)
          .where(
            (Fact fact) =>
                highlights.contains(fact.id) &&
                (here == null ||
                    here.distanceInMetersTo(tourStopPosition(fact)) <=
                        tourHighlightsAroundInMeters),
          )
          .take(tourMinStops)
          .length ==
      tourMinStops;
}
