/// Was jede Quelle von Startpunkten und Themenrouten zusagt (RG10).
///
/// Läuft gegen die mitgelieferte Liste, gegen den Supabase-Adapter mit
/// nachgestellten Zeilen und im Serververtrag gegen eine echte Datenbank.
library;

import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:flutter_test/flutter_test.dart';

/// [citySlug] ist eine Stadt mit Startpunkten, bei [hasRoutes] auch mit einer
/// Themenroute.
void tourContentContract({
  required Future<TourContentRepository> Function() open,
  required String citySlug,
  required bool hasRoutes,
}) {
  test('Startpunkte haben Kennung, Ort und Namen in beiden Sprachen', () async {
    final List<TourStartSpot> spots = await (await open()).startSpots(citySlug);
    expect(spots, isNotEmpty);
    expect(
      spots.map((TourStartSpot spot) => spot.id).toSet(),
      hasLength(spots.length),
    );
    for (final TourStartSpot spot in spots) {
      expect(spot.id, matches(r'^[a-z0-9]+(-[a-z0-9]+)*$'));
      expect(spot.names.keys, containsAll(<String>['de', 'en']));
      for (final String language in <String>['de', 'en']) {
        expect(spot.nameIn(language), isNotEmpty);
        expect(spot.nameIn(language), isNot(contains("'")), reason: 'E-738');
      }
      expect(spot.start.kind, TourStartKind.spot);
      expect(spot.start.spotId, spot.id);
      expect(spot.start.latitude.abs(), lessThanOrEqualTo(90));
      expect(spot.start.longitude.abs(), lessThanOrEqualTo(180));
    }
  });

  test('Themenrouten haben drei bis zwanzig verschiedene Stopps', () async {
    final TourContentRepository content = await open();
    final List<ThemedTourRoute> routes = await content.themedRoutes(citySlug);
    expect(routes, hasRoutes ? isNotEmpty : isEmpty);
    final Set<String> starts = <String>{
      for (final TourStartSpot spot in await content.startSpots(citySlug))
        spot.id,
    };
    for (final ThemedTourRoute route in routes) {
      expect(starts, contains(route.startId));
      expect(route.factIds.length, inInclusiveRange(3, tourMaxStops));
      expect(route.factIds.toSet(), hasLength(route.factIds.length));
      for (final String language in <String>['de', 'en']) {
        expect(route.nameIn(language), isNotEmpty);
        expect(route.descriptionIn(language), isNotEmpty);
      }
    }
  });

  test('eine Stadt ohne Inhalte ist leer und kein Fehler', () async {
    final TourContentRepository content = await open();
    expect(await content.startSpots('gibt-es-nicht'), isEmpty);
    expect(await content.themedRoutes('gibt-es-nicht'), isEmpty);
  });
}
