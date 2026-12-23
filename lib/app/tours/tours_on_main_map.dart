/// Der Rundgang auf der Hauptkarte: verbindet ihn mit Umschalter, Ortung und
/// Jagd.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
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
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_guide.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_overlay.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class ToursOnMainMap extends ConsumerWidget {
  /// Erzeugt die Ebene.
  const ToursOnMainMap({required this.onPickOnMap, super.key});

  /// Öffnet die Karte zum Zeigen.
  final PickTourStart onPickOnMap;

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
      if (mode == MapMode.tour) {
        ref.read(tourPlanningProvider.notifier).open();
      }
    });
    return TourOverlay(
      map: _link(ref),
      isPlanning: ref.watch(mapModeProvider) == MapMode.tour,
      onClose: () => _explore(ref),
      onPickOnMap: onPickOnMap,
      onPlanAgain: () =>
          ref.read(mapModeProvider.notifier).select(MapMode.tour),
      onAskLocation: () =>
          reportDetached(_askLocation(ref), origin: 'tours.ask_location'),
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
    return TourMapLink(
      isCardOpen: ref.watch(factCardTargetProvider) != null,
      wayTo: int.tryParse(ref.watch(factWayProvider)?.factId ?? ''),
      wayLength: wayLengthText(
        ref.watch(wayRouteProvider),
        ref.watch(appStringsProvider),
      ),
      canCollect: (FactId id) => _canCollect(stops[id.value], fix),
      onWay: (FactId id) => requests.toggleWay(id.value),
      onCollect: (FactId id) => requests.collect(id.value),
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

  Future<void> _askLocation(WidgetRef ref) {
    final LocationAccessNotifier access = ref.read(
      locationAccessProvider.notifier,
    );
    switch (ref.read(locationAccessProvider)) {
      case LocationPhase.primeCard || LocationPhase.later:
        // Wer hier tippt, hat gerade gesagt, wofür. Die Erklärkarte wäre eine
        // zweite Frage.
        access.showCard();
        return access.allow();
      case LocationPhase.denied || LocationPhase.serviceOff:
        return access.openSettings();
      case LocationPhase.active ||
          LocationPhase.checking ||
          LocationPhase.requesting:
        return Future<void>.value();
    }
  }
}
