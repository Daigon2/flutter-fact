import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fact_app/features/creator/data/supabase_submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter für Fotos gegen einen nachgestellten Server nach dem Vorschlag
/// P127: `reserve_submission_photo`, der Speicher und die Edge Function.
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String sub = '33333333-3333-4333-8333-333333333333';
  const String media = '55555555-5555-4555-8555-555555555555';
  final Uint8List jpeg = Uint8List.fromList(<int>[0xff, 0xd8, 1, 2, 3]);

  /// `reserve`, `check`, `put`, `confirm`, `list`, `remove`, je Anfrage.
  late List<String> calls;
  late List<http.Request> requests;

  /// Antworten je Name, der Reihe nach; die letzte bleibt stehen.
  late Map<String, List<(int, Object?)>> answers;
  late Set<String> hangs;

  setUp(() {
    calls = <String>[];
    requests = <http.Request>[];
    hangs = <String>{};
    answers = <String, List<(int, Object?)>>{
      'reserve': <(int, Object?)>[
        (
          200,
          <String, Object?>{
            'api_version': 1,
            'data': <String, Object?>{
              'media_id': media,
              'path': '$media.jpg',
              'expires_at': '2026-12-25T10:00:00Z',
            },
          },
        ),
      ],
      'check': <(int, Object?)>[
        (200, <String, Object?>{'state': 'reserved', 'path': '$media.jpg'}),
      ],
      'put': <(int, Object?)>[
        (200, <String, Object?>{'Key': 'submission-photos/$media.jpg'}),
      ],
      'confirm': <(int, Object?)>[
        (200, <String, Object?>{'media_id': media, 'state': 'uploaded'}),
      ],
      'list': <(int, Object?)>[(200, <Object?>[])],
      'remove': <(int, Object?)>[(200, <String, Object?>{})],
    };
  });

  String nameOf(http.Request request) => switch (request.url.pathSegments) {
    [..., 'rpc', 'reserve_submission_photo'] => 'reserve',
    [..., 'rpc', 'photo_to_check'] => 'check',
    [..., 'rpc', 'get_my_submission_photos'] => 'list',
    [..., 'rpc', 'remove_submission_photo'] => 'remove',
    ['storage', ...] => 'put',
    ['functions', ...] => 'confirm',
    _ => request.url.path,
  };

  Future<SupabaseSubmissionPhotoRepository> repository() async {
    http.Response reply(http.Request request, Object? body, int status) =>
        http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return reply(request, <String, Object?>{
            'access_token': 'token',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': anna,
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          }, 200);
        }
        final String name = nameOf(request);
        calls.add(name);
        requests.add(request);
        if (hangs.contains(name)) {
          return Completer<http.Response>().future;
        }
        final List<(int, Object?)> queue = answers[name]!;
        final (int status, Object? body) = queue.length > 1
            ? queue.removeAt(0)
            : queue.single;
        return reply(request, body, status);
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(email: 'a@a.de', password: 'x');
    return SupabaseSubmissionPhotoRepository(
      client,
      timeout: const Duration(milliseconds: 200),
      uploadTimeout: const Duration(milliseconds: 200),
    );
  }

  Future<SubmissionFailureKind?> upload({String account = anna}) async {
    final SupabaseSubmissionPhotoRepository photos = await repository();
    try {
      await photos.upload(
        account,
        submissionId: sub,
        jpeg: jpeg,
        sha256: 'ab',
        rightsVersion: 'v1',
        operation: 'op',
      );
      return null;
    } on SubmissionFailure catch (failure) {
      return failure.kind;
    }
  }

  (int, Object?) refused(String code) =>
      (400, <String, Object?>{'code': code, 'message': 'nein'});

  test('holt einen Platz, lädt genau dorthin und lässt prüfen', () async {
    expect(await upload(), isNull);
    expect(calls, <String>['reserve', 'check', 'put', 'confirm']);
    expect(jsonDecode(requests.first.body), <String, Object?>{
      'p_submission_id': sub,
      'p_byte_size': 5,
      'p_sha256': 'ab',
      'p_rights_version': 'v1',
      'p_operation': 'op',
    });
    final http.Request put = requests[2];
    expect(put.url.path, '/storage/v1/object/submission-photos/$media.jpg');
    expect(put.headers['x-upsert'], isNot('true'));
    expect(latin1.decode(put.bodyBytes), contains('image/jpeg'));
    expect(jsonDecode(requests.last.body), <String, Object?>{
      'action': 'confirm',
      'media_id': media,
    });
  });

  test('U2: schon geprüft, dann lädt es nicht noch einmal hoch', () async {
    answers['check'] = <(int, Object?)>[
      (200, <String, Object?>{'state': 'uploaded'}),
    ];
    expect(await upload(), isNull);
    expect(calls, <String>['reserve', 'check']);
  });

  test('U2: die Datei liegt schon dort, nur die Antwort fehlte', () async {
    answers['put'] = <(int, Object?)>[
      (
        400,
        <String, Object?>{
          'statusCode': '409',
          'error': 'Duplicate',
          'message': 'The resource already exists',
        },
      ),
    ];
    expect(await upload(), isNull);
    expect(calls, <String>['reserve', 'check', 'put', 'confirm']);
  });

  test('U4: das Hochladen bricht ab und nichts kam an', () async {
    hangs.add('put');
    answers['confirm'] = <(int, Object?)>[
      (422, <String, Object?>{'error': 'wrong_file'}),
    ];
    expect(await upload(), SubmissionFailureKind.unavailable);
  });

  test('das Hochladen bricht ab, die Datei kam aber an', () async {
    hangs.add('put');
    expect(await upload(), isNull);
  });

  test('unterwegs beschädigt: einmal neu, dann ist Schluss', () async {
    answers['confirm'] = <(int, Object?)>[
      (422, <String, Object?>{'error': 'wrong_file'}),
      (200, <String, Object?>{'media_id': media, 'state': 'uploaded'}),
    ];
    expect(await upload(), isNull);
    expect(calls.where((String c) => c == 'put'), hasLength(2));

    calls.clear();
    answers['confirm'] = <(int, Object?)>[
      (422, <String, Object?>{'error': 'wrong_file'}),
    ];
    expect(await upload(), SubmissionFailureKind.photoRefused);
    expect(calls.where((String c) => c == 'put'), hasLength(2));
  });

  for (final (String code, SubmissionFailureKind kind)
      in <(String, SubmissionFailureKind)>[
        ('22023', SubmissionFailureKind.photoRefused),
        ('42501', SubmissionFailureKind.photoRefused),
        ('54000', SubmissionFailureKind.photoLimit),
        ('55000', SubmissionFailureKind.conflict),
        ('40001', SubmissionFailureKind.photoExpired),
        ('PGRST202', SubmissionFailureKind.photoOff),
        ('XX000', SubmissionFailureKind.unavailable),
      ]) {
    test(
      'U5: Platz abgelehnt mit $code, und nichts wird hochgeladen',
      () async {
        answers['reserve'] = <(int, Object?)>[refused(code)];
        expect(await upload(), kind);
        expect(calls, <String>['reserve']);
      },
    );
  }

  for (final (int status, String code, SubmissionFailureKind kind)
      in <(int, String, SubmissionFailureKind)>[
        (422, 'not_a_jpeg', SubmissionFailureKind.photoRefused),
        (422, 'wrong_dimensions', SubmissionFailureKind.photoRefused),
        (409, 'conflict', SubmissionFailureKind.photoExpired),
        (502, 'upstream_down', SubmissionFailureKind.unavailable),
      ]) {
    test('U5: die Prüfung sagt $code', () async {
      answers['confirm'] = <(int, Object?)>[
        (status, <String, Object?>{'error': code}),
      ];
      expect(await upload(), kind);
    });
  }

  test('U6: ein entfernter Platz gilt als verfallen, ohne Hochladen', () async {
    answers['check'] = <(int, Object?)>[
      (200, <String, Object?>{'state': 'removed'}),
    ];
    expect(await upload(), SubmissionFailureKind.photoExpired);
    expect(calls, isNot(contains('put')));
  });

  test('die Antwort bleibt aus', () async {
    hangs.add('reserve');
    expect(await upload(), SubmissionFailureKind.unavailable);
  });

  test('unter einem anderen Konto geht nichts hinaus', () async {
    expect(await upload(account: 'jemand'), SubmissionFailureKind.account);
    expect(calls, isEmpty);
  });

  Map<String, Object?> row(String state, {String? reason, bool own = false}) =>
      <String, Object?>{
        'media_id': media,
        'submission_id': sub,
        'state': state,
        'reject_reason': reason,
        'reserved_until': null,
        'replaced_by_editors': own,
      };

  test('entfernt das Foto einer Geschichte, und nur das', () async {
    answers['list'] = <(int, Object?)>[
      (
        200,
        <Object?>[
          row('uploaded'),
          <String, Object?>{
            ...row('uploaded'),
            'media_id': 'x',
            'submission_id': 'y',
          },
        ],
      ),
    ];
    await (await repository()).remove(anna, submissionId: sub);
    expect(calls, <String>['list', 'remove']);
    expect(
      (jsonDecode(requests.last.body) as Map<String, Object?>)['p_media_id'],
      media,
    );
  });

  test('kennt der Server keine Fotos, ist nichts zu entfernen', () async {
    answers['list'] = <(int, Object?)>[
      (404, <String, Object?>{'code': 'PGRST202', 'message': 'fehlt'}),
    ];
    final SupabaseSubmissionPhotoRepository photos = await repository();
    await photos.remove(anna, submissionId: sub);
    expect(await photos.mine(anna), isEmpty);
  });

  group('E-816: zurückziehen', () {
    setUp(
      () => answers['remove'] = <(int, Object?)>[
        (
          200,
          <String, Object?>{
            'api_version': 1,
            'data': <String, Object?>{'media_id': media, 'state': 'removed'},
          },
        ),
      ],
    );

    Future<SubmissionFailureKind?> withdraw({String account = anna}) async {
      try {
        await (await repository()).withdraw(account, photoId: media);
        return null;
      } on SubmissionFailure catch (failure) {
        return failure.kind;
      }
    }

    test('ein Aufruf mit der Kennung des Fotos, und jeder mit neuer '
        'Operation', () async {
      expect(await withdraw(), isNull);
      expect(await withdraw(), isNull);
      expect(calls, <String>['remove', 'remove']);
      final List<Map<String, Object?>> sent = <Map<String, Object?>>[
        for (final http.Request request in requests)
          jsonDecode(request.body) as Map<String, Object?>,
      ];
      expect(sent.first.keys, <String>['p_media_id', 'p_operation']);
      expect(sent.first['p_media_id'], media);
      expect(sent.first['p_operation'], isNot(sent.last['p_operation']));
    });

    test('kennt der Server es nicht mehr, ist es weg', () async {
      answers['remove'] = <(int, Object?)>[refused('42501')];
      expect(await withdraw(), isNull);
      expect(calls, <String>['remove', 'list']);
    });

    test('nennt er es noch, ist es nicht weg', () async {
      answers['remove'] = <(int, Object?)>[refused('42501')];
      answers['list'] = <(int, Object?)>[
        (200, <Object?>[row('published')]),
      ];
      expect(await withdraw(), SubmissionFailureKind.photoRefused);
    });

    test('„weg“ gibt es nur mit der Bestätigung des Servers', () async {
      for (final (int, Object?) answer in <(int, Object?)>[
        (200, <String, Object?>{}),
        (
          200,
          <String, Object?>{
            'data': <String, Object?>{'media_id': media, 'state': 'published'},
          },
        ),
        (500, <String, Object?>{'code': 'XX000', 'message': 'kaputt'}),
      ]) {
        answers['remove'] = <(int, Object?)>[answer];
        expect(await withdraw(), SubmissionFailureKind.unavailable);
      }
      hangs.add('remove');
      expect(await withdraw(), SubmissionFailureKind.unavailable);
    });

    test('unter einem anderen Konto geht nichts hinaus', () async {
      expect(await withdraw(account: 'jemand'), SubmissionFailureKind.account);
      expect(calls, isEmpty);
    });
  });

  test('U7: liest jeden Stand, auch einen neuen', () async {
    final SupabaseSubmissionPhotoRepository photos = await repository();
    Future<SubmissionPhoto> read(Map<String, Object?> row) async {
      answers['list'] = <(int, Object?)>[
        (200, <Object?>[row, 'kaputt']),
      ];
      final SubmissionPhoto photo = (await photos.mine(anna))[sub]!;
      expect(photo.id, media);
      return photo;
    }

    for (final SubmissionPhotoState state in SubmissionPhotoState.values) {
      expect((await read(row(state.name))).state, state);
    }
    expect((await read(row('neu'))).state, SubmissionPhotoState.unknown);
    for (final (String name, SubmissionPhotoReason reason)
        in <(String, SubmissionPhotoReason)>[
          ('person', SubmissionPhotoReason.person),
          ('plate', SubmissionPhotoReason.plate),
          ('wrong_place', SubmissionPhotoReason.wrongPlace),
          ('not_own', SubmissionPhotoReason.notOwn),
          ('blurry', SubmissionPhotoReason.blurry),
          ('unsuitable', SubmissionPhotoReason.unsuitable),
        ]) {
      expect((await read(row('rejected', reason: name))).reason, reason);
    }
    expect((await read(row('rejected', reason: 'neu'))).reason, isNull);
    expect((await read(row('published', own: true))).isReplaced, isTrue);
  });
}
