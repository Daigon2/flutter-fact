/// Der Rundgang in der App (P125): sein Schalter und das, was er von anderen
/// Features braucht.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/data/supabase_tour_content_repository.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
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
  final WalkingRouteCall? call = routes.find(
    WalkingQuestion.tour(
      start: walkingPointOf(ring.first),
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
  // Ohne Schalter bleibt die mitgelieferte Liste, und niemand fragt den Server.
  tourContentRepositoryProvider.overrideWith(
    (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.walkingTour)
        ? SupabaseTourContentRepository(
            ref.watch(supabaseClientProvider),
            diagnostics: ref.watch(diagnosticSinkProvider),
          )
        : bundledTourContent,
  ),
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
