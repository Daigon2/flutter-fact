/// Was zu Kommentaren und Herzen am Gerät liegt (P129b, P129c).
///
/// Fremde Kommentare liegen dort nie: sonst überlebten gelöschte und
/// blockierte.
library;

/// So viele Entwürfe hebt das Gerät je Konto auf, danach fällt der älteste weg.
const int commentDraftsKept = 20;

/// Ein angefangener Kommentar.
final class StoredCommentDraft {
  /// Erzeugt den Entwurf.
  const StoredCommentDraft({
    required this.factId,
    required this.text,
    this.sent,
  });

  /// Zu welcher Geschichte.
  final int factId;

  /// Was im Feld steht.
  final String text;

  /// Gesetzt, sobald er hinausging und keine klare Antwort da ist. Dann wird
  /// genau das noch einmal gesendet.
  final SentComment? sent;
}

/// Was schon einmal hinausging: aufgeräumter Text, Sprache und Kennung.
typedef SentComment = ({String text, String languageCode, String operationId});

/// Die Entwürfe je Konto, `null` für den Gast.
abstract interface class CommentDraftStore {
  /// Alle, der älteste zuerst.
  List<StoredCommentDraft> read(String? account);

  /// Ersetzt sie; leer entfernt sie.
  Future<void> write(String? account, List<StoredCommentDraft> drafts);
}

/// [drafts] mit [draft] am Ende, oder ohne ihn, wenn er leer ist. Höchstens
/// [commentDraftsKept].
///
/// Ein Entwurf, dessen Ausgang offen ist, fällt zuletzt: nur mit seiner
/// Kennung lässt sich klären, ob er angekommen ist.
List<StoredCommentDraft> withCommentDraft(
  List<StoredCommentDraft> drafts,
  StoredCommentDraft draft,
) {
  final List<StoredCommentDraft> next = <StoredCommentDraft>[
    for (final StoredCommentDraft other in drafts)
      if (other.factId != draft.factId) other,
    if (draft.text.trim().isNotEmpty || draft.sent != null) draft,
  ];
  while (next.length > commentDraftsKept) {
    final int oldest = next.indexWhere(
      (StoredCommentDraft d) => d.sent == null,
    );
    next.removeAt(oldest < 0 ? 0 : oldest);
  }
  return next;
}

/// Im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryCommentDraftStore implements CommentDraftStore {
  final Map<String?, List<StoredCommentDraft>> _drafts =
      <String?, List<StoredCommentDraft>>{};

  @override
  List<StoredCommentDraft> read(String? account) =>
      _drafts[account] ?? const <StoredCommentDraft>[];

  @override
  Future<void> write(String? account, List<StoredCommentDraft> drafts) async =>
      _drafts[account] = drafts;
}

/// Die Herzen des Gastes. Ein Konto hat hier nichts, dort zählt der Server.
abstract interface class GuestLikeStore {
  /// Alle, das älteste zuerst.
  List<int> read();

  /// Ersetzt sie.
  Future<void> write(List<int> factIds);
}

/// Im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryGuestLikeStore implements GuestLikeStore {
  /// Erzeugt den Speicher mit [_likes].
  InMemoryGuestLikeStore([this._likes = const <int>[]]);

  List<int> _likes;

  @override
  List<int> read() => _likes;

  @override
  Future<void> write(List<int> factIds) async => _likes = factIds;
}
