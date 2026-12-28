/// Woher Startpunkte und Themenrouten kommen (RG10, D40).
library;

import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';

/// Inhalte der Redaktion für den Rundgang, je Stadt.
///
/// Der Rundgang einer Person gehört nicht hierher, der bleibt am Gerät. Leer
/// heißt: für diese Stadt gibt es nichts. Beide Abfragen werfen
/// [TourContentUnavailable], wenn die Quelle nicht brauchbar antwortet.
abstract interface class TourContentRepository {
  /// Die Startpunkte der Stadt mit dem Schlüssel [citySlug].
  Future<List<TourStartSpot>> startSpots(String citySlug);

  /// Die Themenrouten der Stadt [citySlug] in der Reihenfolge der Redaktion.
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug);
}

/// Startpunkte oder Routen waren nicht zu bekommen.
final class TourContentUnavailable implements Exception {
  /// Erzeugt den Fehler mit einem kurzen Code für die Diagnose.
  const TourContentUnavailable(this.code);

  /// Was schiefging: ein PostgREST-Code oder die Art der Ausnahme.
  final String code;

  @override
  String toString() => 'TourContentUnavailable($code)';
}
