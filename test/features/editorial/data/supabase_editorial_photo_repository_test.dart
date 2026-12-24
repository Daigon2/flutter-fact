import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/editorial/data/key_value_photo_work_store.dart';
import 'package:fact_app/features/editorial/data/supabase_editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';
import '../editorial_fixtures.dart';

/// Der Adapter auf `list_submission_photos`, `review_submission_photo` und die
/// private Datei, nach dem Vorschlag P127 (F11).
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';
  const String media = '55555555-5555-4555-8555-555555555555';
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

  http.Response error(
    http.Request request,
    String code, {
    String text = 'x',
    String? detail,
    int status = 400,
  }) => reply(request, <String, Object?>{
    'code': code,
    'message': text,
    'details': detail,
  }, status: status);

  Map<String, Object?> sent() =>
      jsonDecode(calls.single.body) as Map<String, Object?>;

  Future<SupabaseEditorialPhotoRepository> repository(
    FutureOr<http.Response> Function(http.Request request) onCall, {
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
              'id': anna,
              'aud': 'authenticated',
              'created_at': '2026-12-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        calls.add(request);
        return onCall(request);
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(email: 'a@b.test', password: 'x');
    return SupabaseEditorialPhotoRepository(
      client,
      timeout: timeout,
      pictureTimeout: timeout,
    );
  }

  Map<String, Object?> row([
    Map<String, Object?> also = const <String, Object?>{},
  ]) => <String, Object?>{
    'media_id': media,
    'submission_id': 's1',
    'submission_state': 'submitted',
    'state': 'uploaded',
    'path': 'story-photos/$media.jpg',
    'width': 1200,
    'height': 1600,
    'alt_texts': null,
    'restored_at': null,
    'changed_at': '2026-12-21T09:00:00.123456+00:00',
    'reports': <Object?>[],
    ...also,
  };

  Matcher fails(EditorialFailureKind kind, {ReviewPhotoState? now}) => throwsA(
    isA<EditorialFailure>()
        .having((f) => f.kind, 'kind', kind)
        .having((f) => f.photoNow, 'photoNow', now),
  );

  group('Liste', () {
    test('liest, was der Vertrag nennt', () async {
      final SupabaseEditorialPhotoRepository repo = await repository(
        (r) => reply(r, <Object?>[
          row(<String, Object?>{
            'state': 'hidden',
            'submission_state': 'approved',
            'alt_texts': <String, Object?>{'de': 'Uhr', 'en': 'Clock'},
            'restored_at': '2026-12-22T09:00:00Z',
            'reports': <Object?>[
              <String, Object?>{
                'reason': 'depicts_me',
                'details': 'Links im Bild',
                'created_at': '2026-12-23T09:00:00Z',
              },
            ],
          }),
          row(),
        ]),
      );
      final List<ReviewPhoto> photos = await repo.photosToReview(anna);
      expect(calls.single.url.path, '/rest/v1/rpc/list_submission_photos');
      expect(sent(), <String, Object?>{'p_limit': 200});
      final ReviewPhoto reported = photos.first;
      expect(reported.id, media);
      expect(reported.state, ReviewPhotoState.hidden);
      expect(reported.isStoryOpen, isFalse);
      expect(reported.wasRestored, isTrue);
      expect(reported.altTexts['en'], 'Clock');
      expect(reported.reports.single.reason, 'depicts_me');
      expect(reported.reports.single.details, 'Links im Bild');
      expect(photos.last.isStoryOpen, isTrue);
      expect(photos.last.aspectRatio, 0.75);
      expect(photos.last.wasRestored, isFalse);
    });

    test('Krummes fällt heraus, der Rest bleibt', () async {
      final SupabaseEditorialPhotoRepository repo = await repository(
        (r) => reply(r, <Object?>[
          'x',
          row(<String, Object?>{'path': null}),
          row(<String, Object?>{'state': 'neu'}),
          row(<String, Object?>{'changed_at': 'gestern'}),
          row(<String, Object?>{'width': null, 'reports': 'x'}),
        ]),
      );
      final ReviewPhoto photo = (await repo.photosToReview(anna)).single;
      expect(photo.aspectRatio, closeTo(4 / 3, 0.001));
    });

    test('ein Server ohne die Funktionen', () async {
      for (final String code in <String>['PGRST202', '42883', '404']) {
        final SupabaseEditorialPhotoRepository repo = await repository(
          (r) => error(r, code, status: 404),
        );
        await expectLater(
          repo.photosToReview(anna),
          fails(EditorialFailureKind.notAvailableYet),
          reason: code,
        );
      }
    });

    test('ohne Rolle, ohne Antwort, mit fremdem Konto', () async {
      await expectLater(
        (await repository((r) => error(r, '42501'))).photosToReview(anna),
        fails(EditorialFailureKind.notAllowed),
      );
      await expectLater(
        (await repository(
          (r) => Completer<http.Response>().future,
          timeout: const Duration(milliseconds: 20),
        )).photosToReview(anna),
        fails(EditorialFailureKind.offline),
      );
      calls.clear();
      await expectLater(
        (await repository((r) => reply(r, <Object?>[]))).photosToReview(bert),
        fails(EditorialFailureKind.notAllowed),
      );
      expect(calls, isEmpty);
    });
  });

  group('Das Bild', () {
    test('kommt über den einen erlaubten Weg, mit dem Token im Kopf und ohne '
        'etwas in der Adresse', () async {
      final SupabaseEditorialPhotoRepository repo = await repository(
        (r) => http.Response.bytes(<int>[0xff, 0xd8, 1], 200, request: r),
      );
      final Uint8List bytes = await repo.picture(
        anna,
        'story-photos/$media.jpg',
      );
      expect(bytes, <int>[0xff, 0xd8, 1]);
      final http.Request request = calls.single;
      expect(request.method, 'GET');
      expect(
        request.url.path,
        '/storage/v1/object/authenticated/story-photos/$media.jpg',
      );
      expect(request.url.query, isEmpty);
      expect(request.headers['Authorization'], 'Bearer a.b.c');
    });

    test('entfernt oder nicht mehr erlaubt', () async {
      for (final int status in <int>[400, 403, 404]) {
        await expectLater(
          (await repository(
            (r) => reply(r, <String, Object?>{
              'message': 'Object not found',
            }, status: status),
          )).picture(anna, 'story-photos/$media.jpg'),
          fails(EditorialFailureKind.gone),
          reason: '$status',
        );
      }
    });

    test('leer zählt nicht als Bild', () async {
      await expectLater(
        (await repository(
          (r) => http.Response.bytes(<int>[], 200, request: r),
        )).picture(anna, 'story-photos/$media.jpg'),
        fails(EditorialFailureKind.gone),
      );
    });

    test('Netz weg oder Server kaputt: später noch einmal, und der Fehler '
        'nennt keine Adresse', () async {
      for (final FutureOr<http.Response> Function(http.Request) answer
          in <FutureOr<http.Response> Function(http.Request)>[
            (r) => throw http.ClientException('weg', r.url),
            (r) => reply(r, <String, Object?>{}, status: 503),
          ]) {
        final SupabaseEditorialPhotoRepository repo = await repository(answer);
        try {
          await repo.picture(anna, 'story-photos/$media.jpg');
          fail('hätte scheitern müssen');
        } on EditorialFailure catch (failure) {
          expect(failure.kind, EditorialFailureKind.offline);
          expect('$failure', isNot(contains(media)));
          expect('$failure', isNot(contains('a.b.c')));
        }
      }
    });
  });

  group('Entscheiden', () {
    Future<void> review(
      SupabaseEditorialPhotoRepository repo,
      PhotoReview review,
    ) => repo.review(anna, review, operation: operation);

    test('freigeben schickt beide Beschreibungen und keinen Grund', () async {
      await review(
        await repository((r) => reply(r, <String, Object?>{})),
        PhotoReview(
          photo: reviewPhoto(id: media),
          action: PhotoAction.approve,
          altTexts: const <String, String>{'de': 'Uhr', 'en': 'Clock'},
        ),
      );
      expect(calls.single.url.path, '/rest/v1/rpc/review_submission_photo');
      expect(sent(), <String, Object?>{
        'p_media_id': media,
        'p_decision': 'approve',
        'p_reason': null,
        'p_texts': <Object?>[
          <String, Object?>{'language_code': 'de', 'alt_text': 'Uhr'},
          <String, Object?>{'language_code': 'en', 'alt_text': 'Clock'},
        ],
        'p_operation': operation,
      });
    });

    test('jeder Grund heißt so, wie ihn der Server kennt', () async {
      const Map<PhotoReason, String> names = <PhotoReason, String>{
        PhotoReason.person: 'person',
        PhotoReason.plate: 'plate',
        PhotoReason.wrongPlace: 'wrong_place',
        PhotoReason.notOwn: 'not_own',
        PhotoReason.blurry: 'blurry',
        PhotoReason.unsuitable: 'unsuitable',
      };
      expect(names.keys, unorderedEquals(PhotoReason.values));
      final SupabaseEditorialPhotoRepository repo = await repository(
        (r) => reply(r, <String, Object?>{}),
      );
      for (final PhotoAction action in <PhotoAction>[
        PhotoAction.reject,
        PhotoAction.remove,
      ]) {
        for (final MapEntry(key: reason, value: name) in names.entries) {
          calls.clear();
          await review(
            repo,
            PhotoReview(photo: reviewPhoto(), action: action, reason: reason),
          );
          expect(sent()['p_decision'], action.name);
          expect(sent()['p_reason'], name);
          expect(sent()['p_texts'], isNull);
        }
      }
    });

    test('E4: wiederherstellen ohne Grund und ohne Text', () async {
      await review(
        await repository((r) => reply(r, <String, Object?>{})),
        PhotoReview(photo: reviewPhoto(), action: PhotoAction.restore),
      );
      expect(sent()['p_decision'], 'restore');
      expect(sent()['p_reason'], isNull);
      expect(sent()['p_texts'], isNull);
    });

    test(
      'E6: jemand war schneller, und der Server sagt, wie es steht',
      () async {
        final PhotoReview yes = PhotoReview(
          photo: reviewPhoto(),
          action: PhotoAction.approve,
        );
        await expectLater(
          review(
            await repository((r) => error(r, '40001', detail: 'rejected')),
            yes,
          ),
          fails(EditorialFailureKind.gone, now: ReviewPhotoState.rejected),
        );
        await expectLater(
          review(await repository((r) => error(r, '40001')), yes),
          fails(EditorialFailureKind.gone),
        );
        await expectLater(
          review(
            await repository((r) => error(r, '22023', text: 'photo required')),
            yes,
          ),
          fails(EditorialFailureKind.gone),
          reason: 'die Zeile ist schon aufgeräumt',
        );
      },
    );

    test(
      'E2: fehlt dem Server ein Text, ist es kein „war schon weg“',
      () async {
        await expectLater(
          review(
            await repository(
              (r) => error(
                r,
                '22023',
                text: 'alt text required in every app language',
              ),
            ),
            PhotoReview(photo: reviewPhoto(), action: PhotoAction.approve),
          ),
          fails(EditorialFailureKind.refused),
        );
      },
    );
  });

  group('Arbeit am Gerät', () {
    test('liegt je Konto, leer verschwindet der Schlüssel', () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final KeyValuePhotoWorkStore works = KeyValuePhotoWorkStore(store);
      await works.write(anna, <String, PhotoWork>{
        'p1': const PhotoWork(photoId: 'p1').withText('de', 'Uhr'),
      });
      expect(works.read(anna)['p1']?.altTexts['de'], 'Uhr');
      expect(works.read(bert), isEmpty);
      await works.write(anna, const <String, PhotoWork>{});
      expect(
        store.readString(KeyValuePhotoWorkStore.storageKeyFor(anna)),
        isNull,
      );
    });

    test('Unlesbares gilt als nichts', () {
      final KeyValuePhotoWorkStore works = KeyValuePhotoWorkStore(
        InMemoryKeyValueStore(<String, Object>{
          KeyValuePhotoWorkStore.storageKeyFor(anna): '{kaputt',
        }),
      );
      expect(works.read(anna), isEmpty);
    });
  });
}
