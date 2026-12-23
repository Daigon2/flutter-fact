import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/comments/application/comment_composer.dart';
import 'package:fact_app/features/comments/application/comment_news.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/application/fact_likes.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_device_stores.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_comment_server.dart';

/// Lesen, Schreiben, Herz und Hinweise am Port, ohne Oberfläche.
void main() {
  const int fact = 7;
  late FakeCommentServer server;
  late InMemoryKeyValueStore device;
  late DateTime clock;
  late List<(String, int?)> coins;

  setUp(() {
    server = FakeCommentServer();
    server.story(fact);
    device = InMemoryKeyValueStore();
    clock = DateTime.utc(2026, 12, 23, 12);
    coins = <(String, int?)>[];
  });

  /// Eine App, deren Konto sich wechseln lässt.
  (ProviderContainer, void Function(String?)) app(String? account) {
    final NotifierProvider<_Account, String?> session =
        NotifierProvider<_Account, String?>(() => _Account(account));
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        commentAccountProvider.overrideWith((ref) => ref.watch(session)),
        commentRepositoryProvider.overrideWith(
          (ref) => server.asUser(ref.watch(session)),
        ),
        commentDraftStoreProvider.overrideWithValue(
          KeyValueCommentDraftStore(device),
        ),
        guestLikeStoreProvider.overrideWithValue(
          KeyValueGuestLikeStore(device),
        ),
        commentClockProvider.overrideWithValue(() => clock),
        commentCoinsProvider.overrideWithValue(
          (String account, int? balance) => coins.add((account, balance)),
        ),
      ],
    );
    addTearDown(container.dispose);
    return (container, container.read(session.notifier).become);
  }

  String collector([String name = 'anna']) {
    server.account(name)
      ..collected.add(fact)
      ..visited.add(fact);
    return name;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  CommentKey keyOf(String? account) => (account: account, factId: fact);

  /// Öffnet den Abschnitt und hält ihn offen.
  Future<CommentKey> open(ProviderContainer container, String? account) async {
    final CommentKey key = keyOf(account);
    container
      ..listen(commentThreadProvider(key), (_, _) {})
      ..listen(commentComposerProvider(key), (_, _) {})
      ..listen(factLikeProvider(key), (_, _) {});
    await settle();
    return key;
  }

  Matcher failsWith(CommentFailureKind kind) => throwsA(
    isA<CommentFailure>().having((CommentFailure f) => f.kind, 'kind', kind),
  );

  group('Lesen', () {
    test(
      'scheitert, gelingt, scheitert wieder: die Liste bleibt (A4)',
      () async {
        server
          ..seed(fact, 'bert', 'Hallo')
          ..failNext['page'] = <CommentFailure>[
            const CommentFailure(CommentFailureKind.offline),
          ];
        final (ProviderContainer container, _) = app(null);
        final CommentKey key = await open(container, null);
        CommentThread thread() => container.read(commentThreadProvider(key));
        expect(thread().failure, CommentFailureKind.offline);
        expect(thread().isMissing, isFalse);

        final CommentThreadNotifier notifier = container.read(
          commentThreadProvider(key).notifier,
        );
        await notifier.reload();
        expect(thread().items.single.text, 'Hallo');

        server.failNext['page'] = <CommentFailure>[
          const CommentFailure(CommentFailureKind.offline),
        ];
        await notifier.reload();
        expect(thread().items.single.text, 'Hallo');
        expect(thread().failure, isNull);
        expect(thread().isLoading, isFalse);
      },
    );

    test('ohne Migration und bei gesperrter Geschichte fehlt der Abschnitt '
        '(A3)', () async {
      for (final CommentFailureKind kind in <CommentFailureKind>[
        CommentFailureKind.notAvailableYet,
        CommentFailureKind.factUnavailable,
      ]) {
        server.failNext['page'] = <CommentFailure>[CommentFailure(kind)];
        final (ProviderContainer container, _) = app(null);
        final CommentKey key = await open(container, null);
        expect(container.read(commentThreadProvider(key)).isMissing, isTrue);
      }
    });

    test('nach 6 Minuten im Hintergrund lädt die erste Seite neu, nach 4 '
        'nicht (A9)', () async {
      for (int i = 0; i < 30; i++) {
        server.seed(fact, 'p$i', 'Text $i', age: Duration(minutes: i + 1));
      }
      final (ProviderContainer container, _) = app(null);
      final CommentKey key = await open(container, null);
      await container.read(commentThreadProvider(key).notifier).loadMore();
      expect(container.read(commentThreadProvider(key)).items, hasLength(30));

      final AppForegroundNotifier foreground = container.read(
        appForegroundProvider.notifier,
      );
      Future<void> away(Duration time) async {
        foreground.apply(AppLifecycleState.paused);
        clock = clock.add(time);
        foreground.apply(AppLifecycleState.resumed);
        await settle();
      }

      server.calls.clear();
      await away(const Duration(minutes: 4));
      expect(server.calls, isEmpty);
      await away(const Duration(minutes: 6));
      expect(server.calls, <String>['page:gast']);
      expect(container.read(commentThreadProvider(key)).items, hasLength(20));
    });

    test('nachladen geht einmal zur Zeit, Doppelte fallen weg, ein Fehler '
        'lässt sich wiederholen', () async {
      for (int i = 0; i < 25; i++) {
        server.seed(fact, 'p$i', 'Text $i', age: Duration(minutes: i + 1));
      }
      final (ProviderContainer container, _) = app(null);
      final CommentKey key = await open(container, null);
      final CommentThreadNotifier notifier = container.read(
        commentThreadProvider(key).notifier,
      );
      server.failNext['page'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      await notifier.loadMore();
      expect(container.read(commentThreadProvider(key)).moreFailed, isTrue);
      server.calls.clear();
      await Future.wait(<Future<void>>[
        notifier.loadMore(),
        notifier.loadMore(),
      ]);
      expect(server.calls, hasLength(1));
      final CommentThread thread = container.read(commentThreadProvider(key));
      expect(thread.items, hasLength(25));
      expect(thread.nextCursor, isNull);
    });

    test('scheitert das Neuladen, während ältere kommen, geht das Nachladen '
        'danach weiter', () async {
      for (int i = 0; i < 25; i++) {
        server.seed(fact, 'p$i', 'Text $i', age: Duration(minutes: i + 1));
      }
      final (ProviderContainer container, _) = app(null);
      final CommentKey key = await open(container, null);
      final CommentThreadNotifier notifier = container.read(
        commentThreadProvider(key).notifier,
      );
      server
        ..gates['page'] = Completer<void>()
        ..failNext['page'] = List<CommentFailure>.filled(
          2,
          const CommentFailure(CommentFailureKind.offline),
          growable: true,
        );
      final Future<void> more = notifier.loadMore();
      final Future<void> again = notifier.reload();
      server.gates.remove('page')!.complete();
      await Future.wait(<Future<void>>[more, again]);
      expect(container.read(commentThreadProvider(key)).isLoadingMore, isFalse);
      await notifier.loadMore();
      expect(container.read(commentThreadProvider(key)).items, hasLength(25));
    });

    test('wechselt das Konto, während die Seite lädt, erscheint nichts vom '
        'alten (A10, E-100)', () async {
      final String anna = collector();
      server
        ..account('bert')
        ..seed(fact, anna, 'Nur für Anna', state: CommentState.pending)
        ..gates['page'] = Completer<void>();
      final (ProviderContainer container, void Function(String?) become) = app(
        anna,
      );
      await open(container, anna);
      become('bert');
      final CommentKey bert = await open(container, 'bert');
      server.gates.remove('page')!.complete();
      await settle();
      expect(container.read(commentThreadProvider(bert)).mine, isEmpty);
      expect(container.read(commentThreadProvider(bert)).page, isNotNull);
    });

    test('ist der Abgleich der Sammlung durch, lädt der Abschnitt neu '
        '(B9)', () async {
      server.account('anna');
      final NotifierProvider<_Flag, bool> syncing =
          NotifierProvider<_Flag, bool>(_Flag.new);
      final ProviderContainer container = ProviderContainer(
        overrides: [
          commentAccountProvider.overrideWithValue('anna'),
          commentRepositoryProvider.overrideWithValue(server.asUser('anna')),
          commentCollectionSyncingProvider.overrideWith(
            (ref) => ref.watch(syncing),
          ),
        ],
      );
      addTearDown(container.dispose);
      final CommentKey key = keyOf('anna');
      container.listen(commentThreadProvider(key), (_, _) {});
      await settle();
      expect(
        container.read(commentThreadProvider(key)).page!.permission.refusal,
        CommentFailureKind.notCollected,
      );
      server.accounts['anna']!.collected.add(fact);
      container.read(syncing.notifier).done();
      await settle();
      expect(
        container.read(commentThreadProvider(key)).page!.permission.refusal,
        isNull,
      );
    });
  });

  group('Schreiben', () {
    test('schickt den aufgeräumten Text mit Sprache und Kennung, die Karte '
        'steht oben (B1)', () async {
      final String anna = collector();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write(' Die Glocke läutet. ');
      await composer.send();

      final CommentDraft draft = server.drafts.single;
      expect(draft.text, 'Die Glocke läutet.');
      expect(draft.languageCode, 'de');
      expect(draft.operationId, hasLength(36));
      expect(container.read(commentComposerProvider(key)).text, isEmpty);
      expect(
        container.read(commentThreadProvider(key)).mine.single.state,
        CommentState.pending,
      );
      expect(device.readString(KeyValueCommentDraftStore.guestKey), isNull);
      expect(
        device.readString(KeyValueCommentDraftStore.storageKeyFor(anna)),
        isNull,
      );
    });

    test('ein zweiter Tipp während der Anfrage schickt nichts (B2)', () async {
      final String anna = collector();
      server.gates['post'] = Completer<void>();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write('Hallo');
      final Future<void> first = composer.send();
      final Future<void> second = composer.send();
      await composer.write('Etwas anderes');
      server.gates.remove('post')!.complete();
      await Future.wait(<Future<void>>[first, second]);
      expect(server.calls.where((c) => c.startsWith('post')), hasLength(1));
      expect(server.drafts.single.text, 'Hallo');
    });

    test('ohne Netz bleibt der Text, und das Feld ist offen (B3)', () async {
      final String anna = collector();
      server.failNext['post'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write('Hallo');
      await composer.send();
      final CommentComposer state = container.read(
        commentComposerProvider(key),
      );
      expect(state.text, 'Hallo');
      expect(state.failure!.kind, CommentFailureKind.offline);
      expect(state.isLocked, isFalse);
    });

    test(
      'fehlt die Antwort, geht nach dem Neustart derselbe Text mit '
      'derselben Kennung hinaus, und es steht nur einer da (B4, B5)',
      () async {
        final String anna = collector();
        server.loseAnswer.add('post');
        final (ProviderContainer before, _) = app(anna);
        final CommentKey key = await open(before, anna);
        await before
            .read(commentComposerProvider(key).notifier)
            .write(' Hallo ');
        await before.read(commentComposerProvider(key).notifier).send();
        expect(before.read(commentComposerProvider(key)).isUnclear, isTrue);
        before.dispose();

        final (ProviderContainer after, _) = app(anna);
        await open(after, anna);
        final CommentComposerNotifier composer = after.read(
          commentComposerProvider(key).notifier,
        );
        expect(after.read(commentComposerProvider(key)).isUnclear, isTrue);
        await composer.write('Umgeschrieben');
        expect(after.read(commentComposerProvider(key)).text, ' Hallo ');

        // Auch ohne Netz beim zweiten Mal bleibt offen, was galt.
        server.failNext['post'] = <CommentFailure>[
          const CommentFailure(CommentFailureKind.offline),
        ];
        await composer.send();
        expect(after.read(commentComposerProvider(key)).isUnclear, isTrue);

        await composer.send();
        expect(server.operations.toSet(), hasLength(1));
        expect(server.rows, hasLength(1));
        final CommentComposer state = after.read(commentComposerProvider(key));
        expect(state.isLocked, isFalse);
        expect(state.text, isEmpty);
      },
    );

    test('lehnt der Server die Wiederholung ab, ist der Text wieder offen und '
        'bekommt eine neue Kennung', () async {
      final String anna = collector();
      server.failNext['post'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.unclear),
        const CommentFailure(CommentFailureKind.repeated),
      ];
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write('Hallo');
      await composer.send();
      await composer.send();
      final CommentComposer state = container.read(
        commentComposerProvider(key),
      );
      expect(state.isLocked, isFalse);
      expect(state.text, 'Hallo');
      expect(state.failure!.kind, CommentFailureKind.repeated);
      await composer.write('Hallo zusammen');
      await composer.send();
      expect(server.drafts.single.text, 'Hallo zusammen');
    });

    test('zu lang, leer oder mit Link geht nichts hinaus (B7)', () async {
      final String anna = collector();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      for (final String text in <String>['a' * 501, '\u200b', 'www.x.de']) {
        await composer.write(text);
        await composer.send();
      }
      expect(server.calls.where((c) => c.startsWith('post')), isEmpty);
    });

    test(
      'das Gerät hebt 20 Entwürfe auf, der älteste fällt weg (B8)',
      () async {
        final String anna = collector();
        final (ProviderContainer container, _) = app(anna);
        for (int i = 0; i < 21; i++) {
          final CommentKey key = (account: anna, factId: i);
          container.listen(commentComposerProvider(key), (_, _) {});
          await container
              .read(commentComposerProvider(key).notifier)
              .write('Zu $i');
        }
        final List<StoredCommentDraft> drafts = KeyValueCommentDraftStore(
          device,
        ).read(anna);
        expect(drafts, hasLength(20));
        expect(drafts.first.factId, 1);
      },
    );

    test('der Entwurf des Gastes geht nur mit, wenn er sich von dieser Seite '
        'aus anmeldet, und nur dieser (B9)', () async {
      final String anna = collector();
      final KeyValueCommentDraftStore drafts = KeyValueCommentDraftStore(
        device,
      );
      await drafts.write(null, const <StoredCommentDraft>[
        StoredCommentDraft(factId: 3, text: 'Anderswo'),
        StoredCommentDraft(factId: fact, text: 'Von hier'),
      ]);
      final (ProviderContainer container, void Function(String?) become) = app(
        null,
      );
      await open(container, null);
      become(anna);
      final CommentKey own = await open(container, anna);
      expect(container.read(commentComposerProvider(own)).text, isEmpty);

      become(null);
      await settle();
      container
        ..invalidate(commentComposerProvider(own))
        ..read(commentSignInProvider.notifier).leaveFrom(fact);
      become(anna);
      container.read(commentComposerProvider(own));
      await settle();
      expect(container.read(commentComposerProvider(own)).text, 'Von hier');
      expect(drafts.read(null).single.factId, 3);
      expect(drafts.read(anna).single.text, 'Von hier');
      expect(container.read(commentSignInProvider), isNull);
    });

    test('nach dem Abmelden mitten im Senden kommt nichts mehr ans Gerät '
        '(B8, C5)', () async {
      final String anna = collector();
      server
        ..gates['post'] = Completer<void>()
        ..failNext['post'] = <CommentFailure>[
          const CommentFailure(CommentFailureKind.repeated),
        ];
      final (ProviderContainer container, void Function(String?) become) = app(
        anna,
      );
      final CommentKey key = await open(container, anna);
      await container
          .read(commentComposerProvider(key).notifier)
          .write('Hallo');
      final Future<void> sending = container
          .read(commentComposerProvider(key).notifier)
          .send();
      await settle();
      become(null);
      await device.remove(KeyValueCommentDraftStore.storageKeyFor(anna));
      server.gates.remove('post')!.complete();
      await sending;
      expect(
        device.readString(KeyValueCommentDraftStore.storageKeyFor(anna)),
        isNull,
      );
    });

    test('ein voller Gerätespeicher hält das Senden nicht auf (B11)', () async {
      final String anna = collector();
      final ProviderContainer container = ProviderContainer(
        overrides: [
          commentAccountProvider.overrideWithValue(anna),
          commentRepositoryProvider.overrideWithValue(server.asUser(anna)),
          commentDraftStoreProvider.overrideWithValue(
            const KeyValueCommentDraftStore(_FullStore()),
          ),
        ],
      );
      addTearDown(container.dispose);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write('Hallo');
      await composer.send();
      expect(server.rows.single.body, 'Hallo');
    });

    test('mit Coins lädt das Guthaben, ohne nicht (B13)', () async {
      final String anna = collector();
      server.reviewMode = 'none';
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final CommentComposerNotifier composer = container.read(
        commentComposerProvider(key).notifier,
      );
      await composer.write('Der erste');
      await composer.send();
      expect(coins, <(String, int?)>[(anna, 2)]);
      expect(
        container.read(commentComposerProvider(key)).posted!.creditedCoins,
        2,
      );
      expect(container.read(commentThreadProvider(key)).commentCount, 1);
      await composer.write('Der zweite');
      await composer.send();
      expect(coins, hasLength(1));
    });

    test('ein anderswo schon gelöschter Kommentar verschwindet ohne Fehler, '
        'eine verlorene Antwort nimmt dieselbe Kennung (B12)', () async {
      final String anna = collector();
      final FakeCommentRow row = server.seed(fact, anna, 'Weg');
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      container.listen(myCommentsProvider(anna), (_, _) {});
      await settle();
      expect(container.read(myCommentsProvider(anna)).items, hasLength(1));

      row
        ..state = CommentState.deleted
        ..body = null;
      server.loseAnswer.add('delete');
      final CommentDeletionNotifier deletion = container.read(
        commentDeletionProvider.notifier,
      );
      expect(await deletion.delete(row.id, fact), CommentFailureKind.unclear);
      expect(container.read(commentThreadProvider(key)).items, hasLength(1));
      expect(await deletion.delete(row.id, fact), isNull);
      expect(server.operations.toSet(), hasLength(1));
      expect(container.read(commentThreadProvider(key)).items, isEmpty);
      expect(container.read(myCommentsProvider(anna)).items, isEmpty);
    });
  });

  group('Herz', () {
    test('das Herz des Gastes zählt nicht mit und überlebt den Neustart '
        '(C1)', () async {
      for (final int others in <int>[12, 0]) {
        for (int i = 0; i < others; i++) {
          server.account('p$i');
          server.likes[('p$i', fact)] = server.now;
        }
        if (others == 0) {
          server.likes.clear();
          await device.remove(KeyValueGuestLikeStore.storageKey);
        }
        final (ProviderContainer container, _) = app(null);
        final CommentKey key = await open(container, null);
        await container.read(factLikeProvider(key).notifier).toggle();
        expect(container.read(factLikeProvider(key)), (
          isLiked: true,
          count: others,
        ));
        final (ProviderContainer restarted, _) = app(null);
        await open(restarted, null);
        expect(restarted.read(factLikeProvider(key)).isLiked, isTrue);
      }
      expect(server.calls.where((c) => c.startsWith('like')), isEmpty);
    });

    test('mit Konto zählt es sofort und wieder zurück (C2)', () async {
      final String anna = collector();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final FactLikeNotifier like = container.read(
        factLikeProvider(key).notifier,
      );
      final Future<void> on = like.toggle();
      expect(container.read(factLikeProvider(key)), (isLiked: true, count: 1));
      await on;
      await like.toggle();
      expect(container.read(factLikeProvider(key)), (isLiked: false, count: 0));
      expect(server.likes, isEmpty);
    });

    test('an, aus, an: nacheinander, am Ende an (C4)', () async {
      final String anna = collector();
      server.gates['like'] = Completer<void>();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      final FactLikeNotifier like = container.read(
        factLikeProvider(key).notifier,
      );
      final List<Future<void>> all = <Future<void>>[
        like.toggle(),
        like.toggle(),
        like.toggle(),
      ];
      expect(server.calls.where((c) => c.startsWith('like')), hasLength(1));
      server.gates.remove('like')!.complete();
      await Future.wait(all);
      expect(server.likes.keys, <(String, int)>[(anna, fact)]);
      expect(container.read(factLikeProvider(key)).isLiked, isTrue);
    });

    test('an, aus: der letzte Wunsch geht noch hinaus, auch wenn die Seite '
        'schon zu ist', () async {
      final String anna = collector();
      server.gates['like'] = Completer<void>();
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = keyOf(anna);
      final ProviderSubscription<FactLike> page = container.listen(
        factLikeProvider(key),
        (_, _) {},
      );
      await settle();
      final FactLikeNotifier like = container.read(
        factLikeProvider(key).notifier,
      );
      final Future<void> first = like.toggle();
      final Future<void> second = like.toggle();
      page.close();
      await settle();
      server.gates.remove('like')!.complete();
      await Future.wait(<Future<void>>[first, second]);
      expect(server.calls.where((c) => c.startsWith('like')), hasLength(2));
      expect(server.likes, isEmpty);
    });

    test('scheitert es, steht der alte Stand wieder da (C5)', () async {
      final String anna = collector();
      server.failNext['like'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      final (ProviderContainer container, _) = app(anna);
      final CommentKey key = await open(container, anna);
      await expectLater(
        container.read(factLikeProvider(key).notifier).toggle(),
        failsWith(CommentFailureKind.offline),
      );
      expect(container.read(factLikeProvider(key)), (isLiked: false, count: 0));
    });

    test('Gastherzen gehen beim Anmelden ins Konto, Archivierte fallen weg '
        '(C3)', () async {
      final String anna = collector();
      for (final int id in <int>[1, 2, 3]) {
        server.story(id);
      }
      server.stories[3]!.isArchived = true;
      server.likes[(anna, 2)] = server.now;
      final KeyValueGuestLikeStore guest = KeyValueGuestLikeStore(device);
      await guest.write(<int>[1, 2, 3]);
      final (ProviderContainer container, void Function(String?) become) = app(
        null,
      );
      container.listen(guestLikesSyncProvider, (_, _) {});
      await settle();
      expect(server.calls, isEmpty);
      become(anna);
      await container.read(guestLikesSyncProvider.future);
      expect(server.likes.keys.toSet(), <(String, int)>{(anna, 1), (anna, 2)});
      expect(guest.read(), isEmpty);
    });

    test('bricht das Netz ab, bleibt der Rest beim Gast (C5)', () async {
      final String anna = collector();
      server
        ..story(1)
        ..story(2)
        ..failAfter['like'] = 1;
      final KeyValueGuestLikeStore guest = KeyValueGuestLikeStore(device);
      await guest.write(<int>[1, 2]);
      final (ProviderContainer container, _) = app(anna);
      container.listen(guestLikesSyncProvider, (_, _) {});
      await settle();
      await settle();
      expect(guest.read(), <int>[2]);
      expect(server.likes.keys, <(String, int)>[(anna, 1)]);
    });

    test('wer sich mitten im Abgleich abmeldet, schickt nichts mehr unter dem '
        'nächsten Konto (C5)', () async {
      final String anna = collector();
      server
        ..account('bert')
        ..story(1)
        ..story(2);
      final KeyValueGuestLikeStore guest = KeyValueGuestLikeStore(device);
      await guest.write(<int>[1, 2]);
      server.gates['like'] = Completer<void>();
      final (ProviderContainer container, void Function(String?) become) = app(
        anna,
      );
      container.listen(guestLikesSyncProvider, (_, _) {});
      await settle();
      become(null);
      await settle();
      server.gates.remove('like')!.complete();
      await settle();
      expect(server.calls, <String>['like:$anna']);
    });
  });

  group('Hinweise', () {
    test(
      'zählen je Geschichte, und eine gesehene ist sofort weg (D5)',
      () async {
        server
          ..account('anna')
          ..story(1, FakeStory(author: 'anna'))
          ..story(2, FakeStory(author: 'anna'))
          ..seed(1, 'bert', 'eins')
          ..seed(1, 'carl', 'zwei')
          ..seed(2, 'bert', 'drei');
        final (ProviderContainer container, _) = app('anna');
        container.listen(commentNewsProvider('anna'), (_, _) {});
        Map<int, int> counts() => container
            .read(commentNewsProvider('anna'))
            .map((int id, StoryNews n) => MapEntry<int, int>(id, n.count));
        await settle();
        expect(counts(), <int, int>{1: 2, 2: 1});
        final CommentNewsNotifier news = container.read(
          commentNewsProvider('anna').notifier,
        );
        await news.markSeen(1, server.now);
        expect(counts(), <int, int>{2: 1});
        await news.reload();
        expect(counts(), <int, int>{2: 1});
        server.calls.clear();
        await news.markSeen(1, server.now);
        expect(server.calls, isEmpty);
      },
    );

    test('wer die Geschichte öffnet, hat sie gesehen, auch wenn der Hinweis '
        'noch lädt (D5)', () async {
      server
        ..account('anna')
        ..story(fact).author = 'anna'
        ..story(2, FakeStory(author: 'anna'))
        ..seed(fact, 'bert', 'eins')
        ..seed(2, 'bert', 'zwei');
      final Completer<void> gate = Completer<void>();
      server.gates['news'] = gate;
      final (ProviderContainer container, _) = app('anna');
      container.listen(commentNewsProvider('anna'), (_, _) {});
      await open(container, 'anna');
      server.gates.remove('news');
      gate.complete();
      await settle();
      await settle();
      expect(container.read(commentNewsProvider('anna')).keys, <int>[2]);
      expect(server.newsSeen.keys, contains(('anna', fact)));
    });
  });
}

class _Account extends Notifier<String?> {
  _Account(this._first);

  final String? _first;

  @override
  String? build() => _first;

  void become(String? account) => state = account;
}

class _Flag extends Notifier<bool> {
  @override
  bool build() => true;

  void done() => state = false;
}

class _FullStore implements KeyValueStore {
  const _FullStore();

  @override
  bool? readBool(String key) => null;

  @override
  String? readString(String key) => null;

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> writeBool(String key, bool value) async {}

  @override
  Future<void> writeString(String key, String value) async {}
}
