import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die eigenen Kommentare eines Kontos (P129d).
final myCommentsProvider = NotifierProvider.autoDispose
    .family<MyCommentsNotifier, PagedList<MyComment>, String>(
      MyCommentsNotifier.new,
    );

/// Siehe [myCommentsProvider].
class MyCommentsNotifier extends PagedListNotifier<MyComment> {
  /// Erzeugt den Notifier für [account].
  MyCommentsNotifier(this.account);

  /// Wessen Kommentare das sind.
  final String account;

  @override
  Future<MyCommentsPage> fetch(String? cursor) =>
      ref.read(commentRepositoryProvider).mine(cursor: cursor);

  @override
  String idOf(MyComment item) => item.id;
}

/// Welche Kommentare gerade gelöscht werden.
///
/// Nicht `autoDispose`: der Dialog davor hält ihn nicht, und die Kennung eines
/// unklaren Versuchs muss bis zum nächsten stehen bleiben.
final commentDeletionProvider =
    NotifierProvider<CommentDeletionNotifier, Set<String>>(
      CommentDeletionNotifier.new,
    );

/// Siehe [commentDeletionProvider].
class CommentDeletionNotifier extends Notifier<Set<String>> {
  final Map<String, String> _operations = <String, String>{};

  @override
  Set<String> build() => const <String>{};

  /// Löscht [commentId] an der Geschichte [factId]. Liefert, warum es nicht
  /// ging, `null` bei Erfolg.
  Future<CommentFailureKind?> delete(String commentId, int factId) async {
    final String? account = ref.read(commentAccountProvider);
    if (account == null) {
      return CommentFailureKind.accountRequired;
    }
    if (state.contains(commentId)) {
      return null;
    }
    state = <String>{...state, commentId};
    try {
      await ref
          .read(commentRepositoryProvider)
          .delete(
            commentId,
            operationId: _operations.putIfAbsent(
              commentId,
              ref.read(commentOperationIdProvider),
            ),
          );
      _operations.remove(commentId);
      final CommentKey key = (account: account, factId: factId);
      if (ref.exists(commentThreadProvider(key))) {
        ref.read(commentThreadProvider(key).notifier).remove(commentId);
      }
      if (ref.exists(myCommentsProvider(account))) {
        ref.read(myCommentsProvider(account).notifier).remove(commentId);
      }
      return null;
    } on CommentFailure catch (failure) {
      return failure.kind;
    } finally {
      state = <String>{
        for (final String id in state)
          if (id != commentId) id,
      };
    }
  }
}

/// Neue Kommentare unter den Geschichten eines Kontos, Anzahl je Geschichte.
///
/// Leer, solange nichts da ist oder nichts zu holen war: ein Hinweis, der
/// fehlt, ist kein Fehler, den jemand sehen müsste.
final commentNewsProvider = NotifierProvider.autoDispose
    .family<CommentNewsNotifier, Map<int, int>, String>(
      CommentNewsNotifier.new,
    );

/// Siehe [commentNewsProvider].
class CommentNewsNotifier extends Notifier<Map<int, int>> {
  /// Erzeugt den Notifier für [account].
  CommentNewsNotifier(this.account);

  /// Wessen Geschichten.
  final String account;

  int _turn = 0;
  DateTime? _hiddenSince;

  @override
  Map<int, int> build() {
    ref.listen(appForegroundProvider, (_, bool isShown) {
      final DateTime now = ref.read(commentClockProvider)();
      final DateTime? since = _hiddenSince;
      _hiddenSince = isShown ? null : now;
      if (isShown &&
          since != null &&
          now.difference(since) > commentsStaleAfter) {
        unawaited(reload());
      }
    });
    unawaited(Future<void>.microtask(reload));
    return const <int, int>{};
  }

  /// Fragt noch einmal nach.
  Future<void> reload() async {
    if (!ref.mounted) {
      return;
    }
    final int turn = ++_turn;
    try {
      final CommentNews news = await ref.read(commentRepositoryProvider).news();
      if (ref.mounted && turn == _turn) {
        state = news.counts;
      }
    } on CommentFailure {
      // Bleibt, wie es ist.
    }
  }

  /// Alles bis [until] an [factId] ist gesehen.
  Future<void> markSeen(int factId, DateTime until) async {
    if (!state.containsKey(factId)) {
      return;
    }
    // Eine Antwort, die noch unterwegs ist, weiß davon nichts.
    _turn++;
    state = <int, int>{
      for (final MapEntry<int, int> e in state.entries)
        if (e.key != factId) e.key: e.value,
    };
    try {
      await ref
          .read(commentRepositoryProvider)
          .markNewsSeen(factId, until: until);
    } on CommentFailure {
      // Der Hinweis kommt beim nächsten Laden wieder.
    }
  }
}
