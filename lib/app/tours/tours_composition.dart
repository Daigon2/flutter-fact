/// Der Rundgang in der App (P125): sein Schalter und das, was er von anderen
/// Features braucht.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/tours/curated_tour.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/sealed_fact_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_stop_lines.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Das Schild in der Akte des Fakts [factId], ohne Rundgang `null` (N4).
String? tourNoteFor(WidgetRef ref, int factId) {
  final TourFactRole? role = ref.watch(tourFactRoleProvider(factId));
  final AppStrings strings = ref.watch(appStringsProvider);
  return switch (role) {
    TourFactIsStop(:final int number, :final int total) => strings.text(
      'walk.stop',
      params: <String, String>{'n': '$number', 'total': '$total'},
    ),
    TourFactIsDetour() => strings.text('walk.detour'),
    null => null,
  };
}

/// Was die Akte über einen Halt einer fertigen Tour wissen muss (P170).
typedef TourSeal = ({
  bool isSealed,
  bool isReadByChoice,
  void Function() readAnyway,
});

/// Siehe [TourSeal]. Wer am Ort ist, liest ohnehin.
TourSeal tourSealOf(
  WidgetRef ref, {
  required int factId,
  required bool isOnSite,
}) => (
  isSealed: ref.watch(sealedFactsProvider).containsKey(factId) && !isOnSite,
  isReadByChoice: ref.watch(tourReadByChoiceProvider(factId)),
  readAnyway: () => ref.read(readSealedFactProvider)(factId),
);

/// [at] in der Sprache des Fußweg-Dienstes.
WalkingPoint walkingPointOf(MapPosition at) =>
    (latitude: at.latitude, longitude: at.longitude);

/// Fragt [routes] nach dem Weg über einen ganzen Rundgang (P142).
TourWalkCall? _askForWalk(WalkingRoutes routes, List<MapPosition> ring) {
  for (int i = 1; i < ring.length; i++) {
    if (ring[i - 1].distanceInMetersTo(ring[i]) > walkingRouteMaxMeters) {
      return null;
    }
  }
  // Ein Rundweg endet, wo er beginnt; eine fertige Tour an ihrem Ziel.
  final bool isOpen = ring.last != ring.first;
  final WalkingRouteCall? call = routes.find(
    WalkingQuestion.tour(
      start: walkingPointOf(ring.first),
      goal: isOpen ? walkingPointOf(ring.last) : null,
      stops: <WalkingPoint>[
        for (final MapPosition stop in ring.sublist(1, ring.length - 1))
          walkingPointOf(stop),
      ],
    ),
  );
  return call == null ? null : (path: _pathOf(call), cancel: call.cancel);
}

Future<List<MapPosition>?> _pathOf(WalkingRouteCall call) async {
  try {
    return <MapPosition>[
      for (final WalkingPoint point in await call.path)
        MapPosition(latitude: point.latitude, longitude: point.longitude),
    ];
  } on NoWalkingRoute {
    return null;
  }
}

/// Die Einsetzungen für `bootstrap.dart`.
///
/// Ist der Schalter aus, antwortet [tourIsOnProvider] mit `false`, und niemand
/// fragt nach dem Rest: kein Knopf, kein gelesener Stand, keine Anfrage (A1).
List<Override> toursOverrides() => <Override>[
  tourIsOnProvider.overrideWith(
    (ref) =>
        ref.watch(newFeaturesProvider).contains(NewFeature.walkingTour) &&
        // Liegt beides da, gewinnt die Jagd, und der Rundgang wartet (N6).
        !ref.watch(huntRunningProvider),
  ),
  // P170: Karte und Akte fragen über `discovery`, die Regel gehört `tours`.
  sealedFactsProvider.overrideWith((ref) => ref.watch(tourSealedStopsProvider)),
  readSealedFactProvider.overrideWith(
    (ref) =>
        (int factId) =>
            ref.read(tourOpenedStopsProvider.notifier).readAnyway(factId),
  ),
  // Die Zeile vor dem Halt steht bei der Tour, in der Sprache der App.
  tourStopLineProvider.overrideWith(curatedStopLine),
  tourFixProvider.overrideWith((ref) {
    final DevicePosition? fix = ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    return fix == null
        ? null
        : TourFix(
            position: MapPosition(
              latitude: fix.latitude,
              longitude: fix.longitude,
            ),
            accuracyInMeters: fix.accuracyInMeters,
            measuredAt: fix.measuredAtUtc,
            isWalking: isWalkingSpeed(fix.speedInMetersPerSecond),
          );
  }),
  askTourWalkProvider.overrideWith((ref) {
    final WalkingRoutes? routes = ref.watch(walkingRoutesProvider);
    return routes == null
        ? null
        : (List<MapPosition> ring) => _askForWalk(routes, ring);
  }),
  // Am Halt ist, wer auf der Karte „nah“ wäre, auch mit gesperrtem Sammeln.
  tourIsAtStopProvider.overrideWithValue((
    MapPosition at,
    double accuracyInMeters,
    MapPosition stop,
  ) {
    final FactTapDecision decision = decideFactTap(
      user: at,
      accuracyInMeters: accuracyInMeters,
      fact: stop,
    );
    return decision.collects || decision.isLocked;
  }),
  tourLocationAccessProvider.overrideWith(
    (ref) => switch (ref.watch(locationAccessProvider)) {
      LocationPhase.active ||
      LocationPhase.checking ||
      LocationPhase.requesting => TourLocationAccess.granted,
      LocationPhase.primeCard ||
      LocationPhase.approximate ||
      LocationPhase.later => TourLocationAccess.askable,
      LocationPhase.denied ||
      LocationPhase.serviceOff => TourLocationAccess.off,
    },
  ),
];
