import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/comments/application/comment_news.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was unter einer Geschichte steht.
final class CommentThread {
  /// Erzeugt den Stand.
  const CommentThread({
    this.page,
    this.mine = const <Comment>[],
    this.items = const <Comment>[],
    this.commentCount = 0,
    this.like = (isLiked: false, likeCount: 0),
    this.nextCursor,
    this.isLoading = false,
    this.failure,
    this.isLoadingMore = false,
    this.moreFailed = false,
  });

  /// Die zuletzt geladene erste Seite, `null` davor.
  final CommentPage? page;

  /// Eigene, die nur die Person selbst sieht.
  final List<Comment> mine;

  /// Alle geladenen sichtbaren, neueste zuerst.
  final List<Comment> items;

  /// Wie viele zu öffnen sind.
  final int commentCount;

  /// Das Herz, wie der Server es kennt.
  final LikeState like;

  /// Zeiger auf ältere, `null` am Ende.
  final String? nextCursor;

  /// Ob die erste Seite lädt.
  final bool isLoading;

  /// Warum die erste Seite fehlt.
  final CommentFailureKind? failure;

  /// Ob ältere laden.
  final bool isLoadingMore;

  /// Ob ältere nicht zu laden waren.
  final bool moreFailed;

  /// Ob hier gar nichts stehen soll: der Server kennt die Funktion oder die
  /// Geschichte nicht. Kein Fehler, den jemand sehen müsste.
  bool get isMissing =>
      failure == CommentFailureKind.notAvailableYet ||
      failure == CommentFailureKind.factUnavailable ||
      failure == CommentFailureKind.disabled;

  CommentThread _with({
    List<Comment>? mine,
    List<Comment>? items,
    int? commentCount,
    LikeState? like,
    ({String? cursor})? next,
    bool? isLoading,
    bool? isLoadingMore,
    bool? moreFailed,
  }) => CommentThread(
    page: page,
    mine: mine ?? this.mine,
    items: items ?? this.items,
    commentCount: commentCount ?? this.commentCount,
    like: like ?? this.like,
    nextCursor: next == null ? nextCursor : next.cursor,
    isLoading: isLoading ?? this.isLoading,
    failure: failure,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
  );
}

/// Die Kommentare zu einer Geschichte, wie ein Konto sie sieht.
final commentThreadProvider = NotifierProvider.autoDispose
    .family<CommentThreadNotifier, CommentThread, CommentKey>(
      CommentThreadNotifier.new,
    );

/// Siehe [commentThreadProvider].
class CommentThreadNotifier extends Notifier<CommentThread> {
  /// Erzeugt den Notifier.
  CommentThreadNotifier(this.key);

  /// Konto und Geschichte.
  final CommentKey key;

  /// Der wievielte Ladevorgang läuft. Nur der letzte zählt.
  int _turn = 0;

  /// Wie oft sich das Herz hier änderte. Eine Seite, die davor losging, kennt
  /// es noch nicht.
  int _likes = 0;

  DateTime? _hiddenSince;

  CommentRepository get _repository => ref.read(commentRepositoryProvider);

  @override
  CommentThread build() {
    ref
      ..listen(commentReloadsProvider, (_, _) => unawaited(reload()))
      ..listen(commentCollectionSyncingProvider, (bool? before, bool now) {
        if ((before ?? false) && !now && _isWaitingForCollection) {
          unawaited(reload());
        }
      })
      ..listen(appForegroundProvider, (_, bool isShown) {
        final DateTime now = ref.read(commentClockProvider)();
        final DateTime? since = _hiddenSince;
        _hiddenSince = isShown ? null : now;
        if (isShown &&
            since != null &&
            now.difference(since) > commentsStaleAfter) {
          unawaited(reload());
        }
      });
    unawaited(Future<void>.microtask(_load));
    return const CommentThread(isLoading: true);
  }

  bool get _isWaitingForCollection =>
      state.page?.permission.refusal == CommentFailureKind.notCollected;

