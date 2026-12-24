import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/discovery/data/server_walking_routes.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Fußweg über die Edge Function (P41). Keine Anfrage verlässt den Rechner.
void main() {
  late List<http.Request> requests;
  late FutureOr<http.Response> Function() answer;
  late DateTime now;
  late ServerWalkingRoutes routes;

  http.Response json(Object? body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json'},
  );

  http.Response refusal(int status, String code) =>
      json(<String, String>{'error': code}, status: status);

  setUp(() {
    requests = <http.Request>[];
    now = DateTime.utc(2026, 12, 23, 12);
    answer = () => json(<String, Object?>{
      'path': <Object?>[
        <double>[48.1351, 11.582],
        <double>[48.136, 11.583],
      ],
    });
    final FunctionsClient client = FunctionsClient(
      'https://projekt.test/functions/v1',
      <String, String>{'apikey': 'sb_publishable_test'},
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return answer();
      }),
    );
    addTearDown(client.dispose);
    routes = ServerWalkingRoutes(client, now: () => now);
  });

  WalkingRouteCall? tryToAsk() => routes.find(
    WalkingQuestion(
      from: (latitude: 48.13512345, longitude: 11.58198765),
      to: (latitude: 48.136, longitude: 11.583),
    ),
  );

  WalkingRouteCall ask() => tryToAsk()!;

  Matcher failsAs(NoRouteReason reason) => throwsA(
    isA<NoWalkingRoute>().having(
      (NoWalkingRoute e) => e.reason,
      'reason',
      reason,
    ),
  );

  final Matcher finds = completion(hasLength(2));
  final Matcher fails = failsAs(NoRouteReason.failed);

  test('schickt Start und Ziel, den Start auf zehn Meter gerundet, und sonst '
      'nichts', () async {
    expect(await ask().path, <WalkingPoint>[
      (latitude: 48.1351, longitude: 11.582),
      (latitude: 48.136, longitude: 11.583),
    ]);

    final http.Request request = requests.single;
    expect(request.method, 'POST');
    expect(request.url.toString(), endsWith('/functions/v1/walking-route'));
    expect(jsonDecode(request.body), <String, Object?>{
      'from': <String, Object?>{'lat': 48.1351, 'lng': 11.582},
      'to': <String, Object?>{'lat': 48.136, 'lng': 11.583},
    });
    expect(request.headers['apikey'], 'sb_publishable_test');
  });

  test('ein ganzer Rundgang ist eine Frage, beide Enden gerundet', () async {
    final WalkingQuestion question = WalkingQuestion.tour(
      start: (latitude: 48.13512345, longitude: 11.58198765),
      stops: <WalkingPoint>[
        (latitude: 48.136123, longitude: 11.583456),
        (latitude: 48.137, longitude: 11.584),
      ],
    );
    await expectLater(routes.find(question)!.path, finds);
    expect(jsonDecode(requests.single.body), <String, Object?>{
      'from': <String, Object?>{'lat': 48.1351, 'lng': 11.582},
      'stops': <Object?>[
        <String, Object?>{'lat': 48.136123, 'lng': 11.583456},
        <String, Object?>{'lat': 48.137, 'lng': 11.584},
        // Wieder daheim: genauso grob wie der Aufbruch.
        <String, Object?>{'lat': 48.1351, 'lng': 11.582},
      ],
    });
    expect('$question', isNot(contains('48')));
  });

  test('ein nicht eingerichteter Dienst wird bis zum Neustart nicht mehr '
      'gefragt', () async {
    answer = () => refusal(503, 'not_configured');
    await expectLater(ask().path, fails);
    now = now.add(const Duration(days: 1));
    expect(tryToAsk(), isNull);
    expect(requests, hasLength(1));
  });

  test('ein Schlüssel, den der Server nicht kennt, ebenso', () async {
    answer = () => refusal(401, 'not_allowed');
    await expectLater(ask().path, fails);
    expect(tryToAsk(), isNull);
  });

  test('ebenso, wenn es die Function noch nicht gibt', () async {
    // So antwortet Supabase selbst, ohne unser Kürzel.
    answer = () => json(<String, String>{'code': 'NOT_FOUND'}, status: 404);
    await expectLater(ask().path, fails);
    expect(tryToAsk(), isNull);
    expect(requests, hasLength(1));
  });

  test('eine Störung davor geht vorbei: auch ohne unser Kürzel darf sie nichts '
      'sperren', () async {
    for (final int status in <int>[500, 502, 503, 504, 546]) {
      answer = () => http.Response('<html>', status);
      await expectLater(ask().path, fails, reason: '$status');
    }
    expect(requests, hasLength(5));
  });

  test('eine Frage, die der Server nicht versteht, gilt nur für diesen '
      'Weg', () async {
    answer = () => refusal(400, 'invalid_request');
    await expectLater(ask().path, failsAs(NoRouteReason.refused));
    expect(tryToAsk(), isNotNull);
  });

  group('an der Grenze wartet sie so lange, wie der Server sagt', () {
    for (final (String name, Object? said, Duration pause)
        in <(String, Object?, Duration)>[
          ('Minutengrenze', 37, const Duration(seconds: 37)),
          ('Tageskontingent', 900, const Duration(minutes: 15)),
          ('ohne Angabe', null, const Duration(minutes: 1)),
          ('Unsinn', 'bald', const Duration(minutes: 1)),
          ('null Sekunden', 0, const Duration(minutes: 1)),
          ('viel zu lang', 1000000, const Duration(minutes: 15)),
        ]) {
      test(name, () async {
        answer = () => json(<String, Object?>{
          'error': 'limit_reached',
          'retryAfter': ?said,
        }, status: 429);
        await expectLater(ask().path, failsAs(NoRouteReason.busy));
        now = now.add(pause - const Duration(milliseconds: 1));
        expect(tryToAsk(), isNull);
        expect(requests, hasLength(1));

        now = now.add(const Duration(milliseconds: 1));
        expect(tryToAsk(), isNotNull);
      });
    }
  });

  test('kein Weg und ein stummer Dienst sperren nichts', () async {
    for (final http.Response response in <http.Response>[
      refusal(422, 'no_route'),
      refusal(422, 'too_far'),
      refusal(502, 'upstream_down'),
    ]) {
      answer = () => response;
      await expectLater(ask().path, fails);
    }
    answer = () => throw http.ClientException('kein Netz');
    await expectLater(ask().path, fails);
    expect(requests, hasLength(4));
  });

  test('unlesbare Antworten sind kein Weg', () async {
    for (final Object? body in <Object?>[
      null,
      <String, Object?>{},
      <String, Object?>{'path': <Object?>[]},
      <String, Object?>{
        'path': <Object?>[
          <double>[48, 11],
        ],
      },
      <String, Object?>{
        'path': <Object?>[
          <double>[48, 11],
          <Object>['48', 11],
        ],
      },
      <String, Object?>{
        'path': <Object?>[
          <double>[48, 11],
          <double>[95, 11],
        ],
      },
    ]) {
      answer = () => json(body);
      await expectLater(ask().path, fails, reason: '$body');
    }
  });

  test('Abbrechen beendet die Anfrage, die nächste geht wieder', () async {
    final Completer<http.Response> late = Completer<http.Response>();
    answer = () => late.future;
    final WalkingRouteCall call = ask();
    call.cancel();
    await expectLater(call.path, fails);

    answer = () => json(<String, Object?>{
      'path': <Object?>[
        <double>[48, 11],
        <double>[48.1, 11],
      ],
    });
    await expectLater(ask().path, finds);
  });

  testWidgets('nach zehn Sekunden ohne Antwort ist Schluss', (tester) async {
    answer = () => Completer<http.Response>().future;
    Object? error;
    unawaited(ask().path.then((_) {}, onError: (Object e) => error = e));
    await tester.pump(walkingRouteTimeout - const Duration(milliseconds: 1));
    expect(error, isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(error, isA<NoWalkingRoute>());
  });

  test('kein Fehler und keine Frage verrät Koordinaten', () {
    final WalkingQuestion question = WalkingQuestion(
      from: (latitude: 48.1351, longitude: 11.582),
      to: (latitude: 48.136, longitude: 11.583),
    );
    expect('$question', isNot(contains('48')));
    expect(
      '${const NoWalkingRoute(NoRouteReason.failed)}',
      isNot(contains('48')),
    );
  });
}
