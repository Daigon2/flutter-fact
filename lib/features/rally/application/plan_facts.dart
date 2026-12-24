/// Was der Planer von der übrigen App braucht: Fakten, bekannte Orte und die
/// Stadt. `lib/app/rally/` setzt es ein, denn `rally` kennt keine Fakten.
library;

import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Fakt, wie ihn der Planer zeigt.
///
/// Sein Titel fehlt hier mit Absicht: Er verrät manchmal die Lösung, und die
/// Leitung spielt oft selbst mit (J260).
final class PlanFact {
  /// Erzeugt ihn.
  const PlanFact({
    required this.station,
    required this.cityId,
    required this.category,
    this.hook,
  });

  /// Ort und Rätsel.
  final StationFact station;

  /// Seine Stadt.
  final CityId cityId;

  /// „Architektur“.
  final String category;

  /// Der Anreißer in der eigenen Sprache.
  final String? hook;
}

/// Alle Fakten, die Station werden können.
final class PlanFacts {
  /// Nimmt [all] auf.
  PlanFacts(this.all)
    : _byId = <int, PlanFact>{
        for (final PlanFact fact in all) fact.station.factId: fact,
      };

  /// In keiner bestimmten Reihenfolge.
  final List<PlanFact> all;
  final Map<int, PlanFact> _byId;
  final Map<CityId, List<StationFact>> _inCity = <CityId, List<StationFact>>{};

  /// Der Fakt [id], `null`, wenn es ihn nicht mehr gibt.
  PlanFact? of(int id) => _byId[id];

  /// Die aus [city]. Alle Stationen eines Plans liegen in einer Stadt.
  List<StationFact> inCity(CityId city) => _inCity[city] ??= <StationFact>[
    for (final PlanFact fact in all)
      if (fact.cityId == city) fact.station,
  ];

  /// Die Stadt des Fakts, der [at] am nächsten liegt.
  CityId? cityAt(RoundPoint at) {
    PlanFact? nearest;
    double shortest = double.infinity;
    for (final PlanFact fact in all) {
      final double away = at.metersTo(fact.station.point);
      if (away < shortest) {
        nearest = fact;
        shortest = away;
      }
    }
    return nearest?.cityId;
  }
}

/// Die geladenen Fakten.
final Provider<AsyncValue<PlanFacts>> planFactsProvider =
    Provider<AsyncValue<PlanFacts>>(
      (Ref ref) => const AsyncLoading<PlanFacts>(),
    );

/// Bekannte Orte der Stadt, die beliebtesten zuerst. Kann leer sein.
final Provider<List<OwnPlace>> planPlacesProvider = Provider<List<OwnPlace>>(
  (Ref ref) => const <OwnPlace>[],
);

/// Die Stadt, für die jemand plant.
typedef PlanHome = ({CityId? id, String? name, RoundPoint center});

/// Siehe [PlanHome].
final Provider<PlanHome> planHomeProvider = Provider<PlanHome>(
  (Ref ref) => (id: null, name: null, center: const RoundPoint(0, 0)),
);

/// Sucht die Fakten von [draft]: in den geladenen, sonst in denen, die der
/// Server zum Plan geschickt hat. Dort steht auch, wo ein archivierter lag.
///
/// Sind die Fakten geladen und ein Fakt ist nicht dabei, gilt er als weg, auch
/// wenn der Server ihn beim letzten Speichern noch kannte.
StationFacts factsFor(PlanDraft draft, PlanFacts? loaded) => (int id) {
  final StationFact? now = loaded?.of(id)?.station;
  if (now != null) {
    return now;
  }
  final StationFact? before = draft.facts
      .where((StationFact fact) => fact.factId == id)
      .firstOrNull;
  return before == null || loaded == null || before.isArchived
      ? before
      : StationFact(
          factId: before.factId,
          place: before.place,
          point: before.point,
          puzzles: before.puzzles,
          isArchived: true,
        );
};
