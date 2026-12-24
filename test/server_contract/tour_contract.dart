import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/tours/domain/tour_content_contract.dart';
import 'support/device.dart';
import 'support/world.dart';

/// Startpunkte und Themenrouten: die Redaktion schreibt, ein Gast liest (P125).
void tourContract(World Function() world) {
  late String startSlug;
  late String routeSlug;
  late String routeId;
  late List<int> factIds;

  setUpAll(() async {
    final Device editor = world().editor;
    startSlug = 'p125-${world().run}';
    routeSlug = 'p125-route-${world().run}';
    factIds = <int>[
      for (final Fact fact in world().facts)
        if (fact.city?.slug == World.citySlug && fact.hasLocation)
          fact.id.value,
    ].take(4).toList();
    final Map<String, Object?> start = await editor.command(
      'save_editor_tour_start',
      <String, Object?>{
        'p_id': null,
        'p_expected_version': 0,
        'p_payload': <String, Object?>{
          'payload_version': 1,
          'city_id': world().city.id.value,
          'slug': startSlug,
          'latitude': 51.5339,
          'longitude': 9.9356,
          'emoji': '🪿',
          'texts': _texts(<String>['name']),
        },
      },
    );
    await editor.command(
      'publish_tour_start',
      _step(start['tour_start_id'], 1),
    );
    final Map<String, Object?> route = await editor.command(
      'save_editor_tour_route',
      <String, Object?>{
        'p_id': null,
        'p_expected_version': 0,
        'p_payload': <String, Object?>{
          'payload_version': 1,
          'city_id': world().city.id.value,
          'slug': routeSlug,
          'tour_start_id': start['tour_start_id'],
          'fact_ids': factIds.reversed.toList(),
          'texts': _texts(<String>['name', 'description']),
        },
      },
    );
    routeId = route['route_id']! as String;
    await editor.command('publish_tour_route', _step(routeId, 1));
  });

  tourContentContract(
    open: () async => world().guest.tourContent,
    citySlug: World.citySlug,
    hasRoutes: true,
  );

  test('ein Gast liest, was die Redaktion geschrieben hat', () async {
    final TourStartSpot spot = (await world().guest.tourContent.startSpots(
      World.citySlug,
    )).singleWhere((TourStartSpot spot) => spot.id == startSlug);
    expect(spot.emoji, '🪿');
    expect(spot.nameIn('de'), 'name de');
    expect(spot.start.latitude, closeTo(51.5339, 0.0000001));
    expect(spot.start.longitude, closeTo(9.9356, 0.0000001));

    final ThemedTourRoute route = (await world().guest.tourContent.themedRoutes(
      World.citySlug,
    )).singleWhere((ThemedTourRoute route) => route.id == routeSlug);
    expect(route.startId, startSlug);
    expect(route.factIds, factIds.reversed);
    expect(route.descriptionIn('en'), 'description en');
    expect(
      world().guest.diagnostics.names,
      isNot(contains(startsWith('tours.'))),
    );
  });

  test('ohne die Rolle schreibt niemand, archiviert ist sie weg', () async {
    await expectLater(
      world().guest.command('archive_tour_route', _step(routeId, 2)),
      throwsA(isA<PostgrestException>().having((e) => e.code, 'code', '42501')),
    );
    await world().editor.command('archive_tour_route', _step(routeId, 2));
    expect(
      (await world().guest.tourContent.themedRoutes(
        World.citySlug,
      )).map((ThemedTourRoute route) => route.id),
      isNot(contains(routeSlug)),
    );
  });
}

Map<String, Object?> _step(Object? id, int version) => <String, Object?>{
  'p_id': id,
  'p_expected_version': version,
  'p_reason': 'Serververtrag',
};

List<Object?> _texts(List<String> fields) => <Object?>[
  for (final String language in <String>['de', 'en'])
    <String, Object?>{
      'language_code': language,
      for (final String field in fields) field: '$field $language',
    },
];
