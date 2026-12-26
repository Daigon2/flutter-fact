/// Schließt den Planer der Rallye (R14) an Fakten, Städte und bekannte Orte an.
library;

import 'package:fact_app/app/rally/round_route_planner.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Alles, was `plan_facts.dart` offen lässt.
final List<Override> rallyPlanningConnections = <Override>[
  planFactsProvider.overrideWith(_factsOf),
  planPlacesProvider.overrideWith(_placesOf),
  planHomeProvider.overrideWith(_homeOf),
];

/// So viele bekannte Orte stehen bei „Wo trefft ihr euch?“.
const int _mostPlaces = 6;

/// So weit ringsum zählen Stationen für einen Treffpunkt, und so weit liegen
/// zwei vorgeschlagene mindestens auseinander.
const double _reach = 800;
const double _apart = 400;

AsyncValue<PlanFacts> _factsOf(Ref ref) {
  final AppStrings strings = ref.watch(appStringsProvider);
  return ref
      .watch(allFactsProvider)
      .whenData(
        (List<Fact> facts) => PlanFacts(<PlanFact>[
          for (final Fact fact in facts) ?planFactOf(fact, strings),
        ]),
      );
}

/// [fact] für den Planer, `null` ohne Stadt, Ort oder Rätsel.
///
/// Ohne Ortsnamen steht die Kategorie da und nie der Titel: Der verrät manchmal
/// die Lösung (J260).
PlanFact? planFactOf(Fact fact, AppStrings strings) {
  final String language = strings.language.code;
  final cityId = fact.city?.id;
  final at = fact.coordinates;
  if (cityId == null || at == null || fact.puzzles.isEmpty) {
    return null;
  }
  return PlanFact(
    station: StationFact(
      factId: fact.id.value,
      place: placeNameOf(fact, language) ?? tourStopCategory(fact, strings),
      point: RoundPoint(at.latitude, at.longitude),
      isArchived: fact.isArchived,
      puzzles: <StationPuzzle>[
        for (final FactPuzzle puzzle in fact.puzzles)
          if (puzzle.id ?? puzzle.versionId case final String id)
            StationPuzzle(
              id: id,
              question: puzzle.question,
              hint: puzzle.hint,
              fit: !isForRounds(puzzle)
                  ? PuzzleFit.notForRounds
                  : AppLanguage.values.every(
                      (AppLanguage each) => puzzle.isAvailableIn(each.code),
                    )
                  ? PuzzleFit.good
                  : PuzzleFit.missingLanguage,
            ),
      ],
    ),
    cityId: cityId,
    category: tourStopCategory(fact, strings),
    hook: tourStopHook(fact, strings.language),
  );
}

/// Geplant wird für die Stadt auf der Karte. Wer in Berlin sitzt und München
/// ansieht, meint München.
City? _cityOf(Ref ref) =>
    ref.watch(currentCityProvider) ?? ref.watch(positionCityProvider);

/// So nah muss eine Geschichte liegen, damit ihre Stadt gemeint ist, wenn die
/// App selbst keine kennt, etwa ohne Netz.
const double _cityReach = 20000;

CityId? _cityIdOf(Ref ref, PlanFacts? facts) {
  if (_cityOf(ref)?.id case final CityId id) {
    return id;
  }
  final RoundPoint at = _centerOf(ref);
  final CityId? near = facts?.cityAt(at);
  return near != null &&
          facts!
              .inCity(near)
              .any((StationFact f) => f.point.metersTo(at) <= _cityReach)
      ? near
      : null;
}

/// Die Mitte der Stadt, sonst wo jemand steht, sonst wo die Karte beginnt.
RoundPoint _centerOf(Ref ref) {
  if (_cityOf(ref)?.center case final CityPoint center) {
    return RoundPoint(center.latitude, center.longitude);
  }
  if (ref.watch(roundPositionProvider) case PositionKnown(
    :final RoundPoint point,
  )) {
    return point;
  }
  final MapPosition map = ref.watch(creatorMapStartProvider).center;
  return RoundPoint(map.latitude, map.longitude);
}

PlanHome _homeOf(Ref ref) => (
  id: _cityIdOf(ref, ref.watch(planFactsProvider).value),
  name: _cityOf(ref)?.nameIn(ref.watch(appLanguageProvider).code),
  center: _centerOf(ref),
);

/// Bekannte Orte mit genug Geschichten ringsum, die meisten zuerst. Hat die
/// Stadt keine Liste, sind es Orte aus ihren Geschichten.
List<OwnPlace> _placesOf(Ref ref) {
  final City? city = _cityOf(ref);
  final PlanFacts? facts = ref.watch(planFactsProvider).value;
  final CityId? cityId = _cityIdOf(ref, facts);
  if (cityId == null || facts == null) {
    return const <OwnPlace>[];
  }
  final String language = ref.watch(appLanguageProvider).code;
  final List<StationFact> stations = facts
      .inCity(cityId)
      .where((StationFact fact) => fact.choosable.isNotEmpty)
      .toList();
  final List<OwnPlace> known = <OwnPlace>[
    if (city != null)
      for (final TourStartSpot spot in ref.watch(
        tourStartSpotsProvider(city.slug),
      ))
        OwnPlace(
          RoundPoint(spot.start.latitude, spot.start.longitude),
          name: spot.nameIn(language),
        ),
  ];
  return meetingPlaces(
    known.isNotEmpty ? known : _namedPlaces(ref, stations, language),
    stations,
  );
}

List<OwnPlace> _namedPlaces(
  Ref ref,
  List<StationFact> stations,
  String language,
) {
  final Map<FactId, Fact> facts = <FactId, Fact>{
    for (final Fact fact in ref.watch(allFactsProvider).value ?? const <Fact>[])
      fact.id: fact,
  };
  return <OwnPlace>[
    for (final StationFact station in stations)
      // Ein Titel ist kein Treffpunkt.
      if (placeNameOf(facts[FactId(station.factId)]!, language)
          case final String name)
        OwnPlace(station.point, name: name),
  ];
}

/// Die besten Treffpunkte aus [places]: viele [stations] ringsum, und nie zwei
/// dicht beieinander.
List<OwnPlace> meetingPlaces(
  List<OwnPlace> places,
  List<StationFact> stations,
) {
  final List<(int, OwnPlace)> ranked = <(int, OwnPlace)>[
    for (final OwnPlace place in places)
      (
        stations
            .where(
              (StationFact station) =>
                  station.point.metersTo(place.point) <= _reach,
            )
            .length,
        place,
      ),
  ]..sort(((int, OwnPlace) a, (int, OwnPlace) b) => b.$1.compareTo(a.$1));
  final List<OwnPlace> best = <OwnPlace>[];
  for (final (int around, OwnPlace place) in ranked) {
    if (around < PlanRules.fewStations || best.length == _mostPlaces) {
      break;
    }
    if (best.every(
      (OwnPlace other) =>
          other.name != place.name &&
          other.point.metersTo(place.point) >= _apart,
    )) {
      best.add(place);
    }
  }
  return best;
}
