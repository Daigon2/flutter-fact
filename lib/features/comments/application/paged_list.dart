import 'dart:async';

import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Liste, die seitenweise lädt.
final class PagedList<T> {
  /// Erzeugt den Stand.
  const PagedList({
    this.items,
    this.nextCursor,
    this.isLoading = false,
    this.failure,
    this.isLoadingMore = false,
    this.moreFailed = false,
  });

  /// Was geladen ist, `null` vor der ersten Antwort.
  final List<T>? items;

  /// Zeiger auf die nächste Seite, `null` am Ende.
  final String? nextCursor;

  /// Ob die erste Seite lädt.
  final bool isLoading;

  /// Warum die erste Seite fehlt.
  final CommentFailureKind? failure;

  /// Ob die nächste Seite lädt.
  final bool isLoadingMore;

  /// Ob die nächste Seite nicht zu laden war.
  final bool moreFailed;
}

/// Lädt, lädt nach und nimmt heraus. Was dasteht, bleibt beim Neuladen stehen.
abstract class PagedListNotifier<T> extends Notifier<PagedList<T>> {
  int _turn = 0;

  /// Seit dem letzten Laden herausgenommen. Eine Antwort, die davor losging,
  /// nennt sie noch.
  final Set<String> _removed = <String>{};

  /// Holt eine Seite, `null` ist die erste.
  Future<({List<T> items, String? nextCursor})> fetch(String? cursor);

  /// Die Kennung eines Eintrags.
  String idOf(T item);

  @override
  PagedList<T> build() {
    unawaited(Future<void>.microtask(_load));
    return PagedList<T>(isLoading: true);
  }

  /// Lädt die erste Seite neu.
  Future<void> reload() async {
    if (!ref.mounted) {
      return;
    }
    state = PagedList<T>(
      items: state.items,
      nextCursor: state.nextCursor,
      isLoading: true,
    );
    await _load();
  }

  Future<void> _load() async {
    if (!ref.mounted) {
      return;
    }
    final int turn = ++_turn;
    _removed.clear();
    try {
      final ({List<T> items, String? nextCursor}) page = await fetch(null);
      if (ref.mounted && turn == _turn) {
        state = PagedList<T>(
          items: _without(page.items),
          nextCursor: page.nextCursor,
        );
      }
    } on CommentFailure catch (failure) {
      if (ref.mounted && turn == _turn) {
        state = PagedList<T>(
          items: state.items,
          nextCursor: state.nextCursor,
          failure: failure.kind,
        );
      }
    }
  }

  /// Lädt die nächste Seite dazu.
  Future<void> loadMore() async {
    final PagedList<T> before = state;
    final String? cursor = before.nextCursor;
    if (cursor == null || before.isLoadingMore || before.isLoading) {
      return;
    }
    final int turn = _turn;
    state = PagedList<T>(
      items: before.items,
      nextCursor: cursor,
      isLoadingMore: true,
    );
    try {
      final ({List<T> items, String? nextCursor}) page = await fetch(cursor);
      if (!ref.mounted || turn != _turn) {
        return;
      }
      final List<T> shown = state.items ?? <T>[];
      final Set<String> known = shown.map(idOf).toSet();
      state = PagedList<T>(
        items: <T>[
          ...shown,
          for (final T item in _without(page.items))
            if (known.add(idOf(item))) item,
        ],
        nextCursor: page.nextCursor,
      );
    } on CommentFailure {
      if (ref.mounted && turn == _turn) {
        state = PagedList<T>(
          items: state.items,
          nextCursor: cursor,
          moreFailed: true,
        );
      }
    }
  }

  List<T> _without(List<T> items) => <T>[
    for (final T item in items)
      if (!_removed.contains(idOf(item))) item,
  ];

  /// Nimmt [id] heraus.
  void remove(String id) {
    if (!ref.mounted || state.items == null) {
      return;
    }
    _removed.add(id);
    state = PagedList<T>(
      items: _without(state.items!),
      nextCursor: state.nextCursor,
      isLoading: state.isLoading,
      isLoadingMore: state.isLoadingMore,
      moreFailed: state.moreFailed,
    );
  }
}
