import 'dart:convert';
import 'dart:io';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/city/data/supabase_city_repository.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/view_columns.dart';

/// Der Adapter auf `public.cities`.
///
/// `view_rows/public_cities.json` ist am 16.12.2026 aus dem lokalen Stack als
/// `anon` gelesen, nach `db reset` mit `supabase/seed.sql`.
void main() {
  late List<http.Request> requests;
  late _Sink sink;
  setUp(() {
    requests = <http.Request>[];
    sink = _Sink();
  });

  SupabaseCityRepository repository(
    http.Response Function(http.Request request) respond,
  ) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _InMemoryPkceStorage(),
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseCityRepository(client, diagnostics: sink);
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

  Map<String, Object?> row({
    Object? id = 'm',
    Object? slug = 'muenchen',
    Object? name = 'München',
    Object? country = 'DE',
    Object? lat = 48.1,
    Object? lng = 11.5,
    Object? i18n = const <String, Object?>{},
  }) => <String, Object?>{
    'id': id,
    'slug': slug,
    'name': name,
    'country_code': country,
    'lat': lat,
    'lng': lng,
    '_i18n': i18n,
  };

  test('echte Zeilen der View werden zwei vollständige Städte', () async {
    final Object? rows = jsonDecode(
      File(
        'test/features/city/data/view_rows/public_cities.json',
      ).readAsStringSync(),
    );
    final List<City> cities = await repository(
      (http.Request r) => reply(r, rows),
    ).fetchCities();

    expect(cities.map((City c) => c.slug), <String>['goettingen', 'muenchen']);
    final City muenchen = cities.last;
    expect(muenchen.id, const CityId('0c439144-8426-42df-a873-006857791eb8'));
    expect(muenchen.name, 'München');
    expect(muenchen.nameIn('en'), 'Munich');
    expect(muenchen.countryCode, 'DE');
    expect(
      muenchen.center,
      const CityPoint(latitude: 48.125614, longitude: 11.534403),
    );
    expect(sink.events, isEmpty);
  });

  test('fragt genau die Spalten, die die Migration liefert', () async {
    await repository((http.Request r) => reply(r, <Object>[])).fetchCities();

    final Uri url = requests.single.url;
    expect(url.path, endsWith('/rest/v1/cities'));
    expect(
      url.queryParameters['select']!.split(',').toSet(),
      viewColumns(Directory('supabase/migrations'), view: 'cities'),
    );
    expect(url.queryParameters['order'], startsWith('slug.asc'));
  });

  test('keine Städte sind eine leere Liste und kein Fehler', () async {
    expect(
      await repository((http.Request r) => reply(r, <Object>[])).fetchCities(),
      isEmpty,
    );
    expect(sink.events, isEmpty);
  });

  test('eine kaputte Zeile kostet nur sich selbst und wird gemeldet', () async {
    final List<City> cities = await repository(
      (http.Request r) => reply(r, <Object?>[
        row(id: null),
        row(id: 7),
        row(slug: ' '),
        row(name: null),
        row(id: 'r', slug: 'rom', name: 'Rom'),
      ]),
    ).fetchCities();

    expect(cities.map((City c) => c.slug), <String>['rom']);
    expect(sink.events.single.name, SupabaseCityRepository.defectEvent);
    expect(sink.events.single.attributes['discarded'], '4');
  });

  test('ohne brauchbaren Mittelpunkt bleibt die Stadt in der Liste', () async {
    final List<City> cities = await repository(
      (http.Request r) => reply(r, <Object?>[
        row(slug: 'a', lat: null, lng: null),
        row(slug: 'b', lat: 91),
        row(slug: 'c', lat: '48.1'),
        row(slug: 'd', lat: 48, lng: 11),
      ]),
    ).fetchCities();

    expect(cities, hasLength(4));
    expect(cities.take(3).map((City c) => c.center), everyElement(isNull));
    expect(
      cities.last.center,
      const CityPoint(latitude: 48, longitude: 11),
      reason: 'PostgREST schickt ganze Zahlen ohne Nachkommastelle',
    );
  });

  test('unbrauchbare Übersetzungen fallen auf den Grundnamen', () async {
    final List<City> cities = await repository(
      (http.Request r) => reply(r, <Object?>[
        row(slug: 'a', i18n: 'text'),
        row(
          slug: 'b',
          i18n: <String, Object?>{
            'en': <String, Object?>{'name': ' '},
            'it': 'Monaco',
          },
        ),
        row(slug: 'c', i18n: null),
      ]),
    ).fetchCities();

    expect(cities, hasLength(3));
    for (final City city in cities) {
      expect(city.nameIn('en'), 'München');
      expect(city.nameIn('it'), 'München');
    }
  });

  test('fehlt die View noch, ist das ein gemeldeter Fehlschlag', () async {
    // So antwortet PostgREST, solange die Migration nicht ausgespielt ist.
    final SupabaseCityRepository cities = repository(
      (http.Request r) => reply(r, <String, Object?>{
        'code': 'PGRST205',
        'message': "Could not find the table 'public.cities'",
      }, status: 404),
    );

    await expectLater(
      cities.fetchCities(),
      throwsA(
        isA<CityListUnavailable>().having((e) => e.code, 'code', 'PGRST205'),
      ),
    );
    expect(sink.events.single.name, SupabaseCityRepository.unavailableEvent);
    expect(sink.events.single.attributes, <String, String>{'code': 'PGRST205'});
  });

  test('ohne Netz ist es derselbe Fehlschlag mit der Fehlerart', () async {
    final SupabaseCityRepository cities = repository(
      (http.Request r) => throw const SocketException('kein Netz'),
    );

    await expectLater(
      cities.fetchCities(),
      throwsA(isA<CityListUnavailable>()),
    );
    expect(sink.events.single.name, SupabaseCityRepository.unavailableEvent);
  });
}

class _Sink implements DiagnosticSink {
  final List<DiagnosticEvent> events = <DiagnosticEvent>[];

  @override
  void report(DiagnosticEvent event) => events.add(event);
}

class _InMemoryPkceStorage extends GotrueAsyncStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
}
