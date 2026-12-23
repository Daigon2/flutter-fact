import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/comments/data/comment_calls.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf die vorgeschlagenen Funktionen aus
/// `docs/rebuild/nv1-kommentare-und-guide.md`, Abschnitt 5 (D48).
///
/// Solange sie auf dem Server fehlen, antwortet PostgREST mit `PGRST202`, und
/// jeder Aufruf endet als [CommentFailureKind.notAvailableYet].
class SupabaseCommentRepository implements CommentRepository {
  /// Erzeugt den Adapter.
  SupabaseCommentRepository(
    SupabaseClient client, {
    DiagnosticSink diagnostics = const SilentDiagnosticSink(),
    Duration timeout = const Duration(seconds: 15),
  }) : _calls = CommentCalls(client, diagnostics, timeout);

  /// Wie viele eigene Kommentare eine Anfrage holt.
  static const int minePageSize = 20;

  final CommentCalls _calls;

  @override
  Future<CommentPage> page(int factId, {String? cursor, int limit = 20}) =>
      _calls.call(
        'get_fact_comments',
        <String, dynamic>{
          'p_fact_id': factId,
          'p_cursor': cursor,
          'p_limit': limit,
        },
        writes: false,
        // Mit Zeiger kann auch der Zeiger gemeint sein.
        onBadValue: cursor == null
            ? CommentFailureKind.factUnavailable
            : CommentFailureKind.invalid,
        read: _pageFrom,
      );

  CommentPage _pageFrom(Object? answer) {
    if (answer case {
      'comments_enabled': final bool commentsEnabled,
      'likes_enabled': final bool likesEnabled,
      'server_time': final Object? serverTime,
      'comment_count': final int commentCount,
      'like_count': final int likeCount,
      'liked': final bool isLiked,
      'can_comment': final Object? permission,
      'mine': final Object? mine,
      'items': final Object? items,
    }) {
      return CommentPage(
        commentsEnabled: commentsEnabled,
        likesEnabled: likesEnabled,
        serverTime: _requiredTime(serverTime),
        commentCount: commentCount,
        likeCount: likeCount,
        isLiked: isLiked,
        permission: _permissionFrom(permission),
        // Fehlt die Angabe, verspricht die App keine Coins.
        coinsPossible: answer['coins_possible'] == true,
        mine: _calls.rows(mine, _commentFrom),
        items: _calls.rows(items, _commentFrom),
        nextCursor: _cursorFrom(answer),
      );
    }
    throw const FormatException('page');
  }

  @override
  Future<PostedComment> post(CommentDraft draft) => _calls.call(
    'post_comment',
    <String, dynamic>{
      'p_fact_id': draft.factId,
      'p_text': draft.text,
      'p_language': draft.languageCode,
      'p_operation': draft.operationId,
    },
    writes: true,
    read: (Object? answer) => switch (answer) {
      {'data': {'comment_id': final String id, 'state': final Object? state}} &&
          {'data': final Map<Object?, Object?> data} =>
        PostedComment(
          id: id,
          state: CommentState.ofName(state),
          creditedCoins: switch (data['credited_coins']) {
            final int coins => coins,
            _ => 0,
          },
          coinBalance: switch (data['coin_balance']) {
            final int balance => balance,
            _ => null,
          },
        ),
      _ => throw const FormatException('posted'),
    },
  );

  @override
  Future<void> delete(String commentId, {required String operationId}) =>
      _calls.call(
        'delete_comment',
        <String, dynamic>{
          'p_comment_id': commentId,
          'p_operation': operationId,
        },
        writes: true,
        read: (Object? answer) => switch (answer) {
          {'data': {'state': 'deleted'}} => null,
          _ => throw const FormatException('deleted'),
        },
      );

  @override
  Future<LikeState> setLiked(
    int factId, {
    required bool liked,
    required String operationId,
  }) => _calls.call(
    'set_fact_like',
    <String, dynamic>{
      'p_fact_id': factId,
      'p_liked': liked,
      'p_operation': operationId,
    },
    writes: true,
    onBadValue: CommentFailureKind.factUnavailable,
    onLimit: CommentFailureKind.likeLimit,
    read: (Object? answer) => switch (answer) {
      {'data': {'liked': final bool isLiked, 'like_count': final int count}} =>
        (isLiked: isLiked, likeCount: count),
      _ => throw const FormatException('liked'),
    },
  );

