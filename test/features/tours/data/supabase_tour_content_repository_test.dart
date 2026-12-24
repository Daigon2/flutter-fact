import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/data/supabase_tour_content_repository.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';
import '../../../support/recording_diagnostic_sink.dart';
import '../../../support/view_columns.dart';
import '../domain/tour_content_contract.dart';

/// Der Adapter auf `public.tour_starts` und `public.tour_routes` (RG10).
void main() {
  late List<http.Request> requests;
  late RecordingDiagnosticSink sink;
  setUp(() {
    requests = <http.Request>[];
    sink = RecordingDiagnosticSink();
  });

  SupabaseTourContentRepository repository(
    http.Response Function(http.Request request) respond,
  ) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseTourContentRepository(client, diagnostics: sink);
  }

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
        request: request,
      );

  /// Antwortet je View mit eigenen Zeilen, für fremde Städte mit keiner.
  SupabaseTourContentRepository serving({
    List<Object?> starts = const <Object?>[],
    List<Object?> routes = const <Object?>[],
  }) => repository((http.Request r) {
    if (r.url.queryParameters['city_slug'] != 'eq.muenchen') {
      return reply(r, <Object?>[]);
    }
    return reply(r, r.url.path.endsWith('/tour_starts') ? starts : routes);
  });

  group('Vertrag:', () {
    tourContentContract(
      open: () async => serving(
        starts: <Object?>[
          _start(),
          _start(slug: 'muc-isartor'),
        ],
        routes: <Object?>[_route()],
      ),
      citySlug: 'muenchen',
      hasRoutes: true,
    );
  });

  test(
    'fragt genau die Spalten der Migration, in fester Reihenfolge',
    () async {
      final SupabaseTourContentRepository content = serving();
      await content.startSpots('muenchen');
      await content.themedRoutes('muenchen');

      expect(requests, hasLength(2));
      for (final (http.Request request, String view)
          in <(http.Request, String)>[
            (requests.first, 'tour_starts'),
            (requests.last, 'tour_routes'),
          ]) {
        final Uri url = request.url;
        expect(url.path, endsWith('/rest/v1/$view'));
        expect(
          viewColumns(Directory('supabase/migrations'), view: view),
          containsAll(url.queryParameters['select']!.split(',')),
        );
        expect(url.queryParameters['city_slug'], 'eq.muenchen');
        expect(
          url.queryParameters['order'],
          'sort_order.asc.nullslast,slug.asc.nullslast',
        );
      }
    },
  );

  test('ein Startpunkt kommt mit Ort und Namen an', () async {
    final List<TourStartSpot> spots = await serving(
      starts: <Object?>[_start(lat: 48, lng: 11)],
    ).startSpots('muenchen');
    final TourStartSpot spot = spots.single;
    expect(spot.id, 'muc-marienplatz');
    expect(spot.nameIn('de'), 'Marienplatz');
    expect(spot.nameIn('en'), 'Mary Square');
    // PostgREST schickt ganze Zahlen ohne Nachkommastelle.
    expect(spot.start.latitude, 48);
    expect(spot.start.longitude, 11);
  });

  test('E-738: ein gerader Apostroph der Redaktion wird zu ’', () async {
    const Map<String, Object?> texts = <String, Object?>{
      'en': <String, Object?>{
        'name': "St Peter's Square",
        'description': "Rome's heart.",
      },
    };
    final SupabaseTourContentRepository content = serving(
      starts: <Object?>[_start(i18n: texts)],
      routes: <Object?>[_route(i18n: texts)],
    );
    final TourStartSpot spot = (await content.startSpots('muenchen')).single;
    expect(spot.nameIn('en'), 'St Peter’s Square');
    expect(spot.isNamedLike("peter's", 'en'), isTrue);
    final ThemedTourRoute route = (await content.themedRoutes(
      'muenchen',
    )).single;
    expect(route.nameIn('en'), 'St Peter’s Square');
    expect(route.descriptionIn('en'), 'Rome’s heart.');
  });

  test('eine Route kommt mit ihren Stopps in Gehreihenfolge an', () async {
    final List<ThemedTourRoute> routes = await serving(
      routes: <Object?>[
        _route(factIds: <Object?>[9, 4, 7]),
      ],
    ).themedRoutes('muenchen');
    final ThemedTourRoute route = routes.single;
    expect(route.id, 'muc-bier');
    expect(route.startId, 'muc-marienplatz');
    expect(route.factIds, <int>[9, 4, 7]);
    expect(route.nameIn('en'), 'Beer');
    expect(route.descriptionIn('de'), 'Wo gebraut wurde.');
  });

  test('kaputte Zeilen kosten nur sich selbst und werden gemeldet', () async {
    final SupabaseTourContentRepository content = serving(
      starts: <Object?>[
        _start(slug: null),
        _start(slug: 7),
        _start(lat: null),
        _start(lat: 91),
        _start(lng: 'x'),
        _start(i18n: null),
        _start(
          i18n: <String, Object?>{
            'fr': <String, Object?>{'name': 'Place'},
          },
        ),
        _start(slug: 'gut'),
      ],
      routes: <Object?>[
        _route(startSlug: null),
        _route(factIds: null),
        _route(factIds: <Object?>[1, 2]),
        _route(factIds: <Object?>[1, 2, 'x']),
        _route(factIds: <Object?>[1, 2, 2]),
        _route(factIds: List<int>.generate(21, (int i) => i + 1)),
        _route(
          i18n: <String, Object?>{
            'de': <String, Object?>{'name': 'Nur ein Name'},
          },
        ),
        _route(slug: 'gut'),
      ],
    );
    expect(
      (await content.startSpots('muenchen')).map((TourStartSpot s) => s.id),
      <String>['gut'],
    );
    expect(
      (await content.themedRoutes('muenchen')).map((ThemedTourRoute r) => r.id),
      <String>['gut'],
    );
    expect(sink.names, <String>[
      SupabaseTourContentRepository.defectEvent,
      SupabaseTourContentRepository.defectEvent,
    ]);
    expect(sink.events.map((event) => event.attributes), <Map<String, String>>[
      <String, String>{'view': 'tour_starts', 'discarded': '7'},
      <String, String>{'view': 'tour_routes', 'discarded': '7'},
    ]);
  });

  test('fehlt die View noch, ist das ein gemeldeter Fehlschlag', () async {
    final SupabaseTourContentRepository content = repository(
      (http.Request r) =>
          reply(r, <String, Object?>{'code': 'PGRST205'}, status: 404),
    );
    await expectLater(
      content.startSpots('muenchen'),
      throwsA(
        isA<TourContentUnavailable>().having((e) => e.code, 'code', 'PGRST205'),
      ),
    );
    expect(sink.events.single.name, SupabaseTourContentRepository.failedEvent);
    expect(sink.events.single.attributes, <String, String>{
      'view': 'tour_starts',
      'code': 'PGRST205',
    });
  });

  test('ohne Netz ist es derselbe Fehlschlag mit der Fehlerart', () async {
    final SupabaseTourContentRepository content = repository(
      (http.Request r) => throw const SocketException('kein Netz'),
    );
    await expectLater(
      content.themedRoutes('muenchen'),
      throwsA(isA<TourContentUnavailable>()),
    );
    expect(sink.events.single.attributes['view'], 'tour_routes');
  });
}

Map<String, Object?> _start({
  Object? slug = 'muc-marienplatz',
  Object? lat = 48.1373,
  Object? lng = 11.5755,
  Object? i18n = const <String, Object?>{
    'de': <String, Object?>{'name': 'Marienplatz'},
    'en': <String, Object?>{'name': 'Mary Square'},
  },
}) => <String, Object?>{'slug': slug, 'lat': lat, 'lng': lng, '_i18n': i18n};

Map<String, Object?> _route({
  Object? slug = 'muc-bier',
  Object? startSlug = 'muc-marienplatz',
  Object? factIds = const <Object?>[1, 2, 3],
  Object? i18n = const <String, Object?>{
    'de': <String, Object?>{'name': 'Bier', 'description': 'Wo gebraut wurde.'},
    'en': <String, Object?>{
      'name': 'Beer',
      'description': 'Where they brewed.',
    },
  },
}) => <String, Object?>{
  'slug': slug,
  'start_slug': startSlug,
  'fact_ids': factIds,
  '_i18n': i18n,
};
