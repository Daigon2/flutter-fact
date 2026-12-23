import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Das Herz, wie es gerade dasteht.
typedef FactLike = ({bool isLiked, int count});

/// Das Herz zu einer Geschichte (P129c), nach dem Muster der Merkliste: der
/// letzte Wunsch gewinnt, und es läuft nie mehr als eine Anfrage.
final factLikeProvider = NotifierProvider.autoDispose
    .family<FactLikeNotifier, FactLike, CommentKey>(FactLikeNotifier.new);

/// Siehe [factLikeProvider].
class FactLikeNotifier extends Notifier<FactLike> {
  /// Erzeugt den Notifier.
  FactLikeNotifier(this.key);

  /// Konto und Geschichte.
  final CommentKey key;

  bool? _wanted;
  Future<void>? _running;

  bool get _isCurrent =>
      ref.mounted && ref.read(commentAccountProvider) == key.account;

  @override
  FactLike build() => _view(
    ref.watch(
      commentThreadProvider(key).select((CommentThread thread) => thread.like),
    ),
  );

  FactLike _view(LikeState server) {
    if (key.account == null) {
      // Der Gast sieht dieselbe Zahl wie alle, sein Herz zählt nicht mit.
      return (
        isLiked: ref.read(guestLikeStoreProvider).read().contains(key.factId),
        count: server.likeCount,
      );
    }
    final bool isLiked = _wanted ?? server.isLiked;
    return (
      isLiked: isLiked,
      count: server.likeCount + (isLiked ? 1 : 0) - (server.isLiked ? 1 : 0),
    );
  }

  LikeState get _server => ref.read(commentThreadProvider(key)).like;

  /// Gibt ein Herz oder nimmt es weg. Scheitert es, steht wieder der bestätigte
  /// Stand da, und es fliegt eine [CommentFailure].
  Future<void> toggle() {
    if (key.account == null) {
      return _toggleGuest();
    }
    _wanted = !state.isLiked;
    state = _view(_server);
    return _running ??= _send().whenComplete(() => _running = null);
  }

  Future<void> _toggleGuest() async {
    final List<int> before = ref.read(guestLikeStoreProvider).read();
    final bool isLiked = !state.isLiked;
    final Future<void> written = ref.read(guestLikeStoreProvider).write(<int>[
      for (final int id in before)
        if (id != key.factId) id,
      if (isLiked) key.factId,
    ]);
    state = (isLiked: isLiked, count: state.count);
    await written;
  }

  Future<void> _send() async {
    final CommentRepository repository = ref.read(commentRepositoryProvider);
    final KeepAliveLink link = ref.keepAlive();
    // `null`, sobald ein Aufruf gescheitert ist: er kann trotzdem gebucht
    // haben.
    bool? confirmed = _server.isLiked;
    try {
      while (_isCurrent && _wanted != null && _wanted != confirmed) {
        final bool next = _wanted!;
        try {
          final LikeState answer = await repository.setLiked(
            key.factId,
            liked: next,
            operationId: ref.read(commentOperationIdProvider)(),
          );
          confirmed = answer.isLiked;
          if (ref.mounted) {
            ref.read(commentThreadProvider(key).notifier).applyLike(answer);
          }
          if (answer.isLiked != next) {
            break;
          }
        } on CommentFailure {
          if (_wanted == next) {
            rethrow;
          }
          confirmed = null;
        }
      }
    } finally {
      _wanted = null;
      if (ref.mounted) {
        state = _view(_server);
      }
      link.close();
    }
  }
}

/// Bringt die Herzen des Gastes beim Anmelden ins Konto, nach dem Muster von
/// `savedFactsSyncProvider`: einzeln, und am Gerät verschwindet nur, was
/// angekommen ist oder was es nicht mehr gibt.
///
/// Eine Liste der eigenen Herzen kennt der Vertrag nicht. Hat das Konto dort
/// schon eines, ändert der Aufruf nichts.
///
/// Scheitert es am Netz, bleibt der Rest beim Gast und geht hoch, sobald der
/// Server wieder zu erreichen ist. Fehlen die Funktionen auf dem Server, nicht.
final guestLikesSyncProvider = FutureProvider<void>((ref) async {
  final String? account = ref.watch(commentAccountProvider);
  if (account == null) {
    return;
  }
  final CommentRepository repository = ref.watch(commentRepositoryProvider);
  final void Function() finishLater = reloadLater(ref);
  final List<int> guest = ref.read(guestLikeStoreProvider).read();
  final Set<int> settled = <int>{};
  CommentFailure? interrupted;
  for (final int factId in guest) {
    if (!ref.mounted || ref.read(commentAccountProvider) != account) {
      break;
    }
    try {
      await repository.setLiked(
        factId,
        liked: true,
        operationId: ref.read(commentOperationIdProvider)(),
      );
      settled.add(factId);
    } on CommentFailure catch (failure) {
      if (failure.kind == CommentFailureKind.factUnavailable ||
          failure.kind == CommentFailureKind.factArchived) {
        settled.add(factId);
        continue;
      }
      interrupted = failure;
      break;
    }
  }
  if (!ref.mounted) {
    return;
  }
  if (settled.isNotEmpty) {
    // Neu gelesen: inzwischen kann ein Herz dazugekommen sein.
    await ref.read(guestLikeStoreProvider).write(<int>[
      for (final int id in ref.read(guestLikeStoreProvider).read())
        if (!settled.contains(id)) id,
    ]);
    if (!ref.mounted) {
      return;
    }
    ref.read(commentReloadsProvider.notifier).request();
  }
  if (interrupted != null) {
    if (interrupted.kind == CommentFailureKind.offline ||
        interrupted.kind == CommentFailureKind.unclear) {
      finishLater();
    }
    throw interrupted;
  }
}, retry: leaveToLoadRecovery);
