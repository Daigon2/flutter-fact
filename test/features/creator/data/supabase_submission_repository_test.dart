import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fact_app/features/creator/data/supabase_submission_repository.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `save_submission`, `transition_submission`,
/// `list_my_submissions` und `get_my_submission` (P66).
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';
  const String sub = '33333333-3333-4333-8333-333333333333';
  const String sub2 = '44444444-4444-4444-8444-444444444444';

  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  Map<String, Object?> receipt(String state, int version) => <String, Object?>{
    'api_version': 1,
    'operation_id': 'op',
    'server_time': '2026-12-19T10:00:00Z',
    'entity_version': version,
    'data': <String, Object?>{'submission_id': sub, 'state': state},
  };

  Map<String, Object?> body(http.Request request) =>
      jsonDecode(request.body) as Map<String, Object?>;

  Future<SupabaseSubmissionRepository> repository({
    String? signedInAs = anna,
    http.Response Function(http.Request request)? onRpc,
    bool switchAccount = false,
    bool hangs = false,
  }) async {
    String? user = signedInAs;
    late SupabaseClient client;
    client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return reply(request, <String, Object?>{
            'access_token': 'token-$user',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': user,
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        calls.add(request);
        if (switchAccount && user != bert) {
          user = bert;
          await client.auth.signInWithPassword(email: 'b@b.de', password: 'x');
        }
        if (hangs) {
          return Completer<http.Response>().future;
        }
        return onRpc?.call(request) ?? reply(request, receipt('draft', 1));
      }),
    );
    addTearDown(client.dispose);
    if (signedInAs != null) {
      await client.auth.signInWithPassword(email: 'a@b.de', password: 'x');
    }
    return hangs
        ? SupabaseSubmissionRepository(
            client,
            timeout: const Duration(milliseconds: 1),
          )
        : SupabaseSubmissionRepository(client);
  }

  test('ein Server, der nie antwortet, hält niemanden fest', () async {
    final SupabaseSubmissionRepository server = await repository(hangs: true);
    final Matcher unavailable = throwsA(
      isA<SubmissionFailure>().having(
        (SubmissionFailure f) => f.kind,
        'kind',
        SubmissionFailureKind.unavailable,
      ),
    );
    await expectLater(
      server.submit(
        anna,
        submissionId: sub,
        expectedVersion: 1,
        operation: 'op-1',
      ),
      unavailable,
    );
    await expectLater(server.mine(anna), unavailable);
  });

  group('speichern', () {
    test('legt an mit p_id null, Stand 0 und der Kennung', () async {
      final SubmissionReceipt done = await (await repository()).save(
        anna,
        submissionId: null,
        expectedVersion: 0,
        payload: '{"category_id": "hist"}',
        operation: 'op-1',
      );
      expect(calls.single.url.path, endsWith('/rpc/save_submission'));
      expect(body(calls.single), <String, Object?>{
        'p_id': null,
        'p_target': null,
        'p_base_version': null,
        'p_payload': <String, Object?>{'category_id': 'hist'},
        'p_expected_version': 0,
        'p_operation': 'op-1',
      });
      expect(done.submissionId, sub);
      expect(done.state, SubmissionState.draft);
      expect(done.version, 1);
    });

    test('Fehlercodes des Servers', () async {
      Future<SubmissionFailureKind> kindFor(String code) async {
        try {
          await (await repository(
            onRpc: (r) => reply(r, <String, Object?>{
              'code': code,
              'message': 'm',
            }, status: 400),
          )).save(
            anna,
            submissionId: null,
            expectedVersion: 0,
            payload: '{}',
            operation: 'o',
          );
        } on SubmissionFailure catch (failure) {
          return failure.kind;
        }
        fail('kein Fehler');
      }

      expect(await kindFor('42501'), SubmissionFailureKind.account);
      expect(await kindFor('22023'), SubmissionFailureKind.invalid);
      expect(await kindFor('40001'), SubmissionFailureKind.conflict);
      expect(await kindFor('XX000'), SubmissionFailureKind.unavailable);
      // P121: Mindestlänge und Tageslimit.
      expect(await kindFor('23514'), SubmissionFailureKind.tooShort);
      expect(await kindFor('54000'), SubmissionFailureKind.limitReached);
    });

    test('ohne Konto, mit anderem Konto: keine Anfrage', () async {
      for (final SupabaseSubmissionRepository repo
          in <SupabaseSubmissionRepository>[
            await repository(signedInAs: null),
            await repository(),
          ]) {
        await expectLater(
          repo.save(
            bert,
            submissionId: null,
            expectedVersion: 0,
            payload: '{}',
            operation: 'o',
          ),
          throwsA(
            isA<SubmissionFailure>().having(
              (f) => f.kind,
              'kind',
              SubmissionFailureKind.account,
            ),
          ),
        );
      }
      expect(calls, isEmpty);
    });

    test('eine Antwort nach dem Kontowechsel wird verworfen', () async {
      await expectLater(
        (await repository(switchAccount: true)).save(
          anna,
          submissionId: null,
          expectedVersion: 0,
          payload: '{}',
          operation: 'o',
        ),
        throwsA(isA<SubmissionFailure>()),
      );
    });
  });

  test('einreichen schickt submit mit Stand und Kennung', () async {
    final SubmissionReceipt done = await (await repository(
      onRpc: (r) => reply(r, receipt('submitted', 2)),
    )).submit(anna, submissionId: sub, expectedVersion: 1, operation: 'op-2');
    expect(calls.single.url.path, endsWith('/rpc/transition_submission'));
    expect(body(calls.single), <String, Object?>{
      'p_id': sub,
      'p_action': 'submit',
      'p_note': null,
      'p_expected_version': 1,
      'p_operation': 'op-2',
    });
    expect(done.state, SubmissionState.submitted);
    expect(done.version, 2);
  });

  test('liest die eigene Liste und je Eintrag Titel und Begründung', () async {
    final List<MySubmission> mine = await (await repository(
      onRpc: (r) {
        if (r.url.path.endsWith('/rpc/list_my_submissions')) {
          return reply(r, <String, Object?>{
            'items': <Object?>[
              <String, Object?>{
                'id': sub2,
                'state': 'rejected',
                'version': 3,
                'created_at': '2026-12-19T10:00:00+00:00',
                'updated_at': '2026-12-19T11:00:00+00:00',
                'target_fact_id': null,
                'reviewed_at': '2026-12-19T11:00:00+00:00',
              },
              <String, Object?>{
                'id': sub,
                'state': 'submitted',
                'version': 2,
                'created_at': '2026-12-18T10:00:00+00:00',
                'updated_at': '2026-12-18T10:00:00+00:00',
                'target_fact_id': null,
                'reviewed_at': null,
              },
            ],
            'next_cursor': null,
          });
        }
        final String id = body(r)['p_id']! as String;
        return reply(r, <String, Object?>{
          'id': id,
          'state': id == sub2 ? 'rejected' : 'submitted',
          'draft_payload': <String, Object?>{
            'texts': <Object?>[
              <String, Object?>{'language_code': 'de', 'title': 'Titel $id'},
            ],
          },
          'review_note': id == sub2 ? 'Ohne Beleg' : null,
        });
      },
    )).mine(anna);
    expect(body(calls.first), <String, Object?>{'p_limit': 50});
    // Der alte Server: alles wie bisher, aber nichts zum Öffnen.
    expect(mine.any((MySubmission s) => s.isReadable), isFalse);
    expect(calls.skip(1).map((r) => r.url.path.split('/').last).toSet(), {
      'get_my_submission',
    });
    expect(mine.map((s) => s.id), <String>[sub2, sub]);
    expect(mine.first.state, SubmissionState.rejected);
    expect(mine.first.title, 'Titel $sub2');
    expect(mine.first.reviewNote, 'Ohne Beleg');
    expect(mine.last.reviewNote, isNull);
    expect(mine.last.createdAt, DateTime.utc(2026, 12, 18, 10));
  });

  group('mit den neuen Feldern (P108)', () {
    Map<String, Object?> row(
      String id,
      String state, {
      Object? latitude = 48.1,
      Object? longitude = 11.5,
      String? note,
    }) => <String, Object?>{
      'id': id,
      'state': state,
      'version': 2,
      'created_at': '2026-12-18T10:00:00+00:00',
      'title': 'Klavier',
      'category_id': 'myth',
      'latitude': latitude,
      'longitude': longitude,
      'review_note': note,
    };
    http.Response list(http.Request r, List<Object?> items) =>
        reply(r, <String, Object?>{'items': items, 'next_cursor': null});

    test('steht alles in der Liste, fragt niemand einzeln nach', () async {
      final List<MySubmission> mine = await (await repository(
        onRpc: (r) => list(r, <Object?>[
          row(sub, 'submitted'),
          row(sub2, 'rejected', latitude: null, note: ' Wann war das? '),
        ]),
      )).mine(anna);
      expect(calls, hasLength(1));
      expect(mine.first.isReadable, isTrue);
      expect(mine.first.title, 'Klavier');
      expect(mine.first.categoryId, 'myth');
      expect(
        mine.first.place,
        const StoryPlace(latitude: 48.1, longitude: 11.5),
      );
      expect(mine.last.place, isNull);
      expect(mine.last.isReadable, isTrue);
      expect(mine.last.reviewNote, 'Wann war das?');
    });

    /// 120 Geschichten, neueste zuerst, mit dem Zeiger des Servers. Auf der
    /// letzten Seite steht eine erschienene und eine in Prüfung.
    http.Response paged(http.Request r) {
      final Object? before = body(r)['p_before_id'];
      final int from = before == null ? 0 : int.parse(before as String) + 1;
      final int to = min(from + 50, 120);
      String at(int i) =>
          '2026-12-18T10:00:00.${(999000 - i).toString().padLeft(6, '0')}+00:00';
      expect(
        body(r)['p_before_created_at'],
        before == null ? isNull : at(from - 1),
      );
      return reply(r, <String, Object?>{
        'items': <Object?>[
          for (int i = from; i < to; i++)
            <String, Object?>{
              ...row('$i', i == 119 ? 'submitted' : 'approved'),
              'created_at': at(i),
            },
        ],
        'next_cursor': to - from < 50
            ? null
            : <String, Object?>{'created_at': at(to - 1), 'id': '${to - 1}'},
      });
    }

    test('mehr als eine Seite: auch die ältesten kommen, für Liste und '
        'Karte', () async {
      final List<MySubmission> mine = await (await repository(
        onRpc: paged,
      )).mine(anna);
      expect(mine.map((MySubmission s) => s.id), <String>[
        for (int i = 0; i < 120; i++) '$i',
      ]);
      expect(calls, hasLength(3));
      calls.clear();
      final List<MySubmission> waiting = await (await repository(
        onRpc: paged,
      )).waiting(anna);
      expect(waiting.single.id, '119');
    });

    test('ein Zeiger, der nicht weiterführt, endet nicht in einer '
        'Schleife', () async {
      final List<MySubmission> mine = await (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'items': <Object?>[row(sub, 'approved')],
          'next_cursor': <String, Object?>{'created_at': 'x', 'id': sub},
        }),
      )).mine(anna);
      expect(mine, hasLength(1));
      expect(calls, hasLength(2));
    });

    test('für die Karte: nur eingereicht und nur mit ganzem Ort', () async {
      final List<MySubmission> waiting = await (await repository(
        onRpc: (r) => list(r, <Object?>[
          row(sub, 'submitted'),
          row('a', 'submitted', longitude: null),
          row('b', 'submitted', latitude: 95),
          row('c', 'approved'),
          row('d', 'rejected'),
          row('e', 'draft'),
        ]),
      )).waiting(anna);
      expect(waiting.map((MySubmission s) => s.id), <String>[sub]);
    });

    test('die neue Fassung steht an der alten; was unlesbar ist oder fehlt, '
        'heißt keine', () async {
      Map<String, Object?> returned(String id, Object? by) => <String, Object?>{
        ...row(id, 'rejected'),
        'revised_by': by,
      };
      final List<MySubmission> mine = await (await repository(
        onRpc: (r) => list(r, <Object?>[
          returned('a', <String, Object?>{'id': sub, 'state': 'submitted'}),
          returned('b', null),
          returned('c', 'x'),
          returned('d', <String, Object?>{'id': sub, 'state': 'neu'}),
          row('e', 'rejected'),
        ]),
      )).mine(anna);
      expect(mine.first.revisedBy, (id: sub, state: SubmissionState.submitted));
      expect(mine.first.canRevise, isFalse);
      for (final MySubmission story in mine.skip(1)) {
        expect(story.revisedBy, isNull, reason: story.id);
        expect(story.canRevise, isTrue, reason: story.id);
      }
    });

    test('kennt der Server die Felder nicht, bleibt die Karte leer, ohne '
        'einzeln nachzufragen', () async {
      final List<MySubmission> waiting = await (await repository(
        onRpc: (r) => list(r, <Object?>[
          <String, Object?>{
            'id': sub,
            'state': 'submitted',
            'created_at': '2026-12-18T10:00:00+00:00',
          },
        ]),
      )).waiting(anna);
      expect(waiting, isEmpty);
      expect(calls, hasLength(1));
    });
  });

  test('„Natur“ von früher kommt als „Geografie & Natur“ an', () async {
    final Map<String, Object?> payload = <String, Object?>{
      'category_id': 'nat',
      'texts': <Object?>[
        <String, Object?>{'language_code': 'de', 'title': 'A', 'body': 'B'},
      ],
    };
    final SupabaseSubmissionRepository server = await repository(
      onRpc: (r) => r.url.path.endsWith('/list_my_submissions')
          ? reply(r, <String, Object?>{
              'items': <Object?>[
                // Mit den Feldern aus P108 und einmal ohne: dann liest die App
                // die Geschichte einzeln nach.
                <String, Object?>{
                  'id': sub,
                  'state': 'submitted',
                  'version': 2,
                  'created_at': '2026-12-18T10:00:00+00:00',
                  'title': 'A',
                  'category_id': 'nat',
                  'latitude': 48.1,
                  'longitude': 11.5,
                  'review_note': null,
                },
                <String, Object?>{
                  'id': sub2,
                  'state': 'rejected',
                  'version': 2,
                  'created_at': '2026-12-18T10:00:00+00:00',
                },
              ],
              'next_cursor': null,
            })
          : reply(r, <String, Object?>{
              'id': sub2,
              'state': 'rejected',
              'draft_payload': payload,
            }),
    );
    expect(
      (await server.mine(anna)).map((MySubmission s) => s.categoryId),
      <String>['geo', 'geo'],
    );
    expect((await server.story(anna, sub2)).categoryId, 'geo');
  });

  group('eine Geschichte lesen', () {
    test('mit allem, was eingereicht wurde', () async {
      final MyStory story = await (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'id': sub,
          'state': 'rejected',
          'review_note': 'Wann war das?',
          'draft_payload': <String, Object?>{
            'city_id': 'muc',
            'category_id': 'myth',
            'latitude': 48.1,
            'longitude': 11.5,
            'texts': <Object?>[
              <String, Object?>{
                'language_code': 'en',
                'title': 'Piano',
                'body': 'It stood here.',
              },
            ],
            'sources': <Object?>[
              <String, Object?>{'position': 1, 'citation': 'Oma'},
              <String, Object?>{'position': 2, 'citation': 'Buch'},
            ],
          },
        }),
      )).story(anna, sub);
      expect(calls.single.url.path, endsWith('/rpc/get_my_submission'));
      expect(body(calls.single), <String, Object?>{'p_id': sub});
      expect(story.id, sub);
      expect(story.state, SubmissionState.rejected);
      expect(story.title, 'Piano');
      expect(story.body, 'It stood here.');
      expect(story.languageCode, 'en');
      expect(story.categoryId, 'myth');
      expect(story.source, 'Oma, Buch');
      expect(story.place, const StoryPlace(latitude: 48.1, longitude: 11.5));
      expect(story.reviewNote, 'Wann war das?');
    });

    test('der Name der Stelle überlebt das Überarbeiten (P121)', () async {
      final MyStory story = await (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'id': sub,
          'state': 'rejected',
          'review_note': 'Wann war das?',
          'draft_payload': <String, Object?>{
            'latitude': 48.1,
            'longitude': 11.5,
            'place_name': 'Klenzestraße',
            'texts': <Object?>[
              <String, Object?>{'title': 'T', 'body': 'B'},
            ],
          },
        }),
      )).story(anna, sub);
      expect(story.place?.name, 'Klenzestraße');
      expect(
        StoryDraft.revising(
          story,
        ).payload(languageCode: 'de', canNamePlace: true)['place_name'],
        'Klenzestraße',
      );
    });

    test('ein Entwurf bringt mit, was zum Weiterschreiben nötig ist', () async {
      Map<String, Object?> detail(String state) => <String, Object?>{
        'id': sub,
        'state': state,
        'version': 4,
        'draft_payload': <String, Object?>{
          'texts': <Object?>[
            <String, Object?>{'title': 'T', 'body': 'B'},
          ],
          'revises_submission_id': sub2,
        },
      };
      final MyStory story = await (await repository(
        onRpc: (r) => reply(r, detail('draft')),
      )).story(anna, sub);
      expect(story.saved?.version, 4);
      expect(
        jsonDecode(story.saved!.payload),
        detail('draft')['draft_payload'],
      );
      expect(story.revisesId, sub2);
      final MyStory sent = await (await repository(
        onRpc: (r) => reply(r, detail('submitted')),
      )).story(anna, sub);
      expect(sent.saved, isNull);
    });

    test('ohne Text ist sie nicht lesbar', () async {
      for (final Object? payload in <Object?>[
        null,
        <String, Object?>{'texts': 'x'},
        <String, Object?>{'texts': <Object?>[]},
      ]) {
        await expectLater(
          (await repository(
            onRpc: (r) => reply(r, <String, Object?>{
              'id': sub,
              'state': 'submitted',
              'draft_payload': payload,
            }),
          )).story(anna, sub),
          throwsA(isA<SubmissionFailure>()),
        );
      }
    });
  });

  group('heruntergenommen und erschienen (P121)', () {
    test('die Liste nennt Zeitpunkt und Grund, der Zustand bleibt', () async {
      Map<String, Object?> item(String id, Object? takenDown) =>
          <String, Object?>{
            'id': id,
            'state': 'approved',
            'version': 3,
            'created_at': '2026-12-19T10:00:00+00:00',
            'title': 'T',
            'latitude': 48.1,
            'longitude': 11.5,
            'taken_down': takenDown,
          };
      final List<MySubmission> rows = await (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'items': <Object?>[
            item(sub, <String, Object?>{
              'at': '2026-12-23T10:00:00+00:00',
              'reason': ' Das Haus ist privat. ',
            }),
            item(sub2, null),
            item(anna, <String, Object?>{'at': 5, 'reason': null}),
            item(bert, 'x'),
          ],
          'next_cursor': null,
        }),
      )).mine(anna);
      expect(rows.map((MySubmission s) => s.state).toSet(), <SubmissionState>{
        SubmissionState.approved,
      });
      expect(rows[0].takenDown, (
        at: DateTime.utc(2026, 12, 23, 10),
        reason: 'Das Haus ist privat.',
      ));
      expect(rows[1].isPublished, isTrue);
      // Unlesbar im Einzelnen, aber gesagt ist: sie ist weg.
      expect(rows[2].takenDown, (at: null, reason: null));
      expect(rows[3].takenDown, isNull);
    });

    test('die Geschichte bringt die Fassung ihrer Sprache mit', () async {
      Future<MyStory> story(Object? published) async => (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'id': sub,
          'state': 'approved',
          'draft_payload': <String, Object?>{
            'texts': <Object?>[
              <String, Object?>{
                'language_code': 'en',
                'title': 'Pianno',
                'body': 'It stood here.',
              },
            ],
          },
          'taken_down': <String, Object?>{'at': null, 'reason': 'Private.'},
          'published': published,
        }),
      )).story(anna, sub);
      final MyStory read = await story(<String, Object?>{
        'category_id': 'nat',
        'texts': <Object?>[
          <String, Object?>{'language_code': 'de', 'title': 'D', 'body': 'D'},
          <String, Object?>{
            'language_code': 'en',
            'title': 'Piano',
            'body': 'It stood here.',
            'source_display': 'Grandma',
          },
        ],
      });
      expect(read.takenDown?.reason, 'Private.');
      expect(read.published, (
        title: 'Piano',
        body: 'It stood here.',
        source: 'Grandma',
        categoryId: 'geo',
      ));
      expect(read.isEdited, isTrue);
      expect(read.asPublished.title, 'Piano');
      for (final Object? unreadable in <Object?>[
        null,
        'x',
        <String, Object?>{'texts': 'x'},
        <String, Object?>{
          'texts': <Object?>[
            <String, Object?>{'language_code': 'en', 'title': 'Piano'},
          ],
        },
      ]) {
        final MyStory old = await story(unreadable);
        expect(old.published, isNull, reason: '$unreadable');
        expect(old.asPublished.title, 'Pianno');
      }
    });
  });

  group('Name und Münzen (P111)', () {
    Future<StoryTerms> termsOf(Object? answer) async =>
        (await repository(onRpc: (r) => reply(r, answer))).terms(anna);

    test('get_story_terms: ohne Parameter, beide Werte vom Server', () async {
      final StoryTerms terms = await termsOf(<String, Object?>{
        'author_name': true,
        'approval_coins': 37,
      });
      expect(calls.single.url.path, endsWith('/rpc/get_story_terms'));
      expect(body(calls.single), isEmpty);
      expect(terms.canShowName, isTrue);
      expect(terms.approvalCoins, 37);
      expect(terms.takesPlaceName, isFalse, reason: 'ein Server vor P121');
      expect(
        (await termsOf(<String, Object?>{'place_name': true})).takesPlaceName,
        isTrue,
      );
    });

    test('was fehlt oder keinen Sinn ergibt, verspricht nichts', () async {
      for (final (Object? name, Object? coins) in <(Object?, Object?)>[
        (null, null),
        (false, 0),
        ('true', '50'),
        (1, -5),
      ]) {
        final StoryTerms terms = await termsOf(<String, Object?>{
          'author_name': name,
          'approval_coins': coins,
        });
        expect(terms.canShowName, isFalse, reason: '$name');
        expect(terms.approvalCoins, 0, reason: '$coins');
      }
      await expectLater(termsOf('x'), throwsA(isA<SubmissionFailure>()));
    });

    test('kennt der Server die Funktion nicht, ist das ein Fehler und kein '
        'Versprechen', () async {
      await expectLater(
        (await repository(
          onRpc: (r) => reply(r, <String, Object?>{
            'code': 'PGRST202',
            'message': 'Could not find the function',
          }, status: 404),
        )).terms(anna),
        throwsA(
          isA<SubmissionFailure>().having(
            (SubmissionFailure f) => (f.kind, f.detail),
            'kind',
            (SubmissionFailureKind.unavailable, 'PGRST202'),
          ),
        ),
      );
    });

    test('set_story_author_name schickt Fakt, Wahl und Kennung und liest die '
        'bestätigte Wahl', () async {
      for (final bool isShown in <bool>[true, false]) {
        calls.clear();
        final bool confirmed = await (await repository(
          onRpc: (r) => reply(r, <String, Object?>{
            'api_version': 1,
            'operation_id': 'op',
            'entity_version': null,
            'data': <String, Object?>{
              'fact_id': 7,
              'show_author_name': isShown,
              'author_name': isShown ? 'anna' : null,
            },
          }),
        )).setAuthorName(anna, factId: 7, isShown: isShown, operation: 'op-1');
        expect(calls.single.url.path, endsWith('/rpc/set_story_author_name'));
        expect(body(calls.single), <String, Object?>{
          'p_fact_id': 7,
          'p_visible': isShown,
          'p_operation': 'op-1',
        });
        expect(confirmed, isShown);
      }
    });

    test('eine unlesbare Bestätigung ist keine', () async {
      await expectLater(
        (await repository(
          onRpc: (r) => reply(r, <String, Object?>{'data': null}),
        )).setAuthorName(anna, factId: 7, isShown: true, operation: 'op-1'),
        throwsA(
          isA<SubmissionFailure>().having(
            (SubmissionFailure f) => f.kind,
            'kind',
            SubmissionFailureKind.unavailable,
          ),
        ),
      );
    });

    test('die Geschichte kennt ihren Fakt und die heutige Wahl', () async {
      Future<MyStory> read(Map<String, Object?> extra) async =>
          (await repository(
            onRpc: (r) => reply(r, <String, Object?>{
              'id': sub,
              'state': 'approved',
              'draft_payload': <String, Object?>{
                // Die Wahl von damals. Es gilt die heutige.
                'show_author_name': true,
                'texts': <Object?>[
                  <String, Object?>{'title': 'T', 'body': 'B'},
                ],
              },
              ...extra,
            }),
          )).story(anna, sub);
      final MyStory now = await read(<String, Object?>{
        'fact_id': 7,
        'show_author_name': false,
      });
      expect(now.factId, 7);
      expect(now.showsAuthorName, isFalse);
      expect(
        (await read(<String, Object?>{
          'fact_id': 7,
          'show_author_name': true,
        })).showsAuthorName,
        isTrue,
      );
      // Ein Server vor P108.
      final MyStory old = await read(const <String, Object?>{});
      expect(old.factId, isNull);
      expect(old.showsAuthorName, isFalse);
    });
  });

  group('zurückziehen', () {
    test('fragt den Stand und schickt `withdraw`', () async {
      final SupabaseSubmissionRepository server = await repository(
        onRpc: (r) => r.url.path.endsWith('/rpc/get_my_submission')
            ? reply(r, <String, Object?>{
                'id': sub,
                'state': 'draft',
                'version': 3,
                // Auch ein leerer Entwurf muss weg.
                'draft_payload': <String, Object?>{},
              })
            : reply(r, <String, Object?>{
                'entity_version': 4,
                'data': <String, Object?>{
                  'submission_id': sub,
                  'state': 'withdrawn',
                },
              }),
      );
      final SubmissionReceipt now = await server.status(
        anna,
        submissionId: sub,
      );
      expect(now.state, SubmissionState.draft);
      expect(now.version, 3);
      final SubmissionReceipt gone = await server.withdraw(
        anna,
        submissionId: sub,
        expectedVersion: 3,
        operation: 'op',
      );
      expect(gone.state, SubmissionState.withdrawn);
      expect(calls.last.url.path, endsWith('/rpc/transition_submission'));
      expect(body(calls.last), <String, Object?>{
        'p_id': sub,
        'p_action': 'withdraw',
        'p_note': null,
        'p_expected_version': 3,
        'p_operation': 'op',
      });
    });

    test('ein unlesbarer Stand ist ein Fehler, kein Entwurf', () async {
      await expectLater(
        (await repository(
          onRpc: (r) => reply(r, <String, Object?>{'state': 'draft'}),
        )).status(anna, submissionId: sub),
        throwsA(isA<SubmissionFailure>()),
      );
    });
  });

  test('eine zweite Überarbeitung hat einen eigenen Grund', () async {
    await expectLater(
      (await repository(
        onRpc: (r) => reply(r, <String, Object?>{
          'code': '23505',
          'message': 'submission already has a newer version',
        }, status: 409),
      )).save(
        anna,
        submissionId: null,
        expectedVersion: 0,
        payload: '{}',
        operation: 'op',
      ),
      throwsA(
        isA<SubmissionFailure>().having(
          (SubmissionFailure f) => f.kind,
          'kind',
          SubmissionFailureKind.superseded,
        ),
      ),
    );
  });

  test('fehlt ein Titel, bleibt der Eintrag trotzdem', () async {
    final List<MySubmission> mine = await (await repository(
      onRpc: (r) => r.url.path.endsWith('/rpc/list_my_submissions')
          ? reply(r, <String, Object?>{
              'items': <Object?>[
                <String, Object?>{
                  'id': sub,
                  'state': 'draft',
                  'version': 1,
                  'created_at': '2026-12-18T10:00:00+00:00',
                },
              ],
              'next_cursor': null,
            })
          : reply(r, <String, Object?>{'code': 'XX000'}, status: 500),
    )).mine(anna);
    expect(mine.single.title, isNull);
    expect(mine.single.state, SubmissionState.draft);
  });

  group('Vertrag mit den Migrationen', () {
    final String write = File(
      'supabase/migrations/20261021225158_editorial_puzzles.sql',
    ).readAsStringSync();
    final String read = File(
      'supabase/migrations/20261212084716_my_submissions_read.sql',
    ).readAsStringSync();

    test('die neue Fassung und die Absage an eine zweite (P110)', () {
      final String revisions = File(
        'supabase/migrations/20261223100000_story_revisions.sql',
      ).readAsStringSync();
      expect("'revised_by',case when".allMatches(revisions), hasLength(2));
      expect(
        revisions,
        contains("jsonb_build_object('id',n.id,'state',n.state)"),
      );
      expect(revisions, contains("errcode='23505'"));
    });

    test('was nach dem Abschicken geschieht (P121)', () {
      final String followup = File(
        'supabase/migrations/20261223115000_story_followup.sql',
      ).readAsStringSync();
      expect("'taken_down',case when".allMatches(followup), hasLength(2));
      expect(followup, contains("'at',coalesce(a.occurred_at,f.updated_at)"));
      expect(followup, contains("'published',case when s.state='approved'"));
      expect(followup, contains("'source_display',t.source_display"));
      expect(followup, contains("'author_name',true,'place_name',true"));
      expect(followup, contains("errcode='54000'"));
      // Die Regel der ersten Fassung ist die der App.
      expect(
        followup,
        contains(
          'configure_submission_rules(10,$creatorMinBody,$creatorMaxBody,'
          '$creatorMaxTitle,30000,0,',
        ),
      );
      expect(
        followup,
        contains("p_payload->>'place_name')>$creatorMaxPlaceName"),
      );
    });

    test('Name und Münzen (P111)', () {
      final String stories = File(
        'supabase/migrations/20261222180000_creator_stories.sql',
      ).readAsStringSync();
      expect(
        stories,
        contains(
          'create function public.${SupabaseSubmissionRepository.termsFunction}'
          '() returns jsonb',
        ),
      );
      expect(
        stories,
        contains("jsonb_build_object('author_name',true,'approval_coins',"),
      );
      expect(
        stories,
        contains(
          'create function public.${SupabaseSubmissionRepository.nameFunction}'
          '(p_fact_id bigint,p_visible boolean,p_operation uuid)',
        ),
      );
      expect(
        stories,
        contains(
          "jsonb_build_object('fact_id',p_fact_id,'show_author_name',p_visible",
        ),
      );
      expect(stories, contains("'fact_id',v_fact"));
      expect(stories, contains("payload->'show_author_name'='true'::jsonb"));
    });

    test('Namen und Parameter der Schreibbefehle', () {
      expect(
        write,
        contains(
          'create function public.${SupabaseSubmissionRepository.saveFunction}'
          '(p_id uuid,p_target bigint,p_base_version bigint,p_payload jsonb,'
          'p_expected_version bigint,p_operation uuid)',
        ),
      );
      expect(
        write,
        contains(
          'create function public.${SupabaseSubmissionRepository.transitionFunction}'
          '(p_id uuid,p_action text,p_note text,p_expected_version bigint,'
          'p_operation uuid)',
        ),
      );
      // Die Antwort, die der Adapter liest.
      expect(write, contains("'entity_version',p_version,'data',p_data"));
      expect(
        write,
        contains("jsonb_build_object('submission_id',s.id,'state',s.state)"),
      );
      expect(write, contains("p_action='submit'"));
      expect(write, contains('octet_length(p_payload::text)>65536'));
    });

    test('Namen und Felder der Lesefunktionen', () {
      expect(
        read,
        contains(
          'create function public.${SupabaseSubmissionRepository.listFunction}(',
        ),
      );
      expect(read, contains('p_limit integer default 20'));
      expect(
        read,
        contains(
          "'id',s.id,'state',s.state,'version',s.version,'created_at',s.created_at",
        ),
      );
      expect(
        read,
        contains(
          'create function public.${SupabaseSubmissionRepository.getFunction}'
          '(p_id uuid)',
        ),
      );
      expect(read, contains("'draft_payload',s.draft_payload"));
      expect(
        read,
        contains(
          "'review_note',case when s.state='rejected' then s.review_note",
        ),
      );
    });

    test('die Zustände der Tabelle sind die der App', () {
      expect(
        write,
        contains(
          "check(state in ('draft','submitted','approved','rejected','withdrawn'))",
        ),
      );
      expect(SubmissionState.values.map((s) => s.name), <String>[
        'draft',
        'submitted',
        'approved',
        'rejected',
        'withdrawn',
      ]);
    });
  });
}
