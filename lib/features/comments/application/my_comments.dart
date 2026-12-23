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
