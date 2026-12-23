/// Der Rundgang auf der Hauptkarte: verbindet ihn mit Umschalter, Ortung und
/// Jagd.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_overlay.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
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
      isPlanning: ref.watch(mapModeProvider) == MapMode.tour,
      onClose: () => _explore(ref),
      onPickOnMap: onPickOnMap,
      onPlanAgain: () =>
          ref.read(mapModeProvider.notifier).select(MapMode.tour),
      onAskLocation: () =>
          reportDetached(_askLocation(ref), origin: 'tours.ask_location'),
    );
  }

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
