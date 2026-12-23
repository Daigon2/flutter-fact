import 'dart:async';

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_device_stores.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/comment_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Was im Feld steht und was damit gerade geschieht.
final class CommentComposer {
  /// Erzeugt den Stand.
  const CommentComposer({
    this.text = '',
    this.sent,
    this.isSending = false,
    this.failure,
    this.posted,
  });

  /// Der Text im Feld.
  final String text;

  /// Was hinausging, solange der Ausgang offen ist.
  final SentComment? sent;

  /// Ob gerade eine Anfrage läuft.
  final bool isSending;

  /// Warum es zuletzt nicht ging. Weg, sobald jemand weiterschreibt.
  final CommentFailure? failure;

  /// Was zuletzt hinausging.
  final PostedComment? posted;

  /// Ob erst geklärt sein muss, ob der Text ankam.
  bool get isUnclear => sent != null && !isSending;

  /// Ob der Text gerade nicht zu ändern ist.
  bool get isLocked => sent != null || isSending;
}

/// Das Feld unter einer Geschichte, je Konto. `null` als Konto ist der Gast.
final commentComposerProvider = NotifierProvider.autoDispose
    .family<CommentComposerNotifier, CommentComposer, CommentKey>(
      CommentComposerNotifier.new,
    );

/// Siehe [commentComposerProvider].
class CommentComposerNotifier extends Notifier<CommentComposer> {
  /// Erzeugt den Notifier.
  CommentComposerNotifier(this.key);

  /// Konto und Geschichte.
  final CommentKey key;

  CommentDraftStore get _store => ref.read(commentDraftStoreProvider);

  /// Ob die Sitzung noch [key] gehört. Nach einem Wechsel geht nichts mehr
  /// hinaus und nichts mehr ans Gerät (E-159).
  bool get _isCurrent =>
      ref.mounted && ref.read(commentAccountProvider) == key.account;

  @override
  CommentComposer build() {
    final StoredCommentDraft? own = _draftOf(key.account);
    if (key.account != null &&
        ref.read(commentSignInProvider) == key.factId &&
        own?.sent == null) {
      final StoredCommentDraft? guest = _draftOf(null);
      if (guest != null) {
        // Erst nach dem Aufbau: der Speicher ist keine Sache dieses Bildes.
        unawaited(Future<void>.microtask(() => _takeOver(guest)));
        return CommentComposer(text: guest.text);
      }
    }
    return CommentComposer(text: own?.text ?? '', sent: own?.sent);
  }

  StoredCommentDraft? _draftOf(String? account) => _store
      .read(account)
      .where((StoredCommentDraft d) => d.factId == key.factId)
      .firstOrNull;

  Future<void> _takeOver(StoredCommentDraft guest) async {
    if (!_isCurrent) {
      return;
    }
    ref.read(commentSignInProvider.notifier).done();
    await _keep(guest);
    await _store.write(
      null,
      withCommentDraft(
        _store.read(null),
        StoredCommentDraft(factId: key.factId, text: ''),
      ),
    );
  }

  Future<void> _keep(StoredCommentDraft draft) => _store.write(
    key.account,
    withCommentDraft(_store.read(key.account), draft),
  );

  /// Übernimmt, was jemand tippt.
  Future<void> write(String text) async {
    if (state.isLocked || text == state.text) {
      return;
    }
    state = CommentComposer(text: text);
    await _keep(StoredCommentDraft(factId: key.factId, text: text));
  }

