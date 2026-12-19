import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/collection/data/repositories/supabase_collection_repository.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/capped_list_server.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `public.collect_fact`, ohne ein Byte im Netz.
void main() {
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  SupabaseCollectionRepository repository(
    http.Response Function(http.Request request) respond,
  ) {
    final client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseCollectionRepository(client);
  }

  http.Response reply(http.Request request, Object? body, {int status = 200}) {
    return http.Response(
      jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
      request: request,
    );
  }

  http.Response rejection(http.Request request, String code, String message) =>
      reply(request, <String, dynamic>{
        'code': code,
        'message': message,
        'details': null,
        'hint': null,
      }, status: 400);

  final CollectAttempt attempt = CollectAttempt(
    factId: 11,
    latitude: 51.533,
    longitude: 9.935,
    accuracyMeters: 12.5,
    measuredAtUtc: DateTime.utc(2026, 12, 15, 18, 0, 1),
    operationId: 'aaaaaaaa-0000-4000-8000-000000000001',
  );

  /// Die Antwort von `command_finish`, Migration `20261023124500`.
  Map<String, dynamic> receipt({bool rewarded = true}) => <String, dynamic>{
    'api_version': 1,
    'operation_id': 'aaaaaaaa-0000-4000-8000-000000000001',
    'server_time': '2026-12-15T18:00:02.5+00:00',
    'entity_version': 1,
    'data': <String, dynamic>{
      'fact_id': 11,
      'confirmed_at': '2026-12-15T18:00:02.1+00:00',
      'origin': 'online_discovery',
      'rewarded': rewarded,
      'already_claimed': !rewarded,
      'reward_rule_id': 'bbbbbbbb-0000-4000-8000-000000000002',
      'credited_coins': rewarded ? 50 : 0,
      'credited_xp': rewarded ? 10 : 0,
      'credited_score': rewarded ? 10 : 0,
      'coin_balance': 150,
      'xp': 30,
      'score': 30,
    },
  };

  test('ruft collect_fact mit genau den sechs Argumenten', () async {
    final repo = repository((request) => reply(request, receipt()));

    await repo.collect(attempt);

    final sent = requests.single;
    expect(sent.method, 'POST');
    expect(sent.url.path, endsWith('/rpc/collect_fact'));
    expect(jsonDecode(sent.body), <String, dynamic>{
      'p_fact_id': 11,
      'p_lat': 51.533,
      'p_lng': 9.935,
      'p_accuracy_m': 12.5,
      'p_measured_at': '2026-12-15T18:00:01.000Z',
      'p_operation': 'aaaaaaaa-0000-4000-8000-000000000001',
    });
  });

  test('bildet eine belohnte Antwort vollständig ab', () async {
    final repo = repository((request) => reply(request, receipt()));

    final CollectOutcome outcome = await repo.collect(attempt);

    expect(outcome.factId, 11);
    expect(outcome.rewarded, isTrue);
    expect(outcome.alreadyClaimed, isFalse);
    expect(outcome.creditedCoins, 50);
    expect(outcome.creditedXp, 10);
    expect(outcome.creditedScore, 10);
    expect(outcome.coinBalance, 150);
    expect(outcome.xp, 30);
    expect(outcome.score, 30);
    expect(outcome.confirmedAtUtc, DateTime.utc(2026, 12, 15, 18, 0, 2, 100));
    expect(outcome.confirmedAtUtc.isUtc, isTrue);
  });

  test('eine schon belohnte Sammlung schreibt nichts gut', () async {
    final repo = repository(
      (request) => reply(request, receipt(rewarded: false)),
    );

    final outcome = await repo.collect(attempt);

    expect(outcome.rewarded, isFalse);
    expect(outcome.alreadyClaimed, isTrue);
    expect(outcome.creditedCoins, 0);
  });

  test('eine Antwort ohne data wird ein Fehlschlag, kein Erfolg', () async {
    final repo = repository(
      (request) => reply(request, <String, dynamic>{'api_version': 1}),
    );

    // P69: der Server hat geantwortet, vielleicht sogar gebucht. Das ist
    // kein Netzfehler, und die App darf das nicht so nennen.
    await expectLater(
      repo.collect(attempt),
      throwsA(
        isA<CollectUnavailable>().having(
          (f) => f.reachedServer,
          'reachedServer',
          isTrue,
        ),
      ),
    );
  });

  group('Ablehnungen des Servers', () {
    final Map<String, Matcher> cases = <String, Matcher>{
      'outside 50 metre collection radius': isA<CollectOutOfRange>(),
      'GPS accuracy must be between 0 and 30 metres':
          isA<CollectGpsTooInaccurate>(),
      'GPS measurement exceeds 30s age or 5s future skew':
          isA<CollectMeasurementStale>(),
      'finite latitude/longitude required': isA<CollectInvalidPosition>(),
      'published located fact required': isA<CollectFactUnavailable>(),
      'live city required': isA<CollectFactUnavailable>(),
      'operation_id payload conflict': isA<CollectOperationConflict>(),
    };
    for (final MapEntry<String, Matcher> c in cases.entries) {
      test('22023 "${c.key}"', () async {
        final repo = repository(
          (request) => rejection(request, '22023', c.key),
        );
        await expectLater(repo.collect(attempt), throwsA(c.value));
      });
    }

    test('42501 heißt: ein Konto ist nötig', () async {
      final repo = repository(
        (request) => rejection(request, '42501', 'registered account required'),
      );
      await expectLater(
        repo.collect(attempt),
        throwsA(isA<CollectAccountRequired>()),
      );
    });

    test('ein unbekannter 22023 wird nicht geraten', () async {
      final repo = repository(
        (request) => rejection(request, '22023', 'something new'),
      );
      await expectLater(
        repo.collect(attempt),
        throwsA(
          isA<CollectUnavailable>().having((f) => f.code, 'code', '22023'),
        ),
      );
    });

    test('0A000 und Netzfehler werden CollectUnavailable', () async {
      final repo = repository(
        (request) => rejection(
          request,
          '0A000',
          'discover reward configuration unavailable',
        ),
      );
      await expectLater(
        repo.collect(attempt),
        throwsA(
          isA<CollectUnavailable>().having(
            (f) => f.reachedServer,
            'reachedServer',
            isTrue,
          ),
        ),
      );

      final offline = repository(
        (request) => throw const SocketException('kein Netz'),
      );
      await expectLater(
        offline.collect(attempt),
        throwsA(
          isA<CollectUnavailable>().having(
            (f) => f.reachedServer,
            'reachedServer',
            isFalse,
          ),
        ),
      );
    });
  });

  group('Abgleich (P09b)', () {
    test(
      'liest die Sammlung des Kontos in der Reihenfolge des Eintrags',
      () async {
        final ids = await repository(
          (r) => reply(r, <Object>[
            <String, Object>{
              'fact_id': 3,
              'first_recorded_at': '2026-12-16T11:00:00+00:00',
            },
            <String, Object>{
              'fact_id': 12,
              'first_recorded_at': '2026-12-16T10:00:00+00:00',
            },
          ]),
        ).collectedFactIds('11111111-1111-4111-8111-111111111111');

        expect(ids, <int>[12, 3]);
        final http.Request sent = requests.single;
        expect(sent.method, 'GET');
        expect(
          sent.url.path,
          endsWith('/${SupabaseCollectionRepository.collectedView}'),
        );
        expect(
          sent.url.queryParameters['user_id'],
          'eq.11111111-1111-4111-8111-111111111111',
        );
        expect(sent.url.queryParameters['order'], startsWith('fact_id.asc'));
      },
    );

    group('mehr Einträge, als der Server je Antwort liefert (E-139)', () {
      for (final int count in <int>[1000, 1001, 2500]) {
        test('$count Einträge kommen alle an, das Älteste zuerst', () async {
          final CappedListServer server = CappedListServer(
            listRows(count, timeColumn: 'first_recorded_at'),
          );
          final List<int> ids = await repository(
            server.call,
          ).collectedFactIds('u');
          expect(ids, <int>[for (int id = count; id >= 1; id--) id]);
        });
      }

      test('ein Löschen zwischen zwei Seiten kostet keinen anderen', () async {
        final CappedListServer server = CappedListServer(
          listRows(1500, timeColumn: 'first_recorded_at'),
        );
        server.afterReply = () => server.rows.removeWhere(
          (Map<String, Object?> row) => (row['fact_id']! as int) <= 5,
        );
        final List<int> ids = await repository(
          server.call,
        ).collectedFactIds('u');
        expect(
          ids.toSet(),
          containsAll(<int>[for (int i = 6; i <= 1500; i++) i]),
        );
      });

      test('gleiche Zeit ordnet nach der Kennung, Bruchteile zählen', () async {
        final CappedListServer server = CappedListServer(<Map<String, Object?>>[
          <String, Object?>{
            'fact_id': 1,
            'first_recorded_at': '2026-12-16T10:00:00.5+00:00',
          },
          <String, Object?>{
            'fact_id': 2,
            'first_recorded_at': '2026-12-16T10:00:00+00:00',
          },
          <String, Object?>{
            'fact_id': 3,
            'first_recorded_at': '2026-12-16T10:00:00+00:00',
          },
        ]);
        expect(await repository(server.call).collectedFactIds('u'), <int>[
          2,
          3,
          1,
        ]);
      });
    });

    test(
      'eine unlesbare Kennung wird ein Fehler, nicht übersprungen',
      () async {
        await expectLater(
          repository(
            (r) => reply(r, <Object>[
              <String, Object>{'fact_id': 'elf'},
            ]),
          ).collectedFactIds('u'),
          throwsA(isA<CollectUnavailable>()),
        );
      },
    );

    test('trägt offline Gesammeltes mit beiden Argumenten nach', () async {
      await repository(
        (r) => reply(r, <String, Object?>{'data': <String, Object>{}}),
      ).recordOffline(
        factId: 11,
        operationId: 'aaaaaaaa-0000-4000-8000-000000000002',
      );

      final http.Request sent = requests.single;
      expect(
        sent.url.path,
        endsWith('/rpc/${SupabaseCollectionRepository.recordOfflineFunction}'),
      );
      expect(jsonDecode(sent.body), <String, Object>{
        'p_fact_id': 11,
        'p_operation': 'aaaaaaaa-0000-4000-8000-000000000002',
      });
    });

    test(
      'ein nicht mehr veröffentlichter Fakt wird CollectFactUnavailable',
      () async {
        await expectLater(
          repository(
            (r) => rejection(r, '22023', 'published fact required'),
          ).recordOffline(factId: 11, operationId: 'x'),
          throwsA(isA<CollectFactUnavailable>()),
        );
      },
    );

    test('ohne Netz wird CollectUnavailable', () async {
      await expectLater(
        repository(
          (r) => throw const SocketException('offline'),
        ).recordOffline(factId: 11, operationId: 'x'),
        throwsA(isA<CollectUnavailable>()),
      );
    });
  });

  test('jede Meldung, auf die der Adapter hört, steht so in der Migration', () {
    // Der Adapter unterscheidet 22023-Fälle über den Meldungstext. Ändert
    // Dairen einen Text, fiele der Fall still in CollectUnavailable. Dieser
    // Test liest die Texte aus den Migrationen und macht das sichtbar.
    final String sql = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.sql'))
        .map((f) => f.readAsStringSync())
        .join('\n');
    for (final String message
        in SupabaseCollectionRepository.messageFailures.keys) {
      expect(sql, contains("message='$message'"), reason: message);
    }
  });
}
