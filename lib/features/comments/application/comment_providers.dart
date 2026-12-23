/// Was die Kommentare von außen brauchen (P129).
///
/// `comments` kennt weder `identity` noch `collection` noch `progression`; die
/// Komposition in `lib/app/comments/` setzt die Antworten ein.
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/comments/domain/comment_device_stores.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wer länger weg war, bekommt die erste Seite neu.
const Duration commentsStaleAfter = Duration(minutes: 5);

/// Der Weg zum Server. Ohne Schalter bleibt der untätige Standard stehen, der
/// keine einzige Anfrage stellt.
final commentRepositoryProvider = Provider<CommentRepository>(
  (ref) => unavailableCommentRepository,
);

/// Der Weg zur Prüfseite.
final commentReviewRepositoryProvider = Provider<CommentReviewRepository>(
  (ref) => unavailableCommentReviewRepository,
);

/// Das angemeldete Konto, `null` für einen Gast.
final commentAccountProvider = Provider<String?>((ref) => null);

/// Der eigene Benutzername, solange er bekannt ist.
final commentOwnNameProvider = Provider<String?>((ref) => null);

/// Entwürfe am Gerät.
final commentDraftStoreProvider = Provider<CommentDraftStore>(
  (ref) => InMemoryCommentDraftStore(),
);

/// Die Herzen des Gastes am Gerät.
final guestLikeStoreProvider = Provider<GuestLikeStore>(
  (ref) => InMemoryGuestLikeStore(),
);

/// Ob die Geschichte in der Sammlung am Gerät steht. Der Server erfährt davon
/// erst beim Abgleich.
final commentCollectedHereProvider = Provider.family<bool, int>(
  (ref, int factId) => false,
);

/// Ob die Sammlung gerade abgeglichen wird.
final commentCollectionSyncingProvider = Provider<bool>((ref) => false);

/// Stößt den Abgleich der Sammlung noch einmal an.
final commentResyncProvider = Provider<void Function()>((ref) => () {});

/// Übernimmt den neuen Coin-Stand eines Kontos. `null` heißt: neu laden.
final commentCoinsProvider =
    Provider<void Function(String account, int? coins)>(
      (ref) => (String account, int? coins) {},
    );

/// Erzeugt die Kennungen.
final commentOperationIdProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Die Uhr des Geräts, nur für die Dauer im Hintergrund.
final commentClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Zählt hoch, wenn offene Listen neu laden sollen.
final commentReloadsProvider = NotifierProvider<CommentReloads, int>(
  CommentReloads.new,
);

/// Siehe [commentReloadsProvider].
class CommentReloads extends Notifier<int> {
  @override
  int build() => 0;

  /// Alle offenen Listen laden im Hintergrund neu.
  void request() => state++;
}

/// Wessen Sicht auf welche Geschichte. Das Konto gehört in den Schlüssel: sonst
/// sähe B nach einem Wechsel kurz, was für A galt (E-100).
typedef CommentKey = ({String? account, int factId});