  /// Schickt den Text ab, oder noch einmal, wenn die Antwort fehlt.
  Future<void> send() async {
    if (state.isSending || !_isCurrent || key.account == null) {
      return;
    }
    final SentComment? earlier = state.sent;
    if (earlier == null && checkCommentText(state.text) != null) {
      return;
    }
    final String text = state.text;
    final SentComment sent =
        earlier ??
        (
          text: cleanCommentText(text),
          languageCode: ref.read(appLanguageProvider).code,
          operationId: ref.read(commentOperationIdProvider)(),
        );
    // Wer die Seite schließt, soll die Antwort trotzdem noch bekommen.
    final KeepAliveLink link = ref.keepAlive();
    try {
      state = CommentComposer(text: text, sent: sent, isSending: true);
      // Vor dem Senden: stürzt die App jetzt ab, weiß sie beim nächsten Mal,
      // dass der Ausgang offen ist.
      await _keep(
        StoredCommentDraft(factId: key.factId, text: text, sent: sent),
      );
      if (!_isCurrent) {
        return;
      }
      final PostedComment posted = await ref
          .read(commentRepositoryProvider)
          .post(
            CommentDraft(
              factId: key.factId,
              text: sent.text,
              languageCode: sent.languageCode,
              operationId: sent.operationId,
            ),
          );
      if (!_isCurrent) {
        return;
      }
      state = CommentComposer(posted: posted);
      await _keep(StoredCommentDraft(factId: key.factId, text: ''));
      _show(sent, posted);
    } on CommentFailure catch (failure) {
      if (!_isCurrent) {
        return;
      }
      final bool isOpen =
          failure.kind == CommentFailureKind.unclear ||
          (earlier != null && !_settles(failure.kind));
      state = CommentComposer(
        text: text,
        sent: isOpen ? sent : null,
        failure: failure,
      );
      if (!isOpen) {
        await _keep(StoredCommentDraft(factId: key.factId, text: text));
      }
      if (_isPermission(failure.kind) && ref.mounted) {
        unawaited(ref.read(commentThreadProvider(key).notifier).reload());
      }
    } finally {
      link.close();
    }
  }

  /// Ob [kind] beweist, dass auch der erste Versuch nicht ankam: dann hat der
  /// Server die Kennung geprüft und nichts dazu gefunden.
  static bool _settles(CommentFailureKind kind) => switch (kind) {
    CommentFailureKind.offline ||
    CommentFailureKind.unclear ||
    CommentFailureKind.accountRequired ||
    CommentFailureKind.notAllowed ||
    CommentFailureKind.notAvailableYet => false,
    _ => true,
  };

  /// Gründe, die auch in `can_comment` stehen.
  static bool _isPermission(CommentFailureKind kind) => switch (kind) {
    CommentFailureKind.disabled ||
    CommentFailureKind.factUnavailable ||
    CommentFailureKind.factArchived ||
    CommentFailureKind.notCollected ||
    CommentFailureKind.factLimit ||
    CommentFailureKind.dayLimit ||
    CommentFailureKind.paused => true,
    _ => false,
  };

  void _show(SentComment sent, PostedComment posted) {
    if (!_isCurrent) {
      return;
    }
    if (posted.creditedCoins > 0) {
      ref.read(commentCoinsProvider)(key.account!, posted.coinBalance);
    }
    if (posted.state == CommentState.deleted) {
      return;
    }
    if (ref.exists(myCommentsProvider(key.account!))) {
      unawaited(ref.read(myCommentsProvider(key.account!).notifier).reload());
    }
    final CommentThread thread = ref.read(commentThreadProvider(key));
    ref
        .read(commentThreadProvider(key).notifier)
        .addOwn(
          Comment(
            id: posted.id,
            text: sent.text,
            languageCode: sent.languageCode,
            state: posted.state,
            shownAt:
                thread.page?.serverTime ?? ref.read(commentClockProvider)(),
            isMine: true,
            username: ref.read(commentOwnNameProvider),
          ),
        );
  }
}

/// Zu welcher Geschichte ein Gast gerade die Anmeldung geöffnet hat.
///
/// Nur dessen Entwurf geht ans Konto, und nur, wenn die Anmeldung von dieser
/// Seite aus kam. Sonst fände jemand, der sich später am selben Gerät anmeldet,
/// den Text eines anderen im Feld.
final commentSignInProvider = NotifierProvider<CommentSignIn, int?>(
  CommentSignIn.new,
);

/// Siehe [commentSignInProvider].
class CommentSignIn extends Notifier<int?> {
  @override
  int? build() => null;

  /// Die Anmeldung geht von [factId] aus auf.
  void leaveFrom(int factId) => state = factId;

  /// Der Entwurf ist übergeben, oder die Person kam als Gast zurück.
  void done() => state = null;
}
