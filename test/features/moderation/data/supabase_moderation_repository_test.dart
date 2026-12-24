import 'dart:convert';

import 'package:fact_app/features/moderation/data/supabase_moderation_repository.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf `report_content` und `block_user` (P84).
void main() {
  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  SupabaseModerationRepository repository(
    http.Response Function(http.Request request) onRpc,
  ) => SupabaseModerationRepository(
    SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        calls.add(request);
        return onRpc(request);
      }),
    ),
  );

  Map<String, Object?> bodyOf(http.Request request) =>
      jsonDecode(request.body) as Map<String, Object?>;

  http.Response error(http.Request request, String code, int status) =>
      reply(request, <String, Object?>{
        'code': code,
        'message': 'x',
        'details': null,
        'hint': null,
      }, status: status);

  group('Melden', () {
    test('schickt Ziel, Grund und die Begründung ohne Ränder', () async {
      final ReportOutcome outcome =
          await repository(
            (r) => reply(r, <String, Object?>{
              'data': <String, Object?>{
                'report_id': 'r1',
                'status': 'open',
                'duplicate': false,
              },
            }),
          ).report(
            const StoryTarget(42),
            ReportReason.personalData,
            details: '  zu privat  ',
          );

      expect(outcome, ReportOutcome.reported);
      expect(calls.single.url.path, endsWith('/rpc/report_content'));
      final Map<String, Object?> body = bodyOf(calls.single);
      expect(body['p_target_type'], 'fact');
      expect(body['p_target_id'], '42');
      expect(body['p_reason'], 'personal_data');
      expect(body['p_details'], 'zu privat');
      expect(body['p_operation'], isA<String>());
    });

    test('eine leere Begründung geht als null', () async {
      await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'duplicate': false},
        }),
      ).report(
        const PlayerTarget('h-bert'),
        ReportReason.impersonation,
        details: '   ',
      );

      final Map<String, Object?> body = bodyOf(calls.single);
      expect(body['p_target_type'], 'player');
      expect(body['p_target_id'], 'h-bert');
      expect(body['p_details'], isNull);
    });

    test('schon offen heißt alreadyReported', () async {
      final ReportOutcome outcome = await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'duplicate': true},
        }),
      ).report(const StoryTarget(1), ReportReason.spam);

      expect(outcome, ReportOutcome.alreadyReported);
    });

    test('eine unlesbare Antwort ist kein Erfolg', () async {
      await expectLater(
        repository(
          (r) => reply(r, <String, Object?>{'data': null}),
        ).report(const StoryTarget(1), ReportReason.spam),
        throwsA(
          isA<ModerationFailure>().having(
            (f) => f.kind,
            'kind',
            ModerationFailureKind.unavailable,
          ),
        ),
      );
    });
  });

  // Entwurf aus `20261223150000_story_photos.sql` (P127, F14).
  group('Ein Foto melden', () {
    const PhotoTarget photo = PhotoTarget(
      '55555555-5555-4555-8555-555555555555',
    );

    http.Response answered(http.Request r, Map<String, Object?> data) =>
        reply(r, <String, Object?>{'data': data});

    test('geht an die eigene Funktion, mit Kennung und Grund', () async {
      final ReportOutcome outcome = await repository(
        (r) => answered(r, <String, Object?>{
          'report_id': 'r1',
          'duplicate': false,
          'hidden': true,
        }),
      ).report(photo, ReportReason.depictsMe, details: ' links im Bild ');

      expect(outcome, ReportOutcome.hidden);
      expect(calls.single.url.path, endsWith('/rpc/report_submission_photo'));
      final Map<String, Object?> body = bodyOf(calls.single);
      expect(body.keys, <String>{
        'p_media_id',
        'p_reason',
        'p_details',
        'p_operation',
      });
      expect(body['p_media_id'], photo.photoId);
      expect(body['p_reason'], 'depicts_me');
      expect(body['p_details'], 'links im Bild');
    });

    test('ausgeblendet zählt mehr als schon gemeldet', () async {
      for (final (bool duplicate, bool hidden, ReportOutcome expected)
          in <(bool, bool, ReportOutcome)>[
            (false, false, ReportOutcome.reported),
            (true, false, ReportOutcome.alreadyReported),
            (true, true, ReportOutcome.hidden),
          ]) {
        expect(
          await repository(
            (r) => answered(r, <String, Object?>{
              'duplicate': duplicate,
              'hidden': hidden,
            }),
          ).report(photo, ReportReason.myPhoto),
          expected,
        );
      }
    });

    test(
      '22023 heißt nur dann „weg“, wenn das Foto nicht mehr zu sehen ist',
      () async {
        for (final (String message, ModerationFailureKind kind)
            in <(String, ModerationFailureKind)>[
              ('published photo required', ModerationFailureKind.targetGone),
              (
                'own photo cannot be reported',
                ModerationFailureKind.unavailable,
              ),
              ('report reason not in list', ModerationFailureKind.unavailable),
            ]) {
          await expectLater(
            repository(
              (r) => reply(r, <String, Object?>{
                'code': '22023',
                'message': message,
              }, status: 400),
            ).report(photo, ReportReason.other),
            throwsA(
              isA<ModerationFailure>().having((f) => f.kind, 'kind', kind),
            ),
            reason: message,
          );
        }
      },
    );
  });

  group('Codes des Servers', () {
    for (final (String code, int status, ModerationFailureKind kind)
        in <(String, int, ModerationFailureKind)>[
          ('PGRST202', 404, ModerationFailureKind.notAvailableYet),
          ('42501', 403, ModerationFailureKind.accountRequired),
          ('54000', 400, ModerationFailureKind.limitReached),
          ('22023', 400, ModerationFailureKind.targetGone),
          ('XX000', 500, ModerationFailureKind.unavailable),
        ]) {
      test(
        '$code wird ${kind.name}, beim Melden und beim Blockieren',
        () async {
          final SupabaseModerationRepository repo = repository(
            (r) => error(r, code, status),
          );
          final Matcher failure = throwsA(
            isA<ModerationFailure>()
                .having((f) => f.kind, 'kind', kind)
                .having((f) => f.code, 'code', code),
          );
          await expectLater(
            repo.report(const StoryTarget(1), ReportReason.other),
            failure,
          );
          await expectLater(repo.block(const PlayerTarget('h')), failure);
        },
      );
    }
  });

  group('Blockieren', () {
    test('schickt Zielart und Kennung', () async {
      await repository(
        (r) => reply(r, <String, Object?>{
          'data': <String, Object?>{'block_id': 'b1', 'scope': 'stories'},
        }),
      ).block(const StoryTarget(7));

      expect(calls.single.url.path, endsWith('/rpc/block_user'));
      final Map<String, Object?> body = bodyOf(calls.single);
      expect(body['p_target_type'], 'fact');
      expect(body['p_target_id'], '7');
      expect(body['p_operation'], isA<String>());
    });

    test('ohne block_id kein Erfolg', () async {
      await expectLater(
        repository(
          (r) => reply(r, <String, Object?>{'data': <String, Object?>{}}),
        ).block(const PlayerTarget('h')),
        throwsA(isA<ModerationFailure>()),
      );
    });
  });
}