  /// Lädt die erste Seite neu. Was schon dasteht, bleibt bis dahin stehen, und
  /// auch danach, wenn es nicht klappt.
  Future<void> reload() async {
    if (!ref.mounted) {
      return;
    }
    state = state.page == null
        ? const CommentThread(isLoading: true)
        : state._with(isLoading: true);
    await _load();
  }

  Future<void> _load() async {
    if (!ref.mounted) {
      return;
    }
    final int turn = ++_turn;
    final int likes = _likes;
    try {
      final CommentPage page = await _repository.page(key.factId);
      if (!ref.mounted || turn != _turn) {
        return;
      }
      state = CommentThread(
        page: page,
        mine: page.mine,
        items: page.items,
        commentCount: page.commentCount,
        like: likes == _likes
            ? (isLiked: page.isLiked, likeCount: page.likeCount)
            : state.like,
        nextCursor: page.nextCursor,
      );
      _tellSeen(page);
    } on CommentFailure catch (failure) {
      if (!ref.mounted || turn != _turn) {
        return;
      }
      final CommentThread failed = CommentThread(failure: failure.kind);
      state = state.page == null || failed.isMissing
          ? failed
          // Ältere, die gerade kamen, hat dieser Versuch verdrängt.
          : state._with(isLoading: false, isLoadingMore: false);
    }
  }

  /// Wer die Geschichte öffnet, hat ihre neuen Kommentare gesehen, gleich auf
  /// welcher Seite.
  void _tellSeen(CommentPage page) {
    final String? account = key.account;
    if (account != null &&
        page.commentsEnabled &&
        ref.exists(commentNewsProvider(account))) {
      unawaited(
        ref
            .read(commentNewsProvider(account).notifier)
            .markSeen(key.factId, page.serverTime),
      );
    }
  }

  /// Lädt die nächsten älteren dazu.
  Future<void> loadMore() async {
    final String? cursor = state.nextCursor;
    if (cursor == null || state.isLoadingMore || state.isLoading) {
      return;
    }
    final int turn = _turn;
    state = state._with(isLoadingMore: true, moreFailed: false);
    try {
      final CommentPage page = await _repository.page(
        key.factId,
        cursor: cursor,
      );
      if (!ref.mounted || turn != _turn) {
        return;
      }
      final Set<String> known = <String>{
        for (final Comment c in state.items) c.id,
      };
      state = state._with(
        items: <Comment>[
          ...state.items,
          for (final Comment c in page.items)
            if (known.add(c.id)) c,
        ],
        next: (cursor: page.nextCursor),
        isLoadingMore: false,
      );
    } on CommentFailure {
      if (ref.mounted && turn == _turn) {
        state = state._with(isLoadingMore: false, moreFailed: true);
      }
    }
  }

  /// Stellt einen gerade abgeschickten nach oben und holt danach den Stand des
  /// Servers.
  void addOwn(Comment comment) {
    if (!ref.mounted) {
      return;
    }
    // Eine Seite, die noch unterwegs ist, kennt ihn nicht.
    _turn++;
    final bool isVisible = comment.state == CommentState.visible;
    state = state._with(
      mine: isVisible ? null : <Comment>[comment, ...state.mine],
      items: isVisible ? <Comment>[comment, ...state.items] : null,
      commentCount: state.commentCount + (isVisible ? 1 : 0),
      isLoadingMore: false,
    );
    unawaited(reload());
  }

  /// Nimmt einen gelöschten heraus.
  void remove(String commentId) {
    if (!ref.mounted) {
      return;
    }
    _turn++;
    final bool wasVisible = state.items.any((Comment c) => c.id == commentId);
    List<Comment> without(List<Comment> all) => <Comment>[
      for (final Comment c in all)
        if (c.id != commentId) c,
    ];
    state = state._with(
      mine: without(state.mine),
      items: without(state.items),
      commentCount: state.commentCount - (wasVisible ? 1 : 0),
      isLoadingMore: false,
    );
    unawaited(reload());
  }

  /// Übernimmt, was der Server zum Herzen bestätigt hat.
  void applyLike(LikeState like) {
    if (ref.mounted) {
      _likes++;
      state = state._with(like: like);
    }
  }
}
