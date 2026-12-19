import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_guest_store.dart';
import 'package:fact_app/features/daily/data/supabase_daily_repository.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef _Respond = FutureOr<(int, Object?)> Function();

/// Der Adapter auf `get_daily_feed`, `submit_daily_action` und
/// `reveal_daily_guess`, ohne ein Byte im Netz.
void main() {
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  SupabaseDailyRepository repository(_Respond respond) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        final (int status, Object? body) = await respond();
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseDailyRepository(
      client,
      timeout: const Duration(milliseconds: 200),
    );
  }

  Map<String, Object?> error(String code, String message) => <String, Object?>{
    'code': code,
    'message': message,
    'details': null,
    'hint': null,
  };

  final Map<String, Object?> question = <String, Object?>{
    'story_id': 's1',
    'version_id': 'v1',
    'format': 'city',
    'teaser': 'Wo?',
    'question': 'Welche Stadt?',
    'options': <Object?>[
      <String, Object?>{'id': 'c1', 'label': 'München'},
      <String, Object?>{'id': 'c2', 'label': 'Göttingen'},
    ],
    'unit': null,
    'minimum': null,
    'maximum': null,
    'step': null,
    'city_id': null,
  };
  final Map<String, Object?> reveal = <String, Object?>{
    'title': 'Titel',
    'body': 'Text',
    'source': 'Quelle',
    'answer_label': null,
    'correct_choice_id': 'c2',
    'expected_number': null,
    'city_id': 'stadt',
    'fact_id': null,
  };
  final Map<String, Object?> history = <String, Object?>{
    'story_id': 's1',
    'version_id': 'v1',
    'action': 'answer',
    'choice_id': 'c1',
    'number_value': null,
    'correct': false,
    'near': false,
    'server_day': '2026-12-17',
  };

  test(
    'der Feed: heute, die nächsten, unbekannte Arten fallen weg, Verlauf',
    () async {
      final DailyFeed feed = await repository(
        () => (
          200,
          <String, Object?>{
            'server_day': '2026-12-17',
            'timezone': 'Europe/Berlin',
            'today': <String, Object?>{
              'question': question,
              'completed_story': true,
              'history': history,
              'reveal': reveal,
            },
            'next': <Object?>[
              question,
              <String, Object?>{...question, 'format': 'neu'},
            ],
            'answered': <Object?>[
              <String, Object?>{...history, 'city_id': 'stadt'},
            ],
          },
        ),
      ).feed(languageCode: 'en', exclude: <String>{'x'});
      expect(feed.serverDay, DateTime.utc(2026, 12, 17));
      expect(feed.today!.record!.choiceId, 'c1');
      expect(feed.today!.record!.cityId, 'stadt');
      expect(feed.today!.reveal!.correctChoiceId, 'c2');
      expect(feed.next, hasLength(1));
      expect(feed.next.single.choices.last.label, 'Göttingen');
      expect(feed.answered!.single.cityId, 'stadt');
      final Map<String, Object?> sent =
          jsonDecode(requests.single.body) as Map<String, Object?>;
      expect(sent['p_language'], 'en');
      expect(sent['p_exclude'], <Object?>['x']);
      expect(requests.single.url.path, endsWith('/rpc/get_daily_feed'));
    },
  );

  test('ein Gast hat keinen Verlauf auf dem Server', () async {
    final DailyFeed feed = await repository(
      () => (
        200,
        <String, Object?>{
          'server_day': '2026-12-17',
          'today': null,
          'next': <Object?>[],
          'answered': null,
        },
      ),
    ).feed(languageCode: 'de');
    expect(feed.today, isNull);
    expect(feed.answered, isNull);
  });

  test(
    'der Leseverlauf eines Kontos kommt aus get_daily_history (P63)',
    () async {
      final List<DailyEntry> read = await repository(
        () => (
          200,
          <Object?>[
            <String, Object?>{
              'history': history,
              'question': question,
              'reveal': reveal,
            },
            // Eine unbekannte Art fällt weg, statt den Verlauf zu sperren.
            <String, Object?>{
              'history': history,
              'question': <String, Object?>{...question, 'format': 'neu'},
              'reveal': reveal,
            },
          ],
        ),
      ).history(languageCode: 'en');
      expect(read, hasLength(1));
      expect(read.single.reveal!.title, 'Titel');
      expect(read.single.reveal!.cityId, 'stadt');
      expect(read.single.record!.cityId, 'stadt');
      final Map<String, Object?> sent =
          jsonDecode(requests.single.body) as Map<String, Object?>;
      expect(sent['p_language'], 'en');
      // Das Höchste, was die Funktion annimmt (`between 1 and 100`).
      expect(sent['p_limit'], 100);
      expect(requests.single.url.path, endsWith('/rpc/get_daily_history'));
    },
  );

  test('ein Gast bekommt vom Leseverlauf den falschen Weg zu hören', () async {
    await expectLater(
      repository(
        () => (401, error('42501', 'registered account required')),
      ).history(languageCode: 'de'),
      throwsA(isA<DailyWrongIdentity>()),
    );
  });

  test('Abgabe eines Kontos schickt Kennung und Zeitpunkt', () async {
    final DailyOutcome outcome =
        await repository(
          () => (
            200,
            <String, Object?>{
              'data': <String, Object?>{
                'history': history,
                'reveal': <String, Object?>{'de': reveal, 'en': reveal},
              },
            },
          ),
        ).submit(
          versionId: 'v1',
          action: DailyAction.answer,
          operationId: 'op-1',
          choiceId: 'c1',
          recordedAt: DateTime.utc(2026, 12, 17, 9, 30),
        );
    expect(outcome.record.correct, isFalse);
    expect(outcome.reveals['de']!.title, 'Titel');
    final Map<String, Object?> sent =
        jsonDecode(requests.single.body) as Map<String, Object?>;
    expect(sent['p_operation'], 'op-1');
    expect(sent['p_client_recorded_at'], '2026-12-17T09:30:00.000Z');
    expect(sent['p_action'], 'answer');
  });

  test('die Zone des Kontos geht mit Fassung und Kennung hoch (P64)', () async {
    final int version =
        await repository(
          () => (
            200,
            <String, Object?>{
              'api_version': 1,
              'entity_version': 3,
              'data': <String, Object?>{
                'timezone': 'America/New_York',
                'server_day': '2026-12-17',
              },
            },
          ),
        ).setTimezone(
          zone: 'America/New_York',
          expectedVersion: 2,
          operationId: 'op-z',
        );
    expect(version, 3);
    expect(requests.single.url.path, endsWith('/rpc/set_daily_timezone'));
    expect(jsonDecode(requests.single.body), <String, Object?>{
      'p_zone': 'America/New_York',
      'p_expected_version': 2,
      'p_operation': 'op-z',
    });
  });

  test('eine andere Fassung beim Server ist ein Konflikt', () async {
    await expectLater(
      repository(
        () => (409, error('40001', 'Daily timezone version conflict')),
      ).setTimezone(zone: 'Asia/Tokyo', expectedVersion: 0, operationId: 'o'),
      throwsA(isA<DailyVersionConflict>()),
    );
  });

  test('der Feed nennt die Zone des Servers, die Auflösung den Fakt', () async {
    final DailyFeed feed = await repository(
      () => (
        200,
        <String, Object?>{
          'server_day': '2026-12-17',
          'timezone': 'Europe/Berlin',
          'today': null,
          'next': <Object?>[],
          'answered': null,
        },
      ),
    ).feed(languageCode: 'de');
    expect(feed.timezone, 'Europe/Berlin');

    final DailyOutcome outcome = await repository(
      () => (
        200,
        <String, Object?>{
          'history': history,
          'reveal': <String, Object?>{
            'de': <String, Object?>{...reveal, 'fact_id': 42},
          },
        },
      ),
    ).guess(versionId: 'v1', action: DailyAction.read);
    expect(outcome.reveals['de']!.factId, 42);
  });

  test('ein Gast rät über reveal_daily_guess', () async {
    final DailyOutcome outcome = await repository(
      () => (
        200,
        <String, Object?>{
          'history': history,
          'reveal': <String, Object?>{'de': reveal, 'en': reveal},
        },
      ),
    ).guess(versionId: 'v1', action: DailyAction.answer, choiceId: 'c1');
    expect(requests.single.url.path, endsWith('/rpc/reveal_daily_guess'));
    expect(outcome.record.cityId, 'stadt');
  });

  group('Fehler', () {
    Future<Object?> failure(int status, Object? body) async {
      try {
        await repository(
          () => (status, body),
        ).guess(versionId: 'v1', action: DailyAction.read);
      } on DailyFailure catch (failure) {
        return failure;
      }
      return null;
    }

    test('nicht erschienen', () async {
      expect(
        await failure(400, error('22023', 'Daily not issued')),
        isA<DailyStoryGone>(),
      );
    });
    test('unbrauchbare Eingabe', () async {
      expect(
        await failure(400, error('22023', 'valid Daily choice required')),
        isA<DailyInputRejected>(),
      );
    });
    test('falscher Weg', () async {
      expect(
        await failure(403, error('42501', 'guests only')),
        isA<DailyWrongIdentity>(),
      );
    });
    test('unlesbar und unbekannt heißen: offen', () async {
      expect(
        await failure(200, <String, Object?>{'x': 1}),
        isA<DailyUnavailable>(),
      );
      expect(
        await failure(500, error('XX000', 'boom')),
        isA<DailyUnavailable>(),
      );
    });
  });

  test('der Gast-Speicher behält Kennung und Zeitpunkt genau', () async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    final KeyValueDailyGuestStore guest = KeyValueDailyGuestStore(store);
    final DailyRecord record = DailyRecord(
      storyId: 's1',
      versionId: 'v1',
      action: DailyAction.answer,
      day: DateTime.utc(2026, 12, 17),
      number: 4711,
      correct: true,
      operationId: 'op-1',
      recordedAt: DateTime.utc(2026, 12, 17, 9, 30, 1, 2, 3),
    );
    await guest.replace(<DailyRecord>[record]);
    final DailyRecord back = KeyValueDailyGuestStore(store).read().single;
    expect(back.operationId, 'op-1');
    expect(back.recordedAt, record.recordedAt);
    expect(back.number, 4711);
    expect(back.day, record.day);
    await guest.replace(const <DailyRecord>[]);
    expect(store.readString(KeyValueDailyGuestStore.storageKey), isNull);
  });

  test('ein kaputter Speicher sperrt nichts', () async {
    final InMemoryKeyValueStore store = InMemoryKeyValueStore();
    await store.writeString(KeyValueDailyGuestStore.storageKey, '{kaputt');
    expect(KeyValueDailyGuestStore(store).read(), isEmpty);
  });
}
