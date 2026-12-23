import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/creator/data/server_place_search.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Die Ortssuche über die Edge Function (P109). Keine Anfrage verlässt den
/// Rechner.
void main() {
  late List<http.Request> requests;
  late FutureOr<http.Response> Function() answer;
  late ServerPlaceSearch search;

  http.Response json(Object? body, {int status = 200}) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );

  Map<String, Object?> place({
    Object? name = 'Bergstraße 2',
    Object? detail = '82346 Andechs',
    Object? kind = 'spot',
    Object? lat = 47.97444,
    Object? lng = 11.18313,
  }) => <String, Object?>{
    'name': name,
    'detail': detail,
    'kind': kind,
    'lat': lat,
    'lng': lng,
  };

  setUp(() {
    requests = <http.Request>[];
    answer = () => json(<String, Object?>{
      'places': <Object?>[place()],
    });
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return answer();
      }),
    );
    addTearDown(client.dispose);
    search = ServerPlaceSearch(client);
  });

  PlaceSearchCall find({({double latitude, double longitude})? center}) =>
      search.find(
        PlaceQuery.of('Bergstraße 2', languageCode: 'de', mapCenter: center)!,
      );

  Matcher failsWith(PlaceSearchFailureKind kind) => throwsA(
    isA<PlaceSearchFailure>().having(
      (PlaceSearchFailure f) => f.kind,
      'kind',
      kind,
    ),
  );

  test('schickt Text, Sprache und die grobe Gegend, sonst nichts', () async {
    final List<FoundPlace> places = await find(
      center: (latitude: 47.97444, longitude: 11.18313),
    ).places;

    final http.Request request = requests.single;
    expect(request.url.toString(), endsWith('/functions/v1/place-search'));
    expect(jsonDecode(request.body), <String, Object?>{
      'text': 'Bergstraße 2',
      'lang': 'de',
      'near': <String, Object?>{'lat': 48.0, 'lng': 11.2},
    });
    expect(places.single.name, 'Bergstraße 2');
    expect(places.single.detail, '82346 Andechs');
    expect(places.single.kind, FoundPlaceKind.spot);
    expect(places.single.latitude, 47.97444);
    expect(places.single.longitude, 11.18313);
  });

  test('ohne Kartenmitte fehlt die Gegend', () async {
    await find().places;
    expect(jsonDecode(requests.single.body), isNot(contains('near')));
  });

  test('jede Art der Function kennt auch die App', () async {
    answer = () => json(<String, Object?>{
      'places': <Object?>[
        for (final FoundPlaceKind kind in FoundPlaceKind.values)
          place(kind: kind.name),
        place(kind: 'später dazugekommen'),
      ],
    });
    expect(
      (await find().places).map((FoundPlace place) => place.kind),
      <FoundPlaceKind>[...FoundPlaceKind.values, FoundPlaceKind.spot],
    );
  });

  test('eine unlesbare Zeile fehlt, die übrigen bleiben', () async {
    answer = () => json(<String, Object?>{
      'places': <Object?>[
        place(name: null),
        place(lat: 95),
        'kaputt',
        place(name: 'Andechs'),
      ],
    });
    expect((await find().places).single.name, 'Andechs');
  });

  test('jede Ablehnung heißt: gerade nicht erreichbar', () async {
    for (final (int status, String code) in <(int, String)>[
      (429, 'limit_reached'),
      (502, 'upstream_down'),
      (503, 'not_configured'),
    ]) {
      answer = () => json(<String, String>{'error': code}, status: status);
      await expectLater(
        find().places,
        failsWith(PlaceSearchFailureKind.unavailable),
      );
    }
    answer = () => json(<String, Object?>{});
    await expectLater(
      find().places,
      failsWith(PlaceSearchFailureKind.unavailable),
    );
  });

  test('ohne Netz sagt sie das', () async {
    answer = () => throw http.ClientException('kein Netz');
    await expectLater(find().places, failsWith(PlaceSearchFailureKind.offline));
  });

  test('Abbrechen beendet die Suche', () async {
    answer = () => Completer<http.Response>().future;
    final PlaceSearchCall call = find()..cancel();
    await expectLater(call.places, failsWith(PlaceSearchFailureKind.cancelled));
  });

  testWidgets('nach sechs Sekunden ohne Antwort ist Schluss', (tester) async {
    answer = () => Completer<http.Response>().future;
    Object? error;
    unawaited(find().places.then((_) {}, onError: (Object e) => error = e));
    await tester.pump(
      serverPlaceSearchTimeout - const Duration(milliseconds: 1),
    );
    expect(error, isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(
      (error! as PlaceSearchFailure).kind,
      PlaceSearchFailureKind.unavailable,
    );
  });
}
