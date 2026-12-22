import 'dart:async';

import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_moderation_repository.dart';

/// Die Liste der eigenen Blocks und das Aufheben (P98).
void main() {
  const BlockedPlayer bert = BlockedPlayer(blockId: 'b1', username: 'bert');
  const BlockedStoryAuthor author = BlockedStoryAuthor(blockId: 'b2');

  late FakeModerationRepository repository;
  late List<BlockScope> reloads;
  late int operations;

  setUp(() {
    repository = FakeModerationRepository()
      ..blocked = <BlockedEntry>[bert, author];
    reloads = <BlockScope>[];
    operations = 0;
  });

  ProviderContainer container({String? account = 'user-a'}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        moderationRepositoryProvider.overrideWithValue(repository),
        moderationAccountProvider.overrideWithValue(account),
        moderationReloadProvider.overrideWithValue(reloads.add),
        moderationOperationIdProvider.overrideWithValue(
          () => 'op-${++operations}',
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('angemeldet ist, wer ein Konto hat', () {
    expect(container().read(moderationSignedInProvider), isTrue);
    expect(container(account: null).read(moderationSignedInProvider), isFalse);
  });

  test('aufheben lädt die Liste und das Ausgeblendete neu', () async {
    final ProviderContainer c = container();
    c.listen(myBlocksProvider('user-a'), (_, _) {});
    expect(await c.read(myBlocksProvider('user-a').future), hasLength(2));

    final ModerationResult? result = await c
        .read(moderationProvider.notifier)
        .unblock(bert);

    expect(result, isA<UnblockDone>());
    expect(repository.unblocks, <(String, String)>[('b1', 'op-1')]);
    expect(reloads, <BlockScope>[BlockScope.player]);
    expect(await c.read(myBlocksProvider('user-a').future), <BlockedEntry>[
      author,
    ]);

    await c.read(moderationProvider.notifier).unblock(author);
    expect(reloads, <BlockScope>[BlockScope.player, BlockScope.stories]);
  });

  test('nach einem Fehler geht dieselbe Kennung noch einmal raus', () async {
    final ProviderContainer c = container();
    final ModerationNotifier notifier = c.read(moderationProvider.notifier);
    repository.failure = const ModerationFailure(
      ModerationFailureKind.unavailable,
    );

    expect(await notifier.unblock(bert), isA<ModerationFailed>());
    expect(reloads, isEmpty);
    // Ein anderer Block bekommt eine eigene Kennung.
    expect(await notifier.unblock(author), isA<ModerationFailed>());
    repository.failure = null;
    expect(await notifier.unblock(bert), isA<UnblockDone>());

    expect(repository.unblocks, <(String, String)>[
      ('b1', 'op-1'),
      ('b2', 'op-2'),
      ('b1', 'op-1'),
    ]);

    // Nach dem Erfolg ist die Kennung verbraucht.
    await notifier.unblock(bert);
    expect(repository.unblocks.last, ('b1', 'op-3'));
  });

  test('ein zweiter Tipp während der Anfrage schickt nichts', () async {
    repository.gate = Completer<void>();
    final ProviderContainer c = container();
    final ModerationNotifier notifier = c.read(moderationProvider.notifier);

    final Future<ModerationResult?> first = notifier.unblock(bert);
    expect(await notifier.unblock(bert), isNull);
    repository.gate!.complete();

    expect(await first, isA<UnblockDone>());
    expect(repository.unblocks, hasLength(1));
  });

  test('ohne Konto geht keine Anfrage ins Netz', () async {
    final ProviderContainer c = container(account: null);

    expect(
      await c.read(moderationProvider.notifier).unblock(bert),
      isA<ModerationFailed>().having(
        (r) => r.kind,
        'kind',
        ModerationFailureKind.accountRequired,
      ),
    );
    expect(repository.unblocks, isEmpty);
  });

  test('ein neuer Block lädt eine offene Liste neu', () async {
    final ProviderContainer c = container();
    c.listen(myBlocksProvider('user-a'), (_, _) {});
    await c.read(myBlocksProvider('user-a').future);
    const BlockedPlayer clara = BlockedPlayer(blockId: 'b3', username: 'clara');
    repository.blocked = <BlockedEntry>[clara, bert, author];

    await c.read(moderationProvider.notifier).block(const PlayerTarget('h'));

    expect(await c.read(myBlocksProvider('user-a').future), contains(clara));
  });

  test('ein Fehler beim Laden wird nicht still wiederholt', () async {
    repository.failure = const ModerationFailure(
      ModerationFailureKind.unavailable,
    );
    final ProviderContainer c = container();
    c.listen(myBlocksProvider('user-a'), (_, _) {});

    await expectLater(
      c.read(myBlocksProvider('user-a').future),
      throwsA(isA<ModerationFailure>()),
    );
    await pumpEventQueue();
    expect(repository.listCalls, 1);
  });
}
