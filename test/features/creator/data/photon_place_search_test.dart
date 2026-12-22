import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/creator/data/photon_place_search.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Abruf bei Photon gegen einen Server auf diesem Rechner (P107). Keine
/// Anfrage verlässt ihn: das Ziel ist immer die Schleifenadresse.
void main() {
  late HttpServer server;
  late PhotonPlaceSearch search;
  late List<HttpRequest> requests;
  late FutureOr<void> Function(HttpRequest request) answer;

  final String andechs = File(
    'test/features/creator/data/photon_samples/kloster_andechs.json',
  ).readAsStringSync();

  Future<void> reply(HttpRequest request, String body, {int status = 200}) {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(body);
    return request.response.close();
  }

  PhotonPlaceSearch at(int port, {Duration timeout = photonTimeout}) {
    final PhotonPlaceSearch made = PhotonPlaceSearch(
      endpoint: Uri.http('127.0.0.1:$port', '/api/'),
      timeout: timeout,
    );
    addTearDown(made.close);
    return made;
  }

  setUp(() async {
    requests = <HttpRequest>[];
    answer = (HttpRequest request) => reply(request, andechs);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      requests.add(request);
      await answer(request);
    });
    addTearDown(() => server.close(force: true));
    search = at(server.port);
  });

  PlaceQuery query(
    String text, {
    String language = 'de',
    ({double latitude, double longitude})? center,
  }) => PlaceQuery.of(text, languageCode: language, mapCenter: center)!;

  Matcher failsWith(PlaceSearchFailureKind kind) => throwsA(
    isA<PlaceSearchFailure>().having(
      (PlaceSearchFailure f) => f.kind,
      'kind',
      kind,
    ),
  );

  test('fragt nach dem Text, der Sprache und der groben Gegend, sonst '
      'nichts', () async {
    final List<FoundPlace> places = await search
        .find(
          query(
            'Kloster & Größe?',
            center: (latitude: 47.97444, longitude: 11.18313),
          ),
        )
        .places;
    expect(places.first.name, 'Kloster Andechs');
    final HttpRequest sent = requests.single;
    expect(sent.method, 'GET');
    expect(sent.uri.path, '/api/');
    expect(sent.uri.queryParameters, <String, String>{
      'q': 'Kloster & Größe?',
      'lang': 'de',
      'limit': '10',
      'lat': '48.0',
      'lon': '11.2',
      'zoom': '10',
    });
    final List<String> headers = <String>[];
    sent.headers.forEach((String name, _) => headers.add(name));
    expect(
      headers,
      unorderedEquals(<String>['user-agent', 'accept-encoding', 'host']),
    );
    expect(sent.headers.value('user-agent'), photonUserAgent);
  });

  test('ohne Gegend keine Koordinaten, fremde Sprachen auf Englisch', () async {
    await search.find(query('Rome', language: 'sl')).places;
    expect(requests.single.uri.queryParameters, <String, String>{
      'q': 'Rome',
      'lang': 'en',
      'limit': '10',
    });
  });

  group('eine Hausnummer, die es nicht gibt', () {
    String street(String street, {String? number}) =>
        jsonEncode(<String, Object?>{
          'features': <Object?>[
            <String, Object?>{
              'properties': <String, Object?>{
                'type': number == null ? 'street' : 'house',
                'city': 'München',
                if (number == null) 'name': street else 'street': street,
                'housenumber': ?number,
              },
              'geometry': <String, Object?>{
                'coordinates': <Object?>[11.5, 48.1],
              },
            },
          ],
        });
    final String wrong = street('Wackersberger Straße', number: '9');

    test('fragt einmal ohne sie nach und nimmt die Straße', () async {
      answer = (HttpRequest r) =>
          reply(r, requests.length == 1 ? wrong : street('Sendlinger Straße'));
      final List<FoundPlace> places = await search
          .find(query('Sendlinger Str. 9'))
          .places;
      expect(places.single.name, 'Sendlinger Straße');
      expect(
        <String?>[
          for (final HttpRequest r in requests) r.uri.queryParameters['q'],
        ],
        <String>['Sendlinger Str. 9', 'Sendlinger Str.'],
      );
    });

    test('hilft auch das nicht, bleiben die ersten Treffer', () async {
      answer = (HttpRequest r) =>
          reply(r, requests.length == 1 ? wrong : street('Nebenstraße'));
      final List<FoundPlace> places = await search
          .find(query('Sendlinger Str. 9'))
          .places;
      expect(places.single.name, 'Wackersberger Straße 9');
      expect(requests, hasLength(2));
    });

    test('scheitert die zweite Anfrage, gelten die ersten Treffer', () async {
      answer = (HttpRequest r) =>
          reply(r, wrong, status: requests.length == 1 ? 200 : 503);
      final List<FoundPlace> places = await search
          .find(query('Sendlinger Str. 9'))
          .places;
      expect(places.single.name, 'Wackersberger Straße 9');
    });
  });

  test('der voreingestellte Dienst ist komoot über HTTPS', () {
    expect('$photonDefaultEndpoint', 'https://photon.komoot.io/api/');
  });

  test('keine Treffer sind eine leere Liste', () async {
    answer = (HttpRequest r) =>
        reply(r, '{"type":"FeatureCollection","features":[]}');
    expect(await search.find(query('xqzwvkj')).places, isEmpty);
  });

  for (final int status in <int>[301, 400, 403, 429, 500, 503]) {
    test('Status $status: der Dienst ist gerade nicht da', () async {
      answer = (HttpRequest r) {
        r.response.headers.set('location', '/api/?weiter');
        return reply(r, andechs, status: status);
      };
      await expectLater(
        search.find(query('Andechs')).places,
        failsWith(PlaceSearchFailureKind.unavailable),
      );
      // Weder weitergeleitet noch wiederholt.
      expect(requests, hasLength(1));
    });
  }

  for (final int status in <int>[403, 429]) {
    test(
      'nach einem $status fragt die App bis zum Neustart nicht mehr',
      () async {
        answer = (HttpRequest r) => reply(r, andechs, status: status);
        final Matcher fails = failsWith(PlaceSearchFailureKind.unavailable);
        await expectLater(search.find(query('Andechs')).places, fails);
        answer = (HttpRequest r) => reply(r, andechs);
        await expectLater(search.find(query('Erling')).places, fails);
        expect(requests, hasLength(1));
      },
    );
  }

  test('zwei Serverfehler hintereinander beenden die Suche, einer '
      'nicht', () async {
    final Matcher fails = failsWith(PlaceSearchFailureKind.unavailable);
    Future<void> broken() async {
      answer = (HttpRequest r) => reply(r, '', status: 503);
      await expectLater(search.find(query('Andechs')).places, fails);
    }

    await broken();
    answer = (HttpRequest r) => reply(r, andechs);
    expect(await search.find(query('Andechs')).places, isNotEmpty);
    await broken();
    await broken();
    expect(requests, hasLength(4));
    answer = (HttpRequest r) => reply(r, andechs);
    await expectLater(search.find(query('Andechs')).places, fails);
    expect(requests, hasLength(4));
  });

  for (final (String name, String body) in <(String, String)>[
    ('HTML statt JSON', '<html>Anmelden im WLAN</html>'),
    ('eine andere Antwort', '{"message":"nein"}'),
    ('viel zu groß', '{"features":["${'x' * 300000}"]}'),
  ]) {
    test(
      '$name: der Dienst ist gerade nicht da',
      () => expectLater(() {
        answer = (HttpRequest r) => reply(r, body);
        return search.find(query('Andechs')).places;
      }(), failsWith(PlaceSearchFailureKind.unavailable)),
    );
  }

  test('ohne Verbindung: offline', () async {
    final int port = server.port;
    await server.close(force: true);
    await expectLater(
      at(port).find(query('Andechs')).places,
      failsWith(PlaceSearchFailureKind.offline),
    );
  });

  test('antwortet niemand, ist nach der Frist Schluss', () async {
    answer = (_) {};
    await expectLater(
      at(
        server.port,
        timeout: const Duration(milliseconds: 80),
      ).find(query('Andechs')).places,
      failsWith(PlaceSearchFailureKind.unavailable),
    );
  });

  test('Abbrechen beendet die Verbindung sofort', () async {
    final Completer<void> arrived = Completer<void>();
    final Completer<void> gone = Completer<void>();
    answer = (HttpRequest request) {
      arrived.complete();
      unawaited(
        request.response.done.then<void>(
          (_) => gone.complete(),
          onError: (_) => gone.complete(),
        ),
      );
      // Eine Antwort, die nie fertig wird.
      request.response
        ..bufferOutput = false
        ..contentLength = 1000000
        ..write('{');
      final Timer drip = Timer.periodic(
        const Duration(milliseconds: 10),
        (_) => request.response.write(' '),
      );
      addTearDown(drip.cancel);
    };
    final PlaceSearchCall call = search.find(query('Andechs'));
    await arrived.future;
    call.cancel();
    await expectLater(call.places, failsWith(PlaceSearchFailureKind.cancelled));
    await gone.future.timeout(const Duration(seconds: 3));
  });

  test('Abbrechen vor dem Verbinden schickt nichts und wirft nichts '
      'Unbehandeltes', () async {
    // Niemand wartet auf `places`; ein unbehandelter Fehler ließe den Test
    // scheitern und in der App einen Absturzbericht entstehen.
    search.find(query('Andechs')).cancel();
    await search.find(query('Erling')).places;
    expect(requests.single.uri.queryParameters['q'], 'Erling');
  });

  test('Abbrechen nach der Antwort ändert nichts mehr', () async {
    final PlaceSearchCall call = search.find(query('Andechs'));
    final List<FoundPlace> places = await call.places;
    call.cancel();
    expect(await call.places, places);
  });
}
