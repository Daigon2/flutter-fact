/// Der Rundgang auf der Hauptkarte: verbindet ihn mit Umschalter, Ortung und
/// Jagd.
library;

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/app/shell/planning_mode.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/tour_stop_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_guide.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_overlay.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Karte der Nadel, unter dem Umschalter.
class TourPinOnMainMap extends StatelessWidget {
  /// Erzeugt die Ebene.
  const TourPinOnMainMap({super.key});

  @override
  Widget build(BuildContext context) => TourPinLayer(
    map: (MapSpotPicker picker) => MapSpotSurface(picker: picker),
  );
}

/// Siehe Bibliothek.
class ToursOnMainMap extends ConsumerWidget {
  /// Erzeugt die Ebene.
  const ToursOnMainMap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Eine Jagd kann beginnen, während das Blatt offen ist. Danach soll die
    // Karte wieder die normale sein.
    ref.listen(tourIsOnProvider, (_, bool isOn) {
      if (!isOn) {
        _explore(ref);
      }
    });
    if (!ref.watch(tourIsOnProvider)) {
      return const SizedBox.shrink();
    }
    // Losgegangen: Der Umschalter ist weg, und nach dem Ende soll die normale
    // Karte dastehen.
    ref.listen(tourUnderwayProvider, (_, bool isUnderway) {
      if (isUnderway) {
        _explore(ref);
      }
    });
    ref.listen(mapModeProvider, (_, MapMode mode) {
      final TourPlanningNotifier planning = ref.read(
        tourPlanningProvider.notifier,
      );
      if (mode == MapMode.tour) {
        planning.open();
      } else {
        planning.close();
      }
    });
    final bool isPlanning = ref.watch(mapIsPlanningTourProvider);
    return PlanningModeScope(
      isPlanning: isPlanning,
      child: TourOverlay(
        map: _link(ref),
        cardAnchor: DiscoveryAnchors.tourCard,
        isPlanning: isPlanning,
        mapTop: MapTopChrome.planningMapTop,
        attribution: const MapAttribution(),
        onClose: () => _explore(ref),
        onShowCities: () => reportDetached(
          openCityOverview(context, ref),
          origin: 'tours.show_cities',
        ),
        onPlanAgain: () =>
            ref.read(mapModeProvider.notifier).select(MapMode.tour),
        onAskLocation: () =>
            reportDetached(_askLocation(ref), origin: 'tours.ask_location'),
      ),
    );
  }

  /// Was Karte und Rundgang voneinander wissen. Vor dem Losgehen nichts.
  TourMapLink _link(WidgetRef ref) {
    if (!ref.watch(tourUnderwayProvider)) {
      return const TourMapLink();
    }
    final Map<int, Fact> stops = ref.watch(tourRunFactsProvider);
    final DevicePosition? fix = ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    final TourStopRequestNotifier requests = ref.read(
      tourStopRequestProvider.notifier,
    );
    final String? way = ref.watch(factWayProvider)?.factId;
    return TourMapLink(
      isCardOpen: ref.watch(factCardTargetProvider) != null,
      wayTo: int.tryParse(way ?? ''),
      isHomeWayShown: way == tourHomeWayId,
      wayLength: wayLengthText(
        ref.watch(wayRouteProvider),
        ref.watch(appStringsProvider),
      ),
      canCollect: (FactId id) => _canCollect(stops[id.value], fix),
      onWay: (FactId id) => requests.toggleWay(id.value),
      // „Trotzdem lesen“: erst die Wahl merken, dann die Akte öffnen.
      onRead: (FactId id) {
        ref.read(tourOpenedStopsProvider.notifier).readAnyway(id.value);
        requests.read(id.value);
      },
      onCollect: (FactId id) => requests.collect(id.value),
      // Der Start kann die eigene Haustür sein: Er geht so gerundet hinaus wie
      // der eigene Standort.
      onHomeWay: (MapPosition start) {
        final WalkingPoint home = coarseWalkingPoint(walkingPointOf(start));
        requests.toggleHomeWay(
          MapPosition(latitude: home.latitude, longitude: home.longitude),
        );
      },
    );
  }

  /// Dieselbe Regel wie beim Tipp auf den Ballon.
  static bool _canCollect(Fact? stop, DevicePosition? fix) =>
      stop != null &&
      fix != null &&
      decideFactTap(
        user: mapPositionOf(fix),
        accuracyInMeters: fix.accuracyInMeters,
        speedInMetersPerSecond: fix.speedInMetersPerSecond,
        fact: tourStopPosition(stop),
      ).collects;

  void _explore(WidgetRef ref) =>
      ref.read(mapModeProvider.notifier).select(MapMode.factFinder);

  Future<void> _askLocation(WidgetRef ref) =>
      ref.read(locationAccessProvider.notifier).turnOn();
}
