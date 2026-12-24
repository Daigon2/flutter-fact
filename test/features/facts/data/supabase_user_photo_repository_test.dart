import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/facts/data/repositories/supabase_user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `get_story_photo` und die Datei dahinter, nach dem Vorschlag
/// P127 (F14).
void main() {
  const String media = '55555555-5555-4555-8555-555555555555';
  const String path = 'story-photos/$media.jpg';
  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  SupabaseUserPhotoRepository repository(
    FutureOr<http.Response> Function(http.Request request) onCall, {
    Duration timeout = const Duration(seconds: 15),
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
        return onCall(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseUserPhotoRepository(
      client,
      timeout: timeout,
      pictureTimeout: timeout,
    );
  }

  Map<String, Object?> row([
    Map<String, Object?> also = const <String, Object?>{},
  ]) => <String, Object?>{
    'media_id': media,
    'path': path,
    'width': 1200,
    'height': 900,
    'alt_texts': <String, Object?>{'de': 'Ein Brunnen', 'en': 'A fountain'},
    'author_name': 'anna_9',
    ...also,
  };

  Matcher failsWith(String code) =>
      throwsA(isA<UserPhotoFailure>().having((f) => f.code, 'code', code));

  group('Welches Foto', () {
    test('liest, was der Vertrag nennt', () async {
      final UserPhoto photo = (await repository(
        (r) => reply(r, row()),
      ).of(const FactId(42)))!;
      expect(calls.single.url.path, '/rest/v1/rpc/get_story_photo');
      expect(jsonDecode(calls.single.body), <String, Object?>{'p_fact_id': 42});
      expect(photo.id, media);
      expect(photo.path, path);
      expect(photo.authorName, 'anna_9');
      expect(photo.altTextIn('en', fallback: 'de'), 'A fountain');
      expect(photo.altTextIn('fr', fallback: 'de'), 'Ein Brunnen');
    });

    test('kein Foto, und kein Name ohne Zustimmung', () async {
      expect(
        await repository((r) => reply(r, null)).of(const FactId(1)),
        isNull,
      );
      for (final Object? name in <Object?>[null, '', '  ', 7]) {
        final UserPhoto? photo = await repository(
          (r) => reply(r, row(<String, Object?>{'author_name': name})),
        ).of(const FactId(1));
        expect(photo!.authorName, isNull, reason: '$name');
      }
    });

    test('Krummes ist kein Foto, und keine Adresse mit etwas dran', () async {
      for (final Object? answer in <Object?>[
        'x',
        <Object?>[row()],
        row(<String, Object?>{'media_id': null}),
        row(<String, Object?>{'path': null}),
        row(<String, Object?>{'path': '$path?token=geheim'}),
        row(<String, Object?>{'path': 'submission-photos/$media.jpg'}),
        row(<String, Object?>{'path': 'story-photos/../x.jpg'}),
      ]) {
        expect(
          await repository((r) => reply(r, answer)).of(const FactId(1)),
          isNull,
          reason: '$answer',
        );
      }
      final UserPhoto? photo = await repository(
        (r) => reply(r, row(<String, Object?>{'alt_texts': 'x'})),
      ).of(const FactId(1));
      expect(photo!.altTextIn('de', fallback: 'de'), isNull);
    });

    test('ein Server ohne die Funktion wird einmal gefragt und nicht bei jeder '
        'Geschichte', () async {
      for (final String code in <String>['PGRST202', '42883', '404']) {
        calls.clear();
        final SupabaseUserPhotoRepository repo = repository(
          (r) => reply(r, <String, Object?>{
            'code': code,
            'message': 'x',
          }, status: 404),
        );
        expect(await repo.of(const FactId(1)), isNull, reason: code);
        expect(await repo.of(const FactId(2)), isNull, reason: code);
        expect(calls, hasLength(1), reason: code);
      }
    });

    test('ein leeres 404 auch', () async {
      final SupabaseUserPhotoRepository repo = repository(
        (r) => http.Response('', 404, request: r),
      );
      expect(await repo.of(const FactId(1)), isNull);
      expect(await repo.of(const FactId(2)), isNull);
      expect(calls, hasLength(1));
    });

    test(
      'Netz weg, keine Antwort, Server kaputt: später noch einmal',
      () async {
        await expectLater(
          repository(
            (r) => throw http.ClientException('weg', r.url),
          ).of(const FactId(1)),
          failsWith('ClientException'),
        );
        await expectLater(
          repository(
            (r) => Completer<http.Response>().future,
            timeout: const Duration(milliseconds: 20),
          ).of(const FactId(1)),
          failsWith('TimeoutException'),
        );
        final SupabaseUserPhotoRepository repo = repository(
          (r) => reply(r, <String, Object?>{
            'code': 'XX000',
            'message': 'x',
          }, status: 500),
        );
        await expectLater(repo.of(const FactId(1)), failsWith('XX000'));
        await expectLater(repo.of(const FactId(1)), failsWith('XX000'));
      },
    );
  });

  group('Die Datei', () {
    test('kommt über den einen erlaubten Weg, auch für Gäste, und in der '
        'Adresse steht nichts vom Zugang', () async {
      expect(
        await repository(
          (r) => http.Response.bytes(<int>[0xff, 0xd8, 1], 200, request: r),
        ).picture(path),
        <int>[0xff, 0xd8, 1],
      );
      final http.Request request = calls.single;
      expect(request.method, 'GET');
      expect(
        request.url.path,
        '/storage/v1/object/authenticated/story-photos/$media.jpg',
      );
      expect(request.url.query, isEmpty);
      expect(request.headers['apikey'], 'sb_publishable_test');
    });

    test('entfernt, nicht mehr erlaubt oder leer', () async {
      for (final int status in <int>[400, 401, 403, 404]) {
        expect(
          await repository(
            (r) => reply(r, <String, Object?>{
              'message': 'Object not found',
            }, status: status),
          ).picture(path),
          isNull,
          reason: '$status',
        );
      }
      expect(
        await repository(
          (r) => http.Response.bytes(<int>[], 200, request: r),
        ).picture(path),
        isNull,
      );
    });

    test('der Fehler nennt weder Adresse noch Kennung', () async {
      for (final FutureOr<http.Response> Function(http.Request) answer
          in <FutureOr<http.Response> Function(http.Request)>[
            (r) => throw http.ClientException('weg', r.url),
            (r) => reply(r, <String, Object?>{'message': path}, status: 503),
          ]) {
        try {
          await repository(answer).picture(path);
          fail('hätte scheitern müssen');
        } on UserPhotoFailure catch (failure) {
          expect('$failure', isNot(contains(media)));
          expect('$failure', isNot(contains('projekt.test')));
          expect('$failure', isNot(contains('sb_publishable')));
        }
      }
    });
  });
}
