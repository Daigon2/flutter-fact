import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/editorial/data/key_value_story_work_store.dart';
import 'package:fact_app/features/editorial/data/supabase_editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `list_open_submissions`, `transition_submission` und
/// `approve_new_fact_submission` (P141).
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';
  const String operation = '99999999-9999-4999-8999-999999999999';

  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  http.Response error(http.Request request, String code, [String text = 'x']) =>
      reply(request, <String, Object?>{
        'code': code,
        'message': text,
      }, status: 400);

  Map<String, Object?> sent([int at = 0]) =>
      jsonDecode(calls[at].body) as Map<String, Object?>;

  Future<SupabaseEditorialRepository> repository(
    FutureOr<http.Response> Function(http.Request request) onRpc, {
    String? signedInAs = anna,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((http.Request request) async {
        if (request.url.path.contains('/auth/')) {
          return reply(request, <String, Object?>{
            'access_token': 'a.b.c',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': signedInAs,
              'aud': 'authenticated',
              'created_at': '2026-12-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        calls.add(request);
        return onRpc(request);
      }),
    );
    if (signedInAs != null) {
      await client.auth.signInWithPassword(email: 'a@b.test', password: 'x');
    }
    return SupabaseEditorialRepository(client, timeout: timeout);
  }

  Map<String, Object?> item({
    String id = 's1',
    Map<String, Object?> also = const <String, Object?>{},
  }) => <String, Object?>{
    'id': id,
    'version': 2,
    'submitted_at': '2026-12-21T09:00:00.123456+00:00',
    'target_fact_id': null,
    'is_mine': false,
    'texts': <Object?>[
      <String, Object?>{
        'language_code': 'de',
        'title': ' Die Uhr ',
        'body': 'Sie ging rückwärts.',
      },
    ],
    'sources': <Object?>[
      <String, Object?>{'position': 1, 'citation': 'Von Oma'},
      <String, Object?>{'position': 2, 'citation': 'Stadtführung'},
    ],
    'category_id': 'nat',
    'latitude': 51.5,
    'longitude': 10,
    'place_name': 'Lindengasse 4',
    'show_author_name': true,
    'author_name': 'mira_k',
    'city': <String, Object?>{
      'id': 'c1',
      'slug': 'goettingen',
      'name': 'Göttingen',
      'distance_m': 40,
      'within_reach': true,
    },
    'nearest_city': null,
    'nearest_stories': <Object?>[
      <String, Object?>{'fact_id': 7, 'title': 'Der Brunnen', 'distance_m': 12},
    ],
    'revises': <String, Object?>{
      'id': 's0',
      'title': 'Uhr',
      'reason': 'Welche Uhr?',
      'reviewed_at': '2026-12-20T09:00:00Z',
    },
    ...also,
  };

  Matcher fails(EditorialFailureKind kind) =>
      throwsA(isA<EditorialFailure>().having((f) => f.kind, 'kind', kind));

  group('Zugang', () {
    test('fragt nur nach der ältesten und nennt, wie viele warten', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'items': <Object?>[item()],
          'waiting': 7,
          'next_cursor': null,
        }),
      );
      final EditorialWaiting? waiting = await repo.waiting(anna);
      expect(waiting?.count, 7);
      expect(waiting?.oldest, DateTime.utc(2026, 12, 21, 9, 0, 0, 123, 456));
      expect(calls.single.url.path, endsWith('/rpc/list_open_submissions'));
      expect(sent()['p_limit'], 1);
    });

    test('ohne Rolle oder ohne die Funktion ist es kein Fehler', () async {
      for (final String code in <String>['42501', 'PGRST202', '42883']) {
        final SupabaseEditorialRepository repo = await repository(
          (r) => error(r, code),
        );
        expect(await repo.waiting(anna), isNull, reason: code);
      }
    });

    test('ohne Netz schon', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => throw http.ClientException('weg'),
      );
      await expectLater(
        repo.waiting(anna),
        fails(EditorialFailureKind.offline),
      );
    });
  });

  group('Lesen', () {
    test('eine Geschichte mit allem', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'items': <Object?>[item()],
          'waiting': 1,
          'next_cursor': null,
        }),
      );
      final OpenStory story = (await repo.openStories(anna)).single;
      expect(story.id, 's1');
      expect(story.version, 2);
      expect(story.original?.title, 'Die Uhr');
      expect(story.source, 'Von Oma; Stadtführung');
      expect(story.categoryId, 'geo', reason: 'Natur gehört zu Geografie');
      expect(story.submittedCategoryId, 'nat');
      expect(story.longitude, 10.0);
      expect(story.city?.isWithinReach, isTrue);
      expect(story.nearby.single.distanceMeters, 12);
      expect(story.earlier?.reason, 'Welche Uhr?');
      expect(story.authorName, 'mira_k');
    });

    test('was krumm ist, sperrt die Liste nicht', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'items': <Object?>[
            item(
              also: <String, Object?>{
                'texts': <Object?>['?', 5],
                'sources': <Object?>[],
                'category_id': 'gibtesnicht',
                'latitude': null,
                'city': null,
                'nearest_stories': <Object?>[],
                'revises': null,
                'place_name': null,
              },
            ),
            <String, Object?>{'id': 's9'},
            item(id: 's2'),
          ],
          'waiting': 3,
          'next_cursor': null,
        }),
      );
      final List<OpenStory> stories = await repo.openStories(anna);
      expect(stories.map((OpenStory s) => s.id), <String>['s1', 's2']);
      expect(stories.first.isReadable, isFalse);
      expect(stories.first.hasSourceRows, isFalse);
      expect(stories.first.categoryId, isNull);
    });

    test('alle Seiten, mit dem Zeiger so, wie er kam', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'items': <Object?>[item(id: 's${calls.length}')],
          'waiting': 2,
          'next_cursor': calls.length == 1
              ? <String, Object?>{
                  'submitted_at': '2026-12-21T09:00:00.123456+00:00',
                  'id': 's1',
                }
              : null,
        }),
      );
      expect(await repo.openStories(anna), hasLength(2));
      expect(
        sent(1)['p_after_submitted_at'],
        '2026-12-21T09:00:00.123456+00:00',
      );
      expect(sent(1)['p_after_id'], 's1');
    });

    test('ein Zeiger, der stehen bleibt, läuft nicht ewig', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'items': <Object?>[item()],
          'waiting': 9,
          'next_cursor': <String, Object?>{'submitted_at': 'x', 'id': 's1'},
        }),
      );
      expect(await repo.openStories(anna), hasLength(1));
      expect(calls, hasLength(2));
    });

    test('unlesbare Antwort', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <Object?>[]),
      );
      await expectLater(
        repo.openStories(anna),
        fails(EditorialFailureKind.unexpected),
      );
    });

    test('ein anderes Konto bekommt nichts', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, null),
      );
      await expectLater(
        repo.openStories(bert),
        fails(EditorialFailureKind.notAllowed),
      );
      expect(calls, isEmpty);
    });
  });

  group('Entscheiden', () {
    test('zurückgeben', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'submission_id': 's1', 'state': 'rejected'},
        }),
      );
      await repo.giveBack(
        anna,
        storyId: 's1',
        version: 2,
        note: ' Woher weißt du das? ',
        operation: operation,
      );
      expect(calls.single.url.path, endsWith('/rpc/transition_submission'));
      expect(sent(), <String, Object?>{
        'p_id': 's1',
        'p_action': 'reject',
        'p_note': 'Woher weißt du das?',
        'p_expected_version': 2,
        'p_operation': operation,
      });
    });

    const StoryApproval full = StoryApproval(
      storyId: 's1',
      version: 2,
      quality: 3,
      cityId: 'c1',
      categoryId: 'geo',
      addedSource: 'Stadtführung',
      fixes: <StoryTextFix>[
        StoryTextFix(languageCode: 'de', title: 'Uhr', place: 'Lindengasse 4'),
      ],
      translation: StoryTextFix(
        languageCode: 'en',
        title: 'The clock',
        body: 'It ran backwards.',
        source: 'Guided tour',
        place: 'Lindengasse 4',
      ),
    );

    test('freigeben mit allem, in den Feldern des Servers', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'submission_id': 's1', 'state': 'approved'},
        }),
      );
      await repo.approve(anna, full, operation: operation);
      expect(
        calls.single.url.path,
        endsWith('/rpc/approve_new_fact_submission'),
      );
      expect(sent(), <String, Object?>{
        'p_id': 's1',
        'p_expected_version': 2,
        'p_quality_score': 3,
        'p_translations': <Object?>[
          <String, Object?>{
            'language_code': 'en',
            'title': 'The clock',
            'body': 'It ran backwards.',
            'source_display': 'Guided tour',
            'place': 'Lindengasse 4',
          },
        ],
        'p_corrections': <String, Object?>{
          'city_id': 'c1',
          'category_id': 'geo',
          'sources': <Object?>[
            <String, Object?>{'position': 1, 'citation': 'Stadtführung'},
          ],
          'texts': <Object?>[
            <String, Object?>{
              'language_code': 'de',
              'title': 'Uhr',
              'place': 'Lindengasse 4',
            },
          ],
        },
        'p_reason': 'Freigegeben in der App',
        'p_operation': operation,
      });
    });

    test('ohne Änderungen steht nichts Leeres darin', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'state': 'approved'},
        }),
      );
      await repo.approve(
        anna,
        const StoryApproval(storyId: 's1', version: 2, quality: 2),
        operation: operation,
      );
      // Beide müssen genannt sein: sonst träfe PostgREST eine andere Fassung
      // der Funktion.
      expect(sent(), containsPair('p_translations', null));
      expect(sent(), containsPair('p_corrections', null));
    });

    test('jeder Fehler des Servers hat seine Bedeutung', () async {
      final Map<(String, String), EditorialFailureKind> kinds =
          <(String, String), EditorialFailureKind>{
            ('42501', 'editor role required'): EditorialFailureKind.notAllowed,
            ('42501', 'submission not accessible'): EditorialFailureKind.gone,
            ('40001', 'submission state/version conflict'):
                EditorialFailureKind.gone,
            ('22023', 'story is too far away from the city'):
                EditorialFailureKind.tooFar,
            ('22023', 'invalid typed text fields'):
                EditorialFailureKind.refused,
            ('0A000', 'not activated'): EditorialFailureKind.refused,
            ('23514', 'publication requires source'):
                EditorialFailureKind.incomplete,
            ('PGRST202', 'not found'): EditorialFailureKind.notAvailableYet,
            ('P0001', '?'): EditorialFailureKind.unexpected,
          };
      for (final MapEntry(key: (code, text), value: kind) in kinds.entries) {
        final SupabaseEditorialRepository repo = await repository(
          (r) => error(r, code, text),
        );
        await expectLater(
          repo.approve(anna, full, operation: operation),
          fails(kind),
          reason: '$code $text',
        );
      }
    });

    test('ohne Antwort ist es unklar, nicht gescheitert', () async {
      final SupabaseEditorialRepository repo = await repository(
        (r) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(
        repo.approve(anna, full, operation: operation),
        fails(EditorialFailureKind.offline),
      );
    });
  });

  group('Arbeit am Gerät', () {
    test('liegt je Konto, leer verschwindet der Schlüssel', () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final KeyValueStoryWorkStore works = KeyValueStoryWorkStore(store);
      await works.write(anna, <String, StoryWork>{
        's1': const StoryWork(
          storyId: 's1',
          version: 2,
          isTaken: true,
          translatedTitle: 'The clock',
        ),
      });
      expect(works.read(anna)['s1']?.translatedTitle, 'The clock');
      expect(works.read(bert), isEmpty);
      await works.write(anna, const <String, StoryWork>{});
      expect(
        store.readString(KeyValueStoryWorkStore.storageKeyFor(anna)),
        isNull,
      );
    });

    test('Unlesbares gilt als nichts', () {
      final KeyValueStoryWorkStore works = KeyValueStoryWorkStore(
        InMemoryKeyValueStore(<String, Object>{
          KeyValueStoryWorkStore.storageKeyFor(anna): '{kaputt',
          KeyValueStoryWorkStore.storageKeyFor(bert): '[{"id":1},"x"]',
        }),
      );
      expect(works.read(anna), isEmpty);
      expect(works.read(bert), isEmpty);
    });
  });
}
