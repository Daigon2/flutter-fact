/// Startpunkte und Themenrouten einer Stadt (RG10, D40).
///
/// Die Startpunkte lädt das offene Blatt, je Stadt einmal. Nach einem Ausfall
/// erst wieder beim nächsten Start der App. Nach Themenrouten fragt noch
/// niemand, ihre Oberfläche braucht erst eine Skizze.
library;

import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Woher die Inhalte kommen. Den Server setzt `tours_composition.dart` ein,
/// und nur mit eingeschaltetem Rundgang.
final Provider<TourContentRepository> tourContentRepositoryProvider =
    Provider<TourContentRepository>((ref) => bundledTourContent);

final FutureProviderFamily<List<TourStartSpot>, String> _servedSpotsProvider =
    FutureProvider.family<List<TourStartSpot>, String>(
      (ref, String citySlug) =>
          ref.watch(tourContentRepositoryProvider).startSpots(citySlug),
      retry: (int retryCount, Object error) => null,
    );

/// Die Themenrouten der Stadt mit diesem Schlüssel.
final FutureProviderFamily<List<ThemedTourRoute>, String>
themedTourRoutesProvider = FutureProvider.family<List<ThemedTourRoute>, String>(
  (ref, String citySlug) =>
      ref.watch(tourContentRepositoryProvider).themedRoutes(citySlug),
  retry: (int retryCount, Object error) => null,
);

/// Die Startpunkte der Stadt mit diesem Schlüssel, sofort und ohne Fehler: bis
/// der Server welche liefert, die mitgelieferten. Seine Liste gilt dann ganz,
/// sonst käme ein Ort zurück, den die Redaktion herausgenommen hat.
final tourStartSpotsProvider = Provider.family<List<TourStartSpot>, String>((
  ref,
  String citySlug,
) {
  final List<TourStartSpot>? served = ref
      .watch(_servedSpotsProvider(citySlug))
      .value;
  return served == null || served.isEmpty
      ? tourStartSpotsForCity(FactCity(citySlug))
      : served;
});
