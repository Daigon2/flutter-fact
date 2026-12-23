import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Neue Kommentare unter den Geschichten eines Kontos, je Geschichte (P129d).
///
/// Leer, solange nichts da ist oder nichts zu holen war: ein Hinweis, der
/// fehlt, ist kein Fehler, den jemand sehen müsste.
final commentNewsProvider = NotifierProvider.autoDispose
    .family<CommentNewsNotifier, Map<int, StoryNews>, String>(
      CommentNewsNotifier.new,
    );

/// Siehe [commentNewsProvider].
class CommentNewsNotifier extends Notifier<Map<int, StoryNews>> {
  /// Erzeugt den Notifier für [account].
  CommentNewsNotifier(this.account);

  /// Wessen Geschichten.
  final String account;

  int _turn = 0;
  DateTime? _hiddenSince;
  Future<void>? _loading;

  @override
  Map<int, StoryNews> build() {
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
    return const <int, StoryNews>{};
  }

  /// Fragt noch einmal nach.
  Future<void> reload() => _loading = _load();

  Future<void> _load() async {
    if (!ref.mounted) {
      return;
    }
    final int turn = ++_turn;
    try {
      final CommentNews news = await ref.read(commentRepositoryProvider).news();
      if (ref.mounted && turn == _turn) {
        state = news.stories;
      }
    } on CommentFailure {
      // Bleibt, wie es ist.
    }
  }

  /// Alles bis [until] an [factId] ist gesehen.
  Future<void> markSeen(int factId, DateTime until) async {
    // Kam die Geschichte vor der Antwort dran, bliebe der Hinweis sonst stehen.
    await _loading;
    if (!ref.mounted || !state.containsKey(factId)) {
      return;
    }
    // Eine Antwort, die noch unterwegs ist, weiß davon nichts.
    _turn++;
    state = <int, StoryNews>{
      for (final MapEntry<int, StoryNews> e in state.entries)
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
