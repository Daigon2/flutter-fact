// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/rally/data/supabase_rally_rounds.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';
import '../../../support/recording_diagnostic_sink.dart';

const RoundId _round = RoundId('runde-1');

/// Eine Sitzung, die nie abläuft: Der Ausweis ist nicht lesbar und wird es hier
/// auch nicht.
final String _session = jsonEncode(<String, Object?>{
  'access_token': 'ausweis',
  'token_type': 'bearer',
  'user': <String, Object?>{
    'id': 'lea',
    'aud': 'authenticated',
    'created_at': '2026-12-23T09:00:00Z',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
  },
});

/// Was der Vertrag nicht zeigen kann: Fehler, Zeit und fremde Formen. Den
/// Ablauf prüft `test/server_contract/rally_server_contract.dart`.
void main() {
  late List<http.Request> calls;
  late RecordingDiagnosticSink sink;
  setUp(() {
    calls = <http.Request>[];
    sink = RecordingDiagnosticSink();
  });

  SupabaseRallyRounds rounds(
    FutureOr<http.Response> Function(http.Request request) onRpc, {
    Stream<bool>? signals,
    bool isSignedIn = true,
  }) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((http.Request request) async {
        calls.add(request);
        return onRpc(request);
      }),
    );
    if (isSignedIn) {
      unawaited(client.auth.setInitialSession(_session));
    }
    return SupabaseRallyRounds(
      client,
      languageCode: 'en',
      diagnostics: sink,
      signals: signals == null ? null : (_) => signals,
    );
  }

  Map<String, Object?> sent() =>
      jsonDecode(calls.last.body) as Map<String, Object?>;

  test('eine Aktion nennt Runde, Kennung, Sprache und Inhalt', () async {
    final RoundReply reply =
        await rounds(
          (http.Request r) => _json(r, <String, Object?>{
            'outcome': 'superseded',
            'by': 'mia',
            'round': _snapshot(),
          }),
        ).act(
          _round,
          const AnswerStation(
            2,
            attempt: 1,
            languageCode: 'de',
            answer: 'Löwe',
          ),
          'kennung',
        );

    expect(calls.single.url.pathSegments.last, 'rally_act');
    expect(sent(), <String, Object?>{
      'p_round': 'runde-1',
      'p_action': 'answer',
      'p_args': <String, Object?>{
        'station': 2,
        'attempt': 1,
        'language': 'de',
        'answer': 'Löwe',
      },
      'p_language': 'en',
      'p_operation': 'kennung',
    });
    expect((reply.outcome as Superseded).by, const MemberId('mia'));
    expect(reply.snapshot!.version, 3);
  });

  test('ein Stand kommt ganz an', () async {
    final RoundSnapshot round = (await rounds(
      (http.Request r) => _json(r, _snapshot()),
    ).current())!;

    expect(round.state, RoundState.finished);
    expect(round.closedBecause, RoundClosing.everyoneFinished);
    expect(round.endsAt, DateTime.utc(2026, 12, 23, 11));
    expect(round.members.single.name, 'Lea');
    expect(round.stations.single.state, StationState.secondTry);
    expect(round.stations.single.question!.choices.single.label, 'ein Baum');
    expect(round.stations.single.answers.single.isRight, isFalse);
    expect(round.ranking.single.points.speed, 50);
    expect(
      (round.reward! as RewardRefused).reason,
      RewardRefusal.tooFewStations,
    );
  });

  for (final (String? wire, SpeedRefusal? reason) in <(String?, SpeedRefusal?)>[
    ('not_finished', SpeedRefusal.notFinished),
    ('skipped', SpeedRefusal.skipped),
    ('too_many_reported', SpeedRefusal.tooManyReported),
    ('too_fast', SpeedRefusal.tooFast),
    (null, null),
    ('neuer_grund', null),
  ]) {
    test(
      'kein Zielbonus wegen „$wire“ liest sich als $reason (E-476)',
      () async {
        final Map<String, Object?> json = _snapshot();
        final Map<String, Object?> row =
            (json['ranking']! as List<Object?>).single! as Map<String, Object?>;
        final RoundSnapshot round = (await rounds(
          (http.Request r) => _json(r, <String, Object?>{
            ...json,
            'ranking': <Object?>[
              <String, Object?>{...row, 'speed_refused': wire},
            ],
          }),
        ).current())!;

        expect(round.ranking.single.speedRefused, reason);
      },
    );
  }

  test('ohne Anmeldung gibt es keine Runde, und niemand fragt', () async {
    expect(
      await rounds(
        (_) => throw StateError('gefragt'),
        isSignedIn: false,
      ).current(),
      isNull,
    );
    expect(calls, isEmpty);
  });

  test('Verabredungen kennt der Server noch nicht, gefragt wird er nicht '
      '(R19)', () async {
    final SupabaseRallyRounds server = rounds(
      (http.Request r) => _json(r, null),
    );

    expect(await server.appointments(), isEmpty);
    await expectLater(
      server.openPlanned(
        const PlannedRoundRequest(
          plan: PlanId('plan-1'),
          planVersion: 1,
          settings: RoundSettings(title: 'Geburtstag', teamCount: 2),
          name: 'Lea',
        ),
        'vorgang-1',
      ),
      throwsA(isA<RallySwitchedOff>()),
    );
    for (final RoundAction action in const <RoundAction>[
      EnterRound(),
      MoveMember(MemberId('mia'), null),
    ]) {
      await expectLater(
        server.act(_round, action, 'vorgang-2'),
        throwsA(isA<RallySwitchedOff>()),
      );
    }
    expect(calls, isEmpty);
  });

  group('T96: was die App nicht versteht, verlangt eine neue:', () {
    for (final (String what, Map<String, Object?> json)
        in <(String, Map<String, Object?>)>[
          ('ein neuer Zustand', <String, Object?>{'state': 'paused'}),
          ('ein fehlendes Feld', <String, Object?>{'version': null}),
          ('ein anderer Typ', <String, Object?>{'team_count': 'zwei'}),
          ('eine kaputte Zeit', <String, Object?>{'server_now': 'gleich'}),
          (
            'ein neuer Grund',
            <String, Object?>{
              'reward': <String, Object?>{'state': 'refused', 'reason': 'neu'},
            },
          ),
        ]) {
      test(what, () async {
        await expectLater(
          rounds(
            (http.Request r) =>
                _json(r, <String, Object?>{..._snapshot(), ...json}),
          ).current(),
          throwsA(isA<RallyUpdateRequired>()),
        );
      });
    }

    test('unbekannte Felder stören nicht', () async {
      expect(
        await rounds(
          (http.Request r) =>
              _json(r, <String, Object?>{..._snapshot(), 'neu': 1}),
        ).current(),
        isNotNull,
      );
    });
  });

  group('Fehler:', () {
    Future<Object?> failure(
      String code,
      String message, {
      String? detail,
      int status = 400,
    }) async {
      try {
        await rounds(
          (http.Request r) => _json(r, <String, Object?>{
            'code': code,
            'message': message,
            'details': detail,
          }, status: status),
        ).join(RoundCode('ABCDE'), 'Lea', 'kennung');
      } on RallyFailure catch (failure) {
        return failure;
      }
      return null;
    }

    for (final (String code, String message, Type type)
        in <(String, String, Type)>[
          ('P0002', 'round not found', RoundNotFound),
          ('P0002', 'no hint', HintNotAvailable),
          ('54000', 'round full', RoundFull),
          ('55000', 'round half over', RoundHalfOver),
          ('55000', 'round is over', RoundOver),
          ('55000', 'rally disabled', RallySwitchedOff),
          ('42501', 'removed from round', RemovedFromRound),
          ('42501', 'registered account required', AccountRequired),
          (
            '42501',
            'permission denied for function rally_join',
            AccountRequired,
          ),
          ('PGRST303', 'JWT expired', AccountRequired),
          ('42501', 'lead required', LeadRequired),
          ('22023', 'name not allowed', NameNotAllowed),
          ('22023', 'answer does not fit', AnswerDoesNotFit),
          ('22023', 'operation_id payload conflict', OperationConflict),
          ('22023', 'duration required', RoundRequestRejected),
          ('0A000', 'unknown action', RallyUpdateRequired),
          ('PGRST202', 'function not found', RallyUnavailable),
          ('40P01', 'deadlock detected', RallyUnavailable),
          ('54000', 'something else', RallyUnavailable),
        ]) {
      test('$code $message', () async {
        expect((await failure(code, message)).runtimeType, type);
      });
    }

    test('was dabeisteht, kommt mit', () async {
      expect(
        (await failure(
                  '54000',
                  'too many attempts',
                  detail: '2026-12-23T10:00:00.000Z',
                )
                as TooManyAttempts?)!
            .until,
        DateTime.utc(2026, 12, 23, 10),
      );
      expect(
        (await failure('55000', 'already in a round', detail: 'andere')
                as AlreadyInRound?)!
            .round,
        const RoundId('andere'),
      );
      expect(
        (await failure(
                  '22023',
                  'station not eligible',
                  detail: '["eins", "zwei"]',
                )
                as StationsNotEligible?)!
            .puzzleVersionIds,
        <String>['eins', 'zwei'],
      );
    });

    test('„nicht gefunden“ ist eine Antwort, kein Fehler (E-460)', () async {
      await expectLater(
        rounds(
          (http.Request r) => _json(r, <String, Object?>{'found': false}),
        ).join(RoundCode('ABCDE'), 'Lea', 'kennung'),
        throwsA(isA<RoundNotFound>()),
      );
    });

    test('ohne Netz bleibt offen, ob gebucht ist', () async {
      await expectLater(
        rounds((_) => throw const SocketException('weg')).current(),
        throwsA(isA<RallyOffline>()),
      );
      expect(sink.events, isEmpty, reason: 'kein Netz ist kein Fehler');
    });

    test('die Diagnose nennt Funktion und Code, nie den Namen', () async {
      await failure('22023', 'duration required');

      expect(sink.events.single.name, SupabaseRallyRounds.failedEvent);
      expect(sink.events.single.attributes, <String, String>{
        'function': 'rally_join',
        'code': '22023',
      });
    });
  });

  group('watch:', () {
    late StreamController<bool> line;
    late int version;
    late int status;
    Object? Function() answer = () => null;
    setUp(() {
      line = StreamController<bool>(sync: true);
      addTearDown(line.close);
      version = 1;
      status = 200;
      answer = () => _snapshot(version: version, running: true);
    });

    void watching(
      void Function(FakeAsync async, List<String> seen, void Function() stop)
      body,
    ) => fakeAsync((FakeAsync async) {
      final List<String> seen = <String>[];
      final StreamSubscription<RoundUpdate> watch =
          rounds((http.Request r) {
                final Object? json = answer();
                return _json(r, json, status: status);
              }, signals: line.stream)
              .watch(_round)
              .listen(
                (RoundUpdate u) =>
                    seen.add('${u.connection.name} ${u.snapshot?.version}'),
                onError: (Object e) => seen.add('${e.runtimeType}'),
                onDone: () => seen.add('fertig'),
              );
      async.flushMicrotasks();
      body(async, seen, () => unawaited(watch.cancel()));
      unawaited(watch.cancel());
      async.flushMicrotasks();
    });

    test('T94: ohne Leitung stimmt der Stand nach 15 Sekunden', () {
      watching((FakeAsync async, List<String> seen, _) {
        version = 2;
        async.elapse(const Duration(seconds: 14));
        expect(seen, <String>['connected 1']);

        async.elapse(const Duration(seconds: 1));
        expect(seen, <String>['connected 1', 'connected 2']);
      });
    });

    test('T94: kein Netz heißt offline, danach geht es von selbst weiter', () {
      watching((FakeAsync async, List<String> seen, _) {
        final Object? Function() works = answer;
        answer = () => throw const SocketException('weg');
        async.elapse(const Duration(seconds: 30));
        expect(seen, <String>['connected 1', 'offline 1']);

        answer = works;
        async.elapse(const Duration(seconds: 15));
        expect(seen.last, 'connected 1');
      });
    });

    test('T95: steht die Leitung, genügt ein Lebenszeichen je Minute', () {
      watching((FakeAsync async, List<String> seen, void Function() stop) {
        line.add(true);
        async.flushMicrotasks();
        final int before = calls.length;

        async.elapse(const Duration(minutes: 3));
        expect(calls.length - before, 3);
        expect(seen, <String>['connected 1'], reason: 'nichts Neues');

        stop();
        async.elapse(const Duration(minutes: 3));
        expect(calls.length - before, 3, reason: 'im Hintergrund keines');
      });
    });

    test('ein Signal liest sofort, viele zugleich lesen höchstens zweimal', () {
      watching((FakeAsync async, List<String> seen, _) {
        line.add(true);
        async.flushMicrotasks();
        final int before = calls.length;
        version = 5;
        for (int i = 0; i < 10; i++) {
          line.add(true);
        }
        async.flushMicrotasks();

        expect(seen.last, 'connected 5');
        expect(calls.length - before, 2);
      });
    });

    test('gegangen am anderen Handy: der Strom endet', () {
      watching((FakeAsync async, List<String> seen, _) {
        answer = () => null;
        line.add(true);
        async.flushMicrotasks();

        expect(seen, <String>['connected 1', 'fertig']);
      });
    });

    test('entfernt: der Grund kommt an, und danach fragt niemand mehr', () {
      watching((FakeAsync async, List<String> seen, _) {
        status = 403;
        answer = () => <String, Object?>{
          'code': '42501',
          'message': 'removed from round',
        };
        line.add(true);
        async.flushMicrotasks();
        final int asked = calls.length;
        async.elapse(const Duration(minutes: 5));

        expect(seen, <String>['connected 1', 'RemovedFromRound', 'fertig']);
        expect(calls.length, asked);
      });
    });

    test(
      'ausgeschaltet: der Grund kommt an, und niemand fragt mehr (E-497)',
      () {
        watching((FakeAsync async, List<String> seen, _) {
          status = 400;
          answer = () => <String, Object?>{
            'code': '55000',
            'message': 'rally disabled',
          };
          line.add(true);
          async.flushMicrotasks();
          final int asked = calls.length;
          async.elapse(const Duration(minutes: 5));

          expect(seen, <String>['connected 1', 'RallySwitchedOff', 'fertig']);
          expect(calls.length, asked);
        });
      },
    );

    test('nur gestört: der Strom bleibt und fragt weiter', () {
      watching((FakeAsync async, List<String> seen, _) {
        final Object? Function() works = answer;
        status = 503;
        answer = () => <String, Object?>{'code': '57P03', 'message': 'weg'};
        line.add(true);
        async.flushMicrotasks();
        expect(seen, <String>['connected 1', 'offline 1']);

        status = 200;
        answer = works;
        async.elapse(const Duration(seconds: 15));
        expect(seen.last, 'connected 1');
      });
    });
  });
}

