import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/comments/data/supabase_comment_repository.dart';
import 'package:fact_app/features/comments/data/supabase_comment_review_repository.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';
import '../../../support/recording_diagnostic_sink.dart';

/// Der Adapter auf die vorgeschlagenen Funktionen aus
/// `docs/rebuild/nv1-kommentare-und-guide.md`, Abschnitt 5 (D48).
void main() {
  late List<http.Request> calls;
  late RecordingDiagnosticSink sink;
  setUp(() {
    calls = <http.Request>[];
    sink = RecordingDiagnosticSink();
  });

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  SupabaseClient client(
    FutureOr<http.Response> Function(http.Request request) onRpc,
  ) => SupabaseClient(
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

  SupabaseCommentRepository repository(
    FutureOr<http.Response> Function(http.Request request) onRpc, {
    Duration timeout = const Duration(seconds: 15),
  }) => SupabaseCommentRepository(
    client(onRpc),
    diagnostics: sink,
    timeout: timeout,
  );

  FutureOr<http.Response> Function(http.Request) refuse(
    String code,
    String message, {
    String? details,
    int status = 400,
  }) =>
      (http.Request request) => reply(request, <String, Object?>{
        'code': code,
        'message': message,
        'details': details,
        'hint': null,
      }, status: status);

  Map<String, Object?> body() =>
      jsonDecode(calls.single.body) as Map<String, Object?>;

  String called() => calls.single.url.pathSegments.last;

  Matcher failsWith(CommentFailureKind kind, {DateTime? until}) => throwsA(
    isA<CommentFailure>()
        .having((CommentFailure f) => f.kind, 'kind', kind)
        .having((CommentFailure f) => f.until, 'until', until),
  );

  const CommentDraft draft = CommentDraft(
    factId: 7,
    text: 'Geheimer Text',
    languageCode: 'de',
    operationId: 'op-1',
  );

  Map<String, Object?> pageJson() => <String, Object?>{
    'comments_enabled': true,
    'likes_enabled': true,
    'server_time': '2026-12-23T12:00:00+00:00',
    'comment_count': 2,
    'like_count': 5,
    'liked': true,
    'can_comment': <String, Object?>{'ok': true, 'reason': null, 'until': null},
    'coins_possible': true,
    'mine': <Object?>[
      <String, Object?>{
        'id': 'c9',
        'text': 'Wartet',
        'language': 'de',
        'state': 'pending',
        'created_at': '2026-12-23T11:00:00+00:00',
        'visible_at': null,
        'is_mine': true,
        'username': 'anna',
        'is_author': false,
      },
    ],
    'items': <Object?>[
      <String, Object?>{
        'id': 'c1',
        'text': 'Hallo',
        'language': 'en',
        'state': 'visible',
        'created_at': '2026-12-20T11:00:00+00:00',
        'visible_at': '2026-12-23T10:00:00+00:00',
        'is_mine': false,
        'username': null,
        'is_author': true,
      },
    ],
    'next_cursor': 'weiter',
  };

  group('Lesen', () {
    test('schickt Fakt, Zeiger und Länge und liest die Seite', () async {
      final CommentPage page = await repository(
        (http.Request r) => reply(r, pageJson()),
      ).page(7, cursor: 'x');
      expect(called(), 'get_fact_comments');
      expect(body(), <String, Object?>{
        'p_fact_id': 7,
        'p_cursor': 'x',
        'p_limit': 20,
      });
      expect(page.commentCount, 2);
      expect(page.likeCount, 5);
      expect(page.isLiked, isTrue);
      expect(page.permission.refusal, isNull);
      expect(page.coinsPossible, isTrue);
      expect(page.nextCursor, 'weiter');
      expect(page.serverTime, DateTime.utc(2026, 12, 23, 12));
      expect(page.mine.single.state, CommentState.pending);
      expect(page.mine.single.shownAt, DateTime.utc(2026, 12, 23, 11));
      final Comment shown = page.items.single;
      expect(shown.shownAt, DateTime.utc(2026, 12, 23, 10));
      expect(shown.username, isNull);
      expect(shown.isAuthor, isTrue);
      expect(shown.languageCode, 'en');
    });

    test('Unbekanntes und Fehlendes verspricht nichts (A8)', () async {
      final Map<String, Object?> json = pageJson()..remove('coins_possible');
      ((json['mine']! as List<Object?>).single! as Map<String, Object?>)
        ..['state'] = 'archived_by_robot'
        ..['reason'] = 'robot';
      json['can_comment'] = <String, Object?>{
        'ok': false,
        'reason': 'moon phase',
      };
      final CommentPage page = await repository(
        (http.Request r) => reply(r, json),
      ).page(7);
      expect(page.coinsPossible, isFalse);
      expect(page.mine.single.state, CommentState.pending);
      expect(page.mine.single.reason, isNull);
      expect(page.permission.refusal, CommentFailureKind.invalid);
    });

    test('ein Grund mit Zeitpunkt', () async {
      final Map<String, Object?> json = pageJson()
        ..['can_comment'] = <String, Object?>{
          'ok': false,
          'reason': 'comments paused',
          'until': '2027-01-05T10:00:00+00:00',
        };
      final CommentPage page = await repository(
        (http.Request r) => reply(r, json),
      ).page(7);
      expect(page.permission.refusal, CommentFailureKind.paused);
      expect(page.permission.until, DateTime.utc(2027, 1, 5, 10));
    });

    test('eine unlesbare Zeile fehlt, eine unlesbare Seite ist ein '
        'Fehler', () async {
      final Map<String, Object?> json = pageJson();
      (json['items']! as List<Object?>).add(<String, Object?>{'id': 4});
      final CommentPage page = await repository(
        (http.Request r) => reply(r, json),
      ).page(7);
      expect(page.items, hasLength(1));
      expect(sink.events, hasLength(1));
      await expectLater(
        repository((http.Request r) => reply(r, <Object?>[])).page(7),
        failsWith(CommentFailureKind.offline),
      );
    });

    test('fehlt die Funktion oder die Geschichte, sagt der Fehler das '
        '(A3)', () async {
      await expectLater(
        repository(refuse('PGRST202', 'x', status: 404)).page(7),
        failsWith(CommentFailureKind.notAvailableYet),
      );
      await expectLater(
        repository(refuse('22023', 'published fact required')).page(7),
        failsWith(CommentFailureKind.factUnavailable),
      );
      // Ein falsches Limit ist kein verschwundener Fakt.
      await expectLater(
        repository(refuse('22023', 'comment page limit')).page(7),
        failsWith(CommentFailureKind.invalid),
      );
      // Ohne Konto endet der Aufruf schon am Recht auf die Funktion.
      await expectLater(
        repository(
          refuse('42501', 'permission denied for function get_my_comments'),
        ).mine(),
        failsWith(CommentFailureKind.accountRequired),
      );
      await expectLater(
        repository(refuse('22023', 'broken cursor')).page(7, cursor: 'x'),
        failsWith(CommentFailureKind.invalid),
      );
    });

    test('kein Netz, Zeitgrenze, Störung: immer „kein Netz“', () async {
      for (final SupabaseCommentRepository repo in <SupabaseCommentRepository>[
        repository((_) => throw const SocketException('Connection reset')),
        repository(
          (_) => Completer<http.Response>().future,
          timeout: const Duration(milliseconds: 10),
        ),
        repository((http.Request r) => http.Response('kaputt', 503)),
        repository((http.Request r) => http.Response('kaputt', 504)),
      ]) {
        await expectLater(repo.page(7), failsWith(CommentFailureKind.offline));
      }
    });
  });

  group('Schreiben', () {
    test('schickt Text, Sprache und Kennung und liest Zustand und '
        'Coins', () async {
      final PostedComment posted = await repository(
        (http.Request r) => reply(r, <String, Object?>{
          'data': <String, Object?>{
            'comment_id': 'c1',
            'state': 'visible',
            'credited_coins': 2,
            'coin_balance': 52,
          },
        }),
      ).post(draft);
      expect(called(), 'post_comment');
      expect(body(), <String, Object?>{
        'p_fact_id': 7,
        'p_text': 'Geheimer Text',
        'p_language': 'de',
        'p_operation': 'op-1',
      });
      expect(posted.id, 'c1');
      expect(posted.state, CommentState.visible);
      expect(posted.creditedCoins, 2);
      expect(posted.coinBalance, 52);
    });

    for (final (String code, String message, CommentFailureKind kind)
        in <(String, String, CommentFailureKind)>[
          (
            '42501',
            'registered account required',
            CommentFailureKind.accountRequired,
          ),
          ('55000', 'comments disabled', CommentFailureKind.disabled),
          ('55000', 'username required', CommentFailureKind.usernameRequired),
          (
            '22023',
            'published fact required',
            CommentFailureKind.factUnavailable,
          ),
          ('55000', 'fact archived', CommentFailureKind.factArchived),
          ('55000', 'fact not collected', CommentFailureKind.notCollected),
          (
            '22023',
            'comment text must be 1 to 500 characters',
            CommentFailureKind.badLength,
          ),
          (
            '22023',
            'comment language must be an app language',
            CommentFailureKind.badLanguage,
          ),
          ('22023', 'links not allowed', CommentFailureKind.link),
          (
            '23505',
            'comment repeats a recent one',
            CommentFailureKind.repeated,
          ),
          ('54000', 'comment limit per fact', CommentFailureKind.factLimit),
          ('42501', 'something else', CommentFailureKind.notAllowed),
          ('XX000', 'boom', CommentFailureKind.invalid),
          ('PGRST202', 'x', CommentFailureKind.notAvailableYet),
          ('PGRST303', 'JWT expired', CommentFailureKind.accountRequired),
        ]) {
      test('$code $message', () async {
        await expectLater(
          repository(refuse(code, message)).post(draft),
          failsWith(kind),
        );
      });
    }

    test('die beiden Grenzen nennen ihren Zeitpunkt', () async {
      for (final (String code, String message, CommentFailureKind kind)
          in <(String, String, CommentFailureKind)>[
            ('54000', 'comment limit per day', CommentFailureKind.dayLimit),
            ('55000', 'comments paused', CommentFailureKind.paused),
          ]) {
        await expectLater(
          repository(
            refuse(code, message, details: '2026-12-24 10:00:00+00'),
          ).post(draft),
          failsWith(kind, until: DateTime.utc(2026, 12, 24, 10)),
        );
      }
    });

    test('nie abgeschickt heißt „kein Netz“, abgerissen heißt „unklar“ '
        '(B3, B4)', () async {
      const OSError refused = OSError('Connection refused', 111);
      for (final (Object error, CommentFailureKind kind)
          in <(Object, CommentFailureKind)>[
            (
              const SocketException("Failed host lookup: 'projekt.test'"),
              CommentFailureKind.offline,
            ),
            (
              const SocketException('Connection refused', osError: refused),
              CommentFailureKind.offline,
            ),
            (
              const SocketException(
                'Network is unreachable',
                osError: OSError('', 101),
              ),
              CommentFailureKind.offline,
            ),
            (
              const SocketException('Connection reset by peer'),
              CommentFailureKind.unclear,
            ),
            (
              http.ClientException('Connection closed before full header'),
              CommentFailureKind.unclear,
            ),
          ]) {
        await expectLater(
          repository((_) => throw error).post(draft),
          failsWith(kind),
        );
      }
      await expectLater(
        repository(
          (_) => Completer<http.Response>().future,
          timeout: const Duration(milliseconds: 10),
        ).post(draft),
        failsWith(CommentFailureKind.unclear),
      );
    });

    test('ein gestörter Server hat nichts gebucht, ein Gateway weiß es '
        'nicht, und eine unlesbare Antwort ist unklar', () async {
      for (final (int status, CommentFailureKind kind)
          in <(int, CommentFailureKind)>[
            (500, CommentFailureKind.offline),
            (503, CommentFailureKind.offline),
            (502, CommentFailureKind.unclear),
            (504, CommentFailureKind.unclear),
          ]) {
        await expectLater(
          repository(
            (http.Request r) => http.Response('kaputt', status, request: r),
          ).post(draft),
          failsWith(kind),
        );
      }
      await expectLater(
        repository(
          (http.Request r) => reply(r, <String, Object?>{'data': null}),
        ).post(draft),
        failsWith(CommentFailureKind.unclear),
      );
    });

    test('kein Protokoll enthält den Text', () async {
      await expectLater(
        repository(refuse('55000', 'fact archived')).post(draft),
        failsWith(CommentFailureKind.factArchived),
      );
      expect(sink.events, isNotEmpty);
      for (final event in sink.events) {
        expect('${event.name} ${event.attributes}', isNot(contains('Geheim')));
      }
    });
  });

  test('löschen, Herz, Hinweise', () async {
    await repository(
      (http.Request r) => reply(r, <String, Object?>{
        'data': <String, Object?>{'state': 'deleted'},
      }),
    ).delete('c1', operationId: 'op');
    expect(called(), 'delete_comment');
    expect(body(), <String, Object?>{
      'p_comment_id': 'c1',
      'p_operation': 'op',
    });

    calls.clear();
    final LikeState like = await repository(
      (http.Request r) => reply(r, <String, Object?>{
        'data': <String, Object?>{'liked': true, 'like_count': 3},
      }),
    ).setLiked(7, liked: true, operationId: 'op');
    expect(called(), 'set_fact_like');
    expect(body(), <String, Object?>{
      'p_fact_id': 7,
      'p_liked': true,
      'p_operation': 'op',
    });
    expect(like, (isLiked: true, likeCount: 3));
    await expectLater(
      repository(
        refuse('54000', 'any limit'),
      ).setLiked(7, liked: true, operationId: 'op'),
      failsWith(CommentFailureKind.likeLimit),
    );
    await expectLater(
      repository(
        refuse('22023', 'any'),
      ).setLiked(7, liked: true, operationId: 'op'),
      failsWith(CommentFailureKind.factUnavailable),
    );

    calls.clear();
    final CommentNews news = await repository(
      (http.Request r) => reply(r, <String, Object?>{
        'server_time': '2026-12-23T12:00:00+00:00',
        'stories': <Object?>[
          <String, Object?>{'fact_id': 7, 'submission_id': 's1', 'count': 2},
          <String, Object?>{'fact_id': 8, 'submission_id': null, 'count': 0},
        ],
      }),
    ).news();
    expect(called(), 'get_comment_news');
    expect(news.stories, <int, StoryNews>{7: (count: 2, submissionId: 's1')});

    calls.clear();
    await repository(
      (http.Request r) => http.Response('', 204, request: r),
    ).markNewsSeen(7, until: DateTime.utc(2026, 12, 23, 12));
    expect(called(), 'mark_comment_news_seen');
    expect(body(), <String, Object?>{
      'p_fact_id': 7,
      'p_until': '2026-12-23T12:00:00.000Z',
    });
  });

  test('eigene Kommentare mit Titeln, Grund und Notiz', () async {
    final MyCommentsPage page = await repository(
      (http.Request r) => reply(r, <String, Object?>{
        'items': <Object?>[
          <String, Object?>{
            'id': 'c1',
            'fact_id': 7,
            'titles': <String, Object?>{'de': 'Der Turm', 'en': null},
            'text': 'Meiner',
            'state': 'rejected',
            'created_at': '2026-12-23T12:00:00+00:00',
            'reason': 'personal_data',
            'note': 'Bitte ohne Namen.',
          },
          <String, Object?>{
            'id': 'c2',
            'fact_id': 8,
            'titles': null,
            'text': 'Noch einer',
            'state': 'visible',
            'created_at': '2026-12-23T12:00:00+00:00',
          },
        ],
        'next_cursor': null,
      }),
    ).mine();
    expect(called(), 'get_my_comments');
    expect(body(), <String, Object?>{'p_cursor': null, 'p_limit': 20});
    expect(page.items.first.titleIn('en'), 'Der Turm');
    expect(page.items.first.reason, CommentReason.personalData);
    expect(page.items.first.note, 'Bitte ohne Namen.');
    expect(page.items.last.titleIn('de'), isNull);
  });

  group('Prüfseite', () {
    SupabaseCommentReviewRepository review(
      FutureOr<http.Response> Function(http.Request request) onRpc,
    ) => SupabaseCommentReviewRepository(client(onRpc), diagnostics: sink);

    test('liest die Liste', () async {
      final CommentReviewPage page = await review(
        (http.Request r) => reply(r, <String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 'c1',
              'text': null,
              'reported_text': 'So ein Trottel',
              'language': 'de',
              'state': 'deleted',
              'created_at': '2026-12-23T12:00:00+00:00',
              'fact_id': 7,
              'fact_title': 'Der Turm',
              'username': 'anna',
              'hits': <Object?>['trottel'],
              'recent_refusals': 1,
              'open_reports': 2,
            },
          ],
          'next_cursor': 'n',
        }),
      ).queue(CommentQueue.reported);
      expect(called(), 'list_comments_for_review');
      expect(body(), <String, Object?>{
        'p_queue': 'reported',
        'p_cursor': null,
        'p_limit': 50,
      });
      final CommentToReview item = page.items.single;
      expect(item.text, isNull);
      expect(item.reportedText, 'So ein Trottel');
      expect(item.state, CommentState.deleted);
      expect(item.hits, <String>['trottel']);
      expect((item.recentRefusals, item.openReports), (1, 2));
      expect(page.nextCursor, 'n');
    });

    test('entscheidet, und jeder Fehler hat seinen Grund', () async {
      final CommentState state =
          await review(
            (http.Request r) => reply(r, <String, Object?>{
              'data': <String, Object?>{'state': 'rejected'},
            }),
          ).decide(
            'c1',
            CommentDecision.reject,
            operationId: 'op',
            reason: CommentReason.other,
            note: 'Notiz',
          );
      expect(state, CommentState.rejected);
      expect(called(), 'decide_comment');
      expect(body(), <String, Object?>{
        'p_comment_id': 'c1',
        'p_decision': 'reject',
        'p_reason': 'other',
        'p_note': 'Notiz',
        'p_operation': 'op',
      });
      for (final (String code, String message, CommentFailureKind kind)
          in <(String, String, CommentFailureKind)>[
            ('42501', 'x', CommentFailureKind.notAllowed),
            (
              '42501',
              'registered account required',
              CommentFailureKind.notAllowed,
            ),
            ('40001', 'x', CommentFailureKind.conflict),
            ('22023', 'x', CommentFailureKind.invalid),
            ('PGRST202', 'x', CommentFailureKind.notAvailableYet),
          ]) {
        await expectLater(
          review(
            refuse(code, message),
          ).decide('c1', CommentDecision.approve, operationId: 'op'),
          failsWith(kind),
        );
      }
    });
  });
}