  @override
  Future<MyCommentsPage> mine({String? cursor}) => _calls.call(
    'get_my_comments',
    <String, dynamic>{'p_cursor': cursor, 'p_limit': minePageSize},
    writes: false,
    read: (Object? answer) => switch (answer) {
      {'items': final Object? items} => (
        items: _calls.rows(items, _myCommentFrom),
        nextCursor: _cursorFrom(answer),
      ),
      _ => throw const FormatException('mine'),
    },
  );

  @override
  Future<CommentNews> news() => _calls.call(
    'get_comment_news',
    const <String, dynamic>{},
    writes: false,
    read: (Object? answer) => switch (answer) {
      {'server_time': final Object? time, 'stories': final Object? stories} =>
        CommentNews(
          serverTime: _requiredTime(time),
          stories: Map<int, StoryNews>.fromEntries(
            _calls
                .rows(stories, _newsFrom)
                .where(
                  (MapEntry<int, StoryNews> story) => story.value.count > 0,
                ),
          ),
        ),
      _ => throw const FormatException('news'),
    },
  );

  @override
  Future<void> markNewsSeen(int factId, {required DateTime until}) =>
      _calls.call(
        'mark_comment_news_seen',
        <String, dynamic>{
          'p_fact_id': factId,
          'p_until': until.toUtc().toIso8601String(),
        },
        writes: true,
        read: (_) {},
      );

  static DateTime _requiredTime(Object? value) =>
      CommentCalls.timeOf(value) ?? (throw const FormatException('time'));

  static String? _cursorFrom(Object? answer) => switch (answer) {
    {'next_cursor': final String cursor} => cursor,
    _ => null,
  };

  static CommentPermission _permissionFrom(Object? value) => switch (value) {
    {'ok': true} => const CommentPermission.granted(),
    {'ok': false, 'reason': final Object? reason} => CommentPermission.refused(
      // Einen Grund, den diese App nicht kennt, nennt sie nicht falsch.
      CommentFailureKind.ofName(reason) ?? CommentFailureKind.invalid,
      until: CommentCalls.timeOf(value['until']),
    ),
    _ => throw const FormatException('can_comment'),
  };

  static Comment? _commentFrom(Object? row) {
    if (row case {
      'id': final String id,
      'text': final String text,
      'language': final String language,
      'state': final Object? state,
      'created_at': final Object? createdAt,
      'is_mine': final bool isMine,
    }) {
      final DateTime? shownAt =
          CommentCalls.timeOf(row['visible_at']) ??
          CommentCalls.timeOf(createdAt);
      return shownAt == null
          ? null
          : Comment(
              id: id,
              text: text,
              languageCode: language,
              state: CommentState.ofName(state),
              shownAt: shownAt,
              isMine: isMine,
              username: CommentCalls.textOf(row['username']),
              isAuthor: row['is_author'] == true,
              reason: CommentReason.ofName(row['reason']),
              note: CommentCalls.textOf(row['note']),
            );
    }
    return null;
  }

  static MyComment? _myCommentFrom(Object? row) {
    if (row case {
      'id': final String id,
      'fact_id': final int factId,
      'text': final String text,
      'state': final Object? state,
      'created_at': final Object? time,
    }) {
      final DateTime? createdAt = CommentCalls.timeOf(time);
      return createdAt == null
          ? null
          : MyComment(
              id: id,
              factId: factId,
              titles: switch (row['titles']) {
                final Map<Object?, Object?> titles => <String, String>{
                  for (final MapEntry<Object?, Object?> title in titles.entries)
                    if ((title.key, title.value) case (
                      final String language,
                      final String text,
                    ) when text.isNotEmpty)
                      language: text,
                },
                _ => const <String, String>{},
              },
              text: text,
              state: CommentState.ofName(state),
              createdAt: createdAt,
              reason: CommentReason.ofName(row['reason']),
              note: CommentCalls.textOf(row['note']),
            );
    }
    return null;
  }

  static MapEntry<int, StoryNews>? _newsFrom(Object? row) => switch (row) {
    {'fact_id': final int factId, 'count': final int count} => MapEntry(
      factId,
      (count: count, submissionId: CommentCalls.textOf(row['submission_id'])),
    ),
    _ => null,
  };
}