http.Response _json(http.Request request, Object? body, {int status = 200}) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: <String, String>{'content-type': 'application/json'},
      request: request,
    );

Map<String, Object?> _snapshot({
  int version = 3,
  bool running = false,
}) => <String, Object?>{
  'id': 'runde-1',
  'version': version,
  'server_now': '2026-12-23T10:30:00+00:00',
  'state': running ? 'running' : 'finished',
  'code': running ? 'ABCDE' : null,
  'city_id': 'stadt',
  'start': <String, Object?>{'lat': 51.5, 'lng': 9},
  'limit_minutes': 60,
  'team_count': 2,
  'station_count': 6,
  'created_at': '2026-12-23T09:55:00+00:00',
  'started_at': '2026-12-23T10:00:00+00:00',
  'ends_at': '2026-12-23T11:00:00+00:00',
  'closed_at': running ? null : '2026-12-23T10:30:00+00:00',
  'closed_because': running ? null : 'everyone_finished',
  'members': <Object?>[
    <String, Object?>{
      'id': 'lea',
      'name': 'Lea',
      'team': 1,
      'is_lead': true,
      'is_me': true,
      'is_present': true,
      'last_seen_at': '2026-12-23T10:30:00+00:00',
    },
  ],
  'teams': <Object?>[
    <String, Object?>{'no': 1, 'done': 1, 'total': 6, 'points': 50},
  ],
  'stations': <Object?>[
    <String, Object?>{
      'no': 2,
      'fact_id': 7,
      'place': 'Markt',
      'lat': 51.5,
      'lng': 9.9,
      'state': 'second_try',
      'points': 0,
      'question': <String, Object?>{
        'text': 'Was steht hier?',
        'type': 'mcq',
        'choices': <Object?>[
          <String, Object?>{'id': 'b', 'label': 'ein Baum'},
        ],
        'has_hint': true,
        'hint': null,
      },
      'answers': <Object?>[
        <String, Object?>{
          'attempt': 1,
          'value': 'a',
          'by': 'lea',
          'is_right': false,
        },
      ],
      'explanation': null,
    },
  ],
  'ranking': <Object?>[
    <String, Object?>{
      'team': 1,
      'answers': 50,
      'speed': 50,
      'estimates': 0,
      'adjustment': 0,
      'speed_refused': null,
      'rank': 1,
    },
  ],
  'reward': <String, Object?>{'state': 'refused', 'reason': 'too_few_stations'},
};
