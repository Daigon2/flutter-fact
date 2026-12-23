import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/comments/data/comment_calls.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter der Prüfseite auf `list_comments_for_review` und
/// `decide_comment` (P129e).
class SupabaseCommentReviewRepository implements CommentReviewRepository {
  /// Erzeugt den Adapter.
  SupabaseCommentReviewRepository(
    SupabaseClient client, {
    DiagnosticSink diagnostics = const SilentDiagnosticSink(),
    Duration timeout = const Duration(seconds: 15),
  }) : _calls = CommentCalls(client, diagnostics, timeout);

  /// Wie viele Kommentare eine Anfrage holt.
  static const int pageSize = 50;

  final CommentCalls _calls;

  @override
  Future<CommentReviewPage> queue(CommentQueue queue, {String? cursor}) =>
      _guarded(
        () => _calls.call(
          'list_comments_for_review',
          <String, dynamic>{
            'p_queue': queue.name,
            'p_cursor': cursor,
            'p_limit': pageSize,
          },
          writes: false,
          read: (Object? answer) => switch (answer) {
            {'items': final Object? items} => (
              items: _calls.rows(items, _itemFrom),
              nextCursor: switch (answer) {
                {'next_cursor': final String cursor} => cursor,
                _ => null,
              },
            ),
            _ => throw const FormatException('queue'),
          },
        ),
      );

  @override
  Future<CommentState> decide(
    String commentId,
    CommentDecision decision, {
    required String operationId,
    CommentReason? reason,
    String? note,
  }) => _guarded(
    () => _calls.call(
      'decide_comment',
      <String, dynamic>{
        'p_comment_id': commentId,
        'p_decision': decision.name,
        'p_reason': reason?.wireName,
        'p_note': note,
        'p_operation': operationId,
      },
      writes: true,
      read: (Object? answer) => switch (answer) {
        {'data': {'state': final String state}} => CommentState.ofName(state),
        _ => throw const FormatException('decided'),
      },
    ),
  );

  /// Hier ist „kein Konto“ dasselbe wie „ohne Rolle“.
  static Future<T> _guarded<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on CommentFailure catch (failure) {
      if (failure.kind == CommentFailureKind.accountRequired) {
        throw CommentFailure(CommentFailureKind.notAllowed, code: failure.code);
      }
      rethrow;
    }
  }

  static CommentToReview? _itemFrom(Object? row) {
    if (row case {
      'id': final String id,
      'text': final String? text,
      'language': final String language,
      'state': final Object? state,
      'created_at': final Object? time,
      'fact_id': final int factId,
    }) {
      final DateTime? createdAt = CommentCalls.timeOf(time);
      return createdAt == null
          ? null
          : CommentToReview(
              id: id,
              text: text,
              reportedText: CommentCalls.textOf(row['reported_text']),
              languageCode: language,
              state: CommentState.ofName(state),
              createdAt: createdAt,
              factId: factId,
              factTitle: CommentCalls.textOf(row['fact_title']),
              username: CommentCalls.textOf(row['username']),
              hits: switch (row['hits']) {
                final List<Object?> hits =>
                  hits
                      .whereType<String>()
                      .where((String hit) => hit.isNotEmpty)
                      .toList(),
                _ => const <String>[],
              },
              recentRefusals: _countFrom(row['recent_refusals']),
              openReports: _countFrom(row['open_reports']),
            );
    }
    return null;
  }

  static int _countFrom(Object? value) => value is int ? value : 0;
}
