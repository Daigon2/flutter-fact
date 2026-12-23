import 'dart:async';

import 'package:fact_app/features/comments/application/paged_list.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was während des Ladens herausgenommen wird, kommt mit der Antwort, die
/// davor losging, nicht wieder.
void main() {
  test('gelöscht, während die Liste neu lädt: bleibt draußen, bis eine '
      'spätere Antwort ihn wieder nennt', () async {
    final NotifierProvider<_Letters, PagedList<String>> letters =
        NotifierProvider<_Letters, PagedList<String>>(_Letters.new);
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    final _Letters notifier = container.read(letters.notifier);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(letters).items, <String>['a', 'b']);

    final Completer<void> gate = notifier.gate = Completer<void>();
    final Future<void> reload = notifier.reload();
    notifier.remove('a');
    gate.complete();
    await reload;
    expect(container.read(letters).items, <String>['b']);
    expect(container.read(letters).isLoading, isFalse);

    await notifier.reload();
    expect(container.read(letters).items, <String>['a', 'b']);
  });
}

class _Letters extends PagedListNotifier<String> {
  Completer<void>? gate;

  @override
  Future<({List<String> items, String? nextCursor})> fetch(
    String? cursor,
  ) async {
    await gate?.future;
    return (items: <String>['a', 'b'], nextCursor: null);
  }

  @override
  String idOf(String item) => item;
}
