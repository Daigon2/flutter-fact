import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Welche Liste der Prüfseite, für welches Konto.
typedef CommentReviewKey = ({String account, CommentQueue queue});

/// Eine Liste der Prüfseite (P129e).
final commentReviewProvider = NotifierProvider.autoDispose
    .family<
      CommentReviewNotifier,
      PagedList<CommentToReview>,
      CommentReviewKey
    >(CommentReviewNotifier.new);

/// Siehe [commentReviewProvider].
class CommentReviewNotifier extends PagedListNotifier<CommentToReview> {
  /// Erzeugt den Notifier.
  CommentReviewNotifier(this.key);

  /// Konto und Liste.
  final CommentReviewKey key;

  @override
  Future<CommentReviewPage> fetch(String? cursor) => ref
      .read(commentReviewRepositoryProvider)
      .queue(key.queue, cursor: cursor);

  @override
  String idOf(CommentToReview item) => item.id;
}

/// Über welche Kommentare gerade entschieden wird.
final commentDecisionProvider =
    NotifierProvider<CommentDecisionNotifier, Set<String>>(
      CommentDecisionNotifier.new,
    );

/// Siehe [commentDecisionProvider].
class CommentDecisionNotifier extends Notifier<Set<String>> {
  /// Kennungen unklarer Versuche. Nur für genau dieselbe Entscheidung: mit
  /// anderem Inhalt lehnt der Server eine benutzte Kennung ab.
  final Map<String, String> _operations = <String, String>{};

  @override
  Set<String> build() => const <String>{};

  /// Entscheidet und lädt die Listen neu, wenn jemand schneller war.
  Future<CommentFailureKind?> decide(
    CommentReviewKey key,
    String commentId,
    CommentDecision decision, {
    CommentReason? reason,
    String? note,
  }) async {
    if (state.contains(commentId)) {
      return null;
    }
    state = <String>{...state, commentId};
    final String cleanNote = note?.trim() ?? '';
    final String attempt =
        '$commentId|${decision.name}|${reason?.wireName}|$cleanNote';
    try {
      await ref
          .read(commentReviewRepositoryProvider)
          .decide(
            commentId,
            decision,
            operationId: _operations.putIfAbsent(
              attempt,
              ref.read(commentOperationIdProvider),
            ),
            reason: reason,
            note: cleanNote.isEmpty ? null : cleanNote,
          );
      _operations.remove(attempt);
      for (final CommentQueue queue in CommentQueue.values) {
        final CommentReviewKey each = (account: key.account, queue: queue);
        if (!ref.exists(commentReviewProvider(each))) {
          continue;
        }
        final CommentReviewNotifier list = ref.read(
          commentReviewProvider(each).notifier,
        );
        if (queue == key.queue) {
          list.remove(commentId);
        } else {
          await list.reload();
        }
      }
      return null;
    } on CommentFailure catch (failure) {
      if (failure.kind == CommentFailureKind.conflict &&
          ref.exists(commentReviewProvider(key))) {
        await ref.read(commentReviewProvider(key).notifier).reload();
      }
      return failure.kind;
    } finally {
      state = <String>{
        for (final String id in state)
          if (id != commentId) id,
      };
    }
  }
}
