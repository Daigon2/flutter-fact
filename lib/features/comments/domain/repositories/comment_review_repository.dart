import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';

/// Höchstlänge der Notiz an die Person, in Codepunkten.
const int commentNoteMaxLength = 500;

/// Die Listen der Prüfseite.
enum CommentQueue {
  /// Wartende.
  pending,

  /// Gemeldete.
  reported,

  /// Sichtbar, aber noch von niemandem angesehen.
  unchecked,

  /// Abgelehnt oder entfernt, neueste zuerst. Ohne sie käme nach einem
  /// Widerspruch niemand mehr an den Kommentar heran.
  refused,
}

/// Was die Moderation entscheidet.
enum CommentDecision {
  /// Freigeben.
  approve,

  /// Ablehnen, mit Grund.
  reject,

  /// Entfernen, mit Grund.
  remove,

  /// Nach einem Widerspruch wieder zeigen.
  restore,

  /// Angesehen, bleibt stehen.
  check;

  /// Ob die Person erfährt, warum.
  bool get needsReason => this == reject || this == remove;
}

/// Ein Kommentar auf der Prüfseite.
final class CommentToReview {
  /// Erzeugt den Eintrag.
  const CommentToReview({
    required this.id,
    required this.text,
    required this.languageCode,
    required this.state,
    required this.createdAt,
    required this.factId,
    required this.factTitle,
    required this.username,
    required this.hits,
    required this.recentRefusals,
    required this.openReports,
    this.reportedText,
  });

  /// Die Kennung.
  final String id;

  /// Der Text, `null`, wenn die Person ihn inzwischen gelöscht hat.
  final String? text;

  /// Die Abschrift aus der Meldung, falls es eine gibt.
  final String? reportedText;

  /// Die Sprache.
  final String languageCode;

  /// Der Zustand.
  final CommentState state;

  /// Wann er geschrieben wurde.
  final DateTime createdAt;

  /// Zu welcher Geschichte.
  final int factId;

  /// Ihr Titel, `null`, wenn es keinen gibt.
  final String? factTitle;

  /// Der Benutzername, auch wenn er für alle anderen ausgeblendet ist.
  final String? username;

  /// Wörter aus der Prüfliste, die im Text stehen.
  final List<String> hits;

  /// Ablehnungen dieses Kontos in den letzten 90 Tagen.
  final int recentRefusals;

  /// Offene Meldungen zu diesem Kommentar.
  final int openReports;
}

/// Eine Seite der Prüfliste.
typedef CommentReviewPage = ({List<CommentToReview> items, String? nextCursor});

/// Der Server-Vertrag für die Prüfseite, getrennt vom Alltag (P129e).
///
/// Alle Methoden werfen [CommentFailure], ohne Rolle
/// [CommentFailureKind.notAllowed].
abstract interface class CommentReviewRepository {
  /// Eine Seite der Liste [queue].
  Future<CommentReviewPage> queue(CommentQueue queue, {String? cursor});

  /// Entscheidet. [note] liest die Person.
  Future<CommentState> decide(
    String commentId,
    CommentDecision decision, {
    required String operationId,
    CommentReason? reason,
    String? note,
  });
}

/// Der Standard ohne Adapter, siehe `unavailableCommentRepository`.
const CommentReviewRepository unavailableCommentReviewRepository =
    _UnavailableCommentReviewRepository();

class _UnavailableCommentReviewRepository implements CommentReviewRepository {
  const _UnavailableCommentReviewRepository();

  static const CommentFailure _failure = CommentFailure(
    CommentFailureKind.notAvailableYet,
    code: 'comment_review_repository_not_configured',
  );

  @override
  Future<CommentReviewPage> queue(CommentQueue queue, {String? cursor}) async =>
      throw _failure;

  @override
  Future<CommentState> decide(
    String commentId,
    CommentDecision decision, {
    required String operationId,
    CommentReason? reason,
    String? note,
  }) async => throw _failure;
}
