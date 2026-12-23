/// Der Rundgang in der App (P125): sein Schalter und das, was er von anderen
/// Features braucht.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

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
  tourLocationAccessProvider.overrideWith(
    (ref) => switch (ref.watch(locationAccessProvider)) {
      LocationPhase.active ||
      LocationPhase.checking ||
      LocationPhase.requesting => TourLocationAccess.granted,
      LocationPhase.primeCard ||
      LocationPhase.later => TourLocationAccess.askable,
      LocationPhase.denied ||
      LocationPhase.serviceOff => TourLocationAccess.off,
    },
  ),
];
