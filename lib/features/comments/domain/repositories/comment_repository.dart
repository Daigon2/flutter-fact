import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';

/// Der Server-Vertrag für Kommentare und Herzen (P129a).
///
/// Alle Methoden werfen [CommentFailure]. Wer nach
/// [CommentFailureKind.unclear] noch einmal sendet, nimmt dieselbe Kennung:
/// der Server antwortet dann mit dem ersten Ergebnis.
abstract interface class CommentRepository {
  /// Sichtbare Kommentare zu [factId], neueste zuerst. Auch für Gäste.
  Future<CommentPage> page(int factId, {String? cursor, int limit = 20});

  /// Schreibt einen Kommentar.
  Future<PostedComment> post(CommentDraft draft);

  /// Löscht einen eigenen. Ist er schon weg, gilt das als Erfolg.
  Future<void> delete(String commentId, {required String operationId});

  /// Gibt ein Herz oder nimmt es weg.
  Future<LikeState> setLiked(
    int factId, {
    required bool liked,
    required String operationId,
  });

  /// Die eigenen, neueste zuerst.
  Future<MyCommentsPage> mine({String? cursor});

  /// Neue Kommentare unter den eigenen Geschichten.
  Future<CommentNews> news();

  /// Alles bis [until] an [factId] ist gesehen.
  Future<void> markNewsSeen(int factId, {required DateTime until});
}

/// Der Standard, solange die Komposition keinen Adapter einsetzt: wie ein
/// Server ohne die Funktionen, und ohne eine einzige Anfrage.
const CommentRepository unavailableCommentRepository =
    _UnavailableCommentRepository();

class _UnavailableCommentRepository implements CommentRepository {
  const _UnavailableCommentRepository();

  static const CommentFailure _failure = CommentFailure(
    CommentFailureKind.notAvailableYet,
    code: 'comment_repository_not_configured',
  );

  @override
  Future<CommentPage> page(
    int factId, {
    String? cursor,
    int limit = 20,
  }) async => throw _failure;

  @override
  Future<PostedComment> post(CommentDraft draft) async => throw _failure;

  @override
  Future<void> delete(String commentId, {required String operationId}) async =>
      throw _failure;

  @override
  Future<LikeState> setLiked(
    int factId, {
    required bool liked,
    required String operationId,
  }) async => throw _failure;

  @override
  Future<MyCommentsPage> mine({String? cursor}) async => throw _failure;

  @override
  Future<CommentNews> news() async => throw _failure;

  @override
  Future<void> markNewsSeen(int factId, {required DateTime until}) async =>
      throw _failure;
}
