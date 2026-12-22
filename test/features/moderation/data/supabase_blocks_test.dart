import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/moderation/data/supabase_moderation_repository.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';
import '../../../support/recording_diagnostic_sink.dart';

/// Der Adapter auf `get_my_blocks` und `unblock_user` (P98).
void main() {
  late List<http.Request> calls;
  late RecordingDiagnosticSink diagnostics;
  setUp(() {
    calls = <http.Request>[];
    diagnostics = RecordingDiagnosticSink();
  });

  SupabaseModerationRepository repository(
    FutureOr<Object?> Function() answer, {
    int status = 200,
    Duration timeout = const Duration(seconds: 15),
  }) => SupabaseModerationRepository(
    SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        calls.add(request);
        return http.Response.bytes(
          utf8.encode(jsonEncode(await answer())),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    ),
    diagnostics: diagnostics,
    timeout: timeout,
  );

  Map<String, Object?> row({
    Object? id = 'b1',
    Object? scope = 'player',
    Object? username = 'bert',
    Object? titles,
  }) => <String, Object?>{
    'block_id': id,
    'scope': scope,
    'created_at': '2026-12-22T10:00:00Z',
    'username': username,
    'fact_id': scope == 'stories' ? 7 : null,
    'fact_titles': titles,
  };

  Matcher failsWith(ModerationFailureKind kind) =>
      throwsA(isA<ModerationFailure>().having((f) => f.kind, 'kind', kind));

  group('Die Liste', () {
    test(
      'liest Spieler und Verfasser in der Reihenfolge des Servers',
      () async {
        final List<BlockedEntry> blocks = await repository(
          () => <Object?>[
            row(
              id: 'b2',
              scope: 'stories',
              username: null,
              titles: <String, Object?>{'de': 'Der Mönch', 'en': 'The monk'},
            ),
            row(),
          ],
        ).myBlocks();

        expect(calls.single.url.path, endsWith('/rpc/get_my_blocks'));
        expect(blocks.map((b) => b.blockId), <String>['b2', 'b1']);
        expect((blocks.first as BlockedStoryAuthor).titles, <String, String>{
          'de': 'Der Mönch',
          'en': 'The monk',
        });
        expect((blocks.last as BlockedPlayer).username, 'bert');
      },
    );

    test('leer ist leer', () async {
      expect(await repository(() => <Object?>[]).myBlocks(), isEmpty);
    });

    test('ohne Titel und ohne Namen bleibt der Eintrag aufhebbar', () async {
      final List<BlockedEntry> blocks = await repository(
        () => <Object?>[
          row(username: null),
          row(id: 'b2', scope: 'stories', username: null),
          row(id: 'b3', username: '  '),
        ],
      ).myBlocks();

      expect((blocks[0] as BlockedPlayer).username, isNull);
      expect((blocks[1] as BlockedStoryAuthor).titles, isEmpty);
      expect((blocks[2] as BlockedPlayer).username, isNull);
    });

    test('ein Name an einer Geschichte wird nie übernommen', () async {
      // Sonst verriete der Block, wer die Geschichte geschrieben hat. Der
      // Server schickt dort keinen; käme doch einer, bleibt er draußen.
      final List<BlockedEntry> blocks = await repository(
        () => <Object?>[
          row(
            scope: 'stories',
            username: 'bert',
            titles: <String, Object?>{'de': 'Der Mönch', 'en': 3},
          ),
        ],
      ).myBlocks();

      expect(blocks.single, isA<BlockedStoryAuthor>());
      expect(blocks.single.toString(), isNot(contains('bert')));
      expect((blocks.single as BlockedStoryAuthor).titles, <String, String>{
        'de': 'Der Mönch',
      });
    });

    test('ein unlesbarer Eintrag fällt weg und wird gemeldet', () async {
      final List<BlockedEntry> blocks = await repository(
        () => <Object?>[row(), row(id: null), row(id: 'b3', scope: 'neu'), 5],
      ).myBlocks();

      expect(blocks.map((b) => b.blockId), <String>['b1']);
      expect(
        diagnostics.events.single.name,
        SupabaseModerationRepository.unreadableBlocksEvent,
      );
      expect(diagnostics.events.single.attributes['skipped'], '3');
    });

    test(
      'ist gar nichts lesbar, heißt das nicht „niemand blockiert“',
      () async {
        await expectLater(
          repository(() => <Object?>[row(id: '')]).myBlocks(),
          failsWith(ModerationFailureKind.unavailable),
        );
        await expectLater(
          repository(() => <String, Object?>{'data': <Object?>[]}).myBlocks(),
          failsWith(ModerationFailureKind.unavailable),
        );
      },
    );

    test(
      'fehlt die Funktion oder das Konto, ist es kein leeres Ergebnis',
      () async {
        Map<String, Object?> error(String code) => <String, Object?>{
          'code': code,
          'message': 'x',
          'details': null,
          'hint': null,
        };
        await expectLater(
          repository(() => error('PGRST202'), status: 404).myBlocks(),
          failsWith(ModerationFailureKind.notAvailableYet),
        );
        await expectLater(
          repository(() => error('42501'), status: 403).myBlocks(),
          failsWith(ModerationFailureKind.accountRequired),
        );
      },
    );

    test('antwortet niemand, endet das Warten', () async {
      await expectLater(
        repository(
          () => Completer<Object?>().future,
          timeout: const Duration(milliseconds: 1),
        ).myBlocks(),
        failsWith(ModerationFailureKind.unavailable),
      );
    });
  });

  group('Aufheben', () {
    test('schickt genau Block und Kennung', () async {
      await repository(
        () => <String, Object?>{
          'data': <String, Object?>{'block_id': 'b1', 'removed': true},
        },
      ).unblock('b1', operationId: 'op-1');

      expect(calls.single.url.path, endsWith('/rpc/unblock_user'));
      expect(jsonDecode(calls.single.body), <String, Object?>{
        'p_block_id': 'b1',
        'p_operation': 'op-1',
      });
    });

    test('war der Block schon weg, ist das Ziel erreicht', () async {
      await repository(
        () => <String, Object?>{
          'data': <String, Object?>{'block_id': 'b1', 'removed': false},
        },
      ).unblock('b1', operationId: 'op-1');
    });

    test('eine Antwort für einen anderen Block ist kein Erfolg', () async {
      for (final Object? answer in <Object?>[
        null,
        <String, Object?>{'data': null},
        <String, Object?>{
          'data': <String, Object?>{'block_id': 'b2', 'removed': true},
        },
        <String, Object?>{
          'data': <String, Object?>{'block_id': 'b1'},
        },
      ]) {
        await expectLater(
          repository(() => answer).unblock('b1', operationId: 'op-1'),
          failsWith(ModerationFailureKind.unavailable),
        );
      }
    });
  });
}
