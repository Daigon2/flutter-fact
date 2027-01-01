import 'dart:convert';
import 'dart:io';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Server, gegen den der Vertragssatz läuft.
///
/// Zwei gibt es: der Fake im Unit-Test und die lokale Supabase in Gate 5e
/// (`test/server_contract/comments_contract.dart`, P129g).
abstract interface class CommentWorld {
  /// Ein neues Konto, liefert seine Kennung.
  Future<String> newAccount({bool hasName = true, bool isModerator = false});

  /// Eine neue veröffentlichte Geschichte.
  Future<int> newStory({String? author, bool showsAuthor = false});

  /// [account] hat [factId] gesammelt, mit [onSite] mit geprüftem Besuch.
  Future<void> collect(String account, int factId, {bool onSite = true});

  /// Archiviert [factId].
  Future<void> archive(int factId);

  /// [reader] blockiert [person] als Person oder nur ihre Geschichten.
  Future<void> block(String reader, String person, {bool onlyStories = false});

  /// [reporter] meldet den Kommentar.
  Future<void> report(String commentId, String reporter);

  /// Setzt den Namen von [account] auf die Verbotsliste.
  Future<void> banNameOf(String account);

  /// Der Münzstand. Auf dem echten Server zahlt auch das Sammeln, deshalb
  /// vergleichen die Tests immer mit dem Stand davor.
  Future<int> coinsOf(String account);

  /// Lässt Zeit vergehen. `null`, wenn der Server das nicht kann; die Tests
  /// dazu fallen dann aus.
  Future<void> Function(Duration time)? get passTime;

  /// Der Port als [account], `null` als Gast.
  CommentRepository user(String? account);

  /// Der Prüfport als [account].
  CommentReviewRepository reviewer(String account);
}

/// Der Vertragssatz aus `nv1-kommentare-faelle.md`, soweit er am Port zu sehen
/// ist. Die Nummern in Klammern sind die Fälle dort.
void commentContract(
  String name,
  CommentWorld Function() create,
) => group('Vertrag, $name', () {
  late CommentWorld world;
  setUp(() => world = create());

  Matcher refused(CommentFailureKind kind) => throwsA(
    isA<CommentFailure>().having((CommentFailure f) => f.kind, 'kind', kind),
  );

  Future<PostedComment> post(
    String? account,
    int factId,
    String text, {
    String language = 'de',
    String? operation,
  }) => world
      .user(account)
      .post(
        CommentDraft(
          factId: factId,
          text: text,
          languageCode: language,
          operationId: operation ?? newOperationId(),
        ),
      );

  Future<(String, int)> writer({bool onSite = true}) async {
    final String account = await world.newAccount();
    final int fact = await world.newStory();
    await world.collect(account, fact, onSite: onSite);
    return (account, fact);
  }

  Future<CommentState> decide(
    String moderator,
    String id,
    CommentDecision decision, {
    CommentReason? reason,
    String? note,
  }) => world
      .reviewer(moderator)
      .decide(
        id,
        decision,
        operationId: newOperationId(),
        reason: reason,
        note: note,
      );

  /// Ein vertrautes Konto: drei Freigaben an drei Geschichten.
  Future<String> trusted(String moderator) async {
    final String account = await world.newAccount();
    for (int i = 0; i < 3; i++) {
      final int fact = await world.newStory();
      await world.collect(account, fact);
      final PostedComment posted = await post(account, fact, 'Erster $i');
      await decide(moderator, posted.id, CommentDecision.approve);
    }
    return account;
  }

  Future<String> moderator() => world.newAccount(isModerator: true);

  Future<List<String>> read(String? account, int fact) async => <String>[
    for (final Comment c in (await world.user(account).page(fact)).items)
      c.text,
  ];

  test('ein neues Konto wartet auf die Prüfung, nur es selbst sieht den '
      'Text (F1)', () async {
    final (String account, int fact) = await writer();
    final PostedComment posted = await post(
      account,
      fact,
      ' Die Glocke läutet. ',
    );
    expect(posted.state, CommentState.pending);
    expect(posted.creditedCoins, 0);

    final CommentPage own = await world.user(account).page(fact);
    expect(own.mine.single.text, 'Die Glocke läutet.');
    expect(own.mine.single.isMine, isTrue);
    expect(own.commentCount, 0);

    final CommentPage guest = await world.user(null).page(fact);
    expect(guest.mine, isEmpty);
    expect(guest.items, isEmpty);
    expect(guest.commentCount, 0);
    expect(guest.permission.refusal, CommentFailureKind.accountRequired);
  });

  test('nach drei Freigaben erscheint ein Kommentar sofort und zahlt '
      '(F2)', () async {
    final String mod = await moderator();
    final String account = await trusted(mod);
    final int fact = await world.newStory();
    await world.collect(account, fact);
    final int before = await world.coinsOf(account);

    expect((await world.user(account).page(fact)).coinsPossible, isTrue);
    final PostedComment posted = await post(account, fact, 'Sofort da');
    expect(posted.state, CommentState.visible);
    expect(posted.creditedCoins, 2);
    expect(posted.coinBalance, before + 2);
    expect(await read(null, fact), <String>['Sofort da']);
    expect((await world.user(account).page(fact)).coinsPossible, isFalse);
  });

  test('nach einer Entfernung geht der nächste wieder in die Prüfung, '
      'milde Gründe schaden nicht (F4, F5)', () async {
    final String mod = await moderator();
    final String account = await trusted(mod);
    Future<PostedComment> next(String text) async {
      final int fact = await world.newStory();
      await world.collect(account, fact);
      return post(account, fact, text);
    }

    final PostedComment mild = await next('Schon überholt');
    await decide(
      mod,
      mild.id,
      CommentDecision.remove,
      reason: CommentReason.outdated,
    );
    final PostedComment serious = await next('Noch vertraut');
    expect(serious.state, CommentState.visible);
    await decide(
      mod,
      serious.id,
      CommentDecision.remove,
      reason: CommentReason.spam,
    );
    expect((await next('Jetzt nicht mehr')).state, CommentState.pending);
    await decide(mod, serious.id, CommentDecision.restore);
    expect((await next('Wieder vertraut')).state, CommentState.visible);
  });

  test('drei ernste Ablehnungen sperren das Schreiben, nicht das Löschen '
      'und nicht das Herz (F6)', () async {
    final String mod = await moderator();
    final (String account, int fact) = await writer();
    for (int i = 0; i < 3; i++) {
      final PostedComment posted = await post(account, fact, 'Nein $i');
      await decide(
        mod,
        posted.id,
        CommentDecision.reject,
        reason: CommentReason.offensive,
      );
    }
    final CommentPage page = await world.user(account).page(fact);
    expect(page.permission.refusal, CommentFailureKind.paused);
    expect(
      page.permission.until!.difference(page.serverTime).inDays,
      inInclusiveRange(29, 30),
    );
    await expectLater(
      post(account, fact, 'Trotzdem'),
      refused(CommentFailureKind.paused),
    );
    await world
        .user(account)
        .delete(page.mine.first.id, operationId: newOperationId());
    final LikeState like = await world
        .user(account)
        .setLiked(fact, liked: true, operationId: newOperationId());
    expect(like, (isLiked: true, likeCount: 1));

    final Future<void> Function(Duration)? passTime = world.passTime;
    if (passTime != null) {
      await passTime(const Duration(days: 30, seconds: 1));
      expect(
        (await post(account, fact, 'Wieder da')).state,
        CommentState.pending,
      );
    }
  });

  test('drei je Geschichte und zehn am Tag, gelöschte zählen am Tag mit '
      '(F7)', () async {
    final (String account, int fact) = await writer();
    final List<String> ids = <String>[
      for (int i = 0; i < 3; i++) (await post(account, fact, 'Text $i')).id,
    ];
    await expectLater(
      post(account, fact, 'Der vierte'),
      refused(CommentFailureKind.factLimit),
    );
    for (int i = 3; i < 10; i++) {
      await world
          .user(account)
          .delete(ids.removeLast(), operationId: newOperationId());
      ids.add((await post(account, fact, 'Text $i')).id);
    }
    await world
        .user(account)
        .delete(ids.removeLast(), operationId: newOperationId());
    final CommentPage page = await world.user(account).page(fact);
    expect(page.permission.refusal, CommentFailureKind.dayLimit);
    expect(page.permission.until!.isAfter(page.serverTime), isTrue);
    await expectLater(
      post(account, fact, 'Der elfte'),
      refused(CommentFailureKind.dayLimit),
    );
  });

  test('dieselbe Kennung zählt einmal, mit anderem Text nicht (F8)', () async {
    final (String account, int fact) = await writer();
    final String operation = newOperationId();
    final PostedComment first = await post(
      account,
      fact,
      'Einmal',
      operation: operation,
    );
    final PostedComment again = await post(
      account,
      fact,
      'Einmal',
      operation: operation,
    );
    expect(again.id, first.id);
    expect((await world.user(account).page(fact)).mine, hasLength(1));
    await expectLater(
      post(account, fact, 'Anders', operation: operation),
      refused(CommentFailureKind.invalid),
    );
  });

  test('löschen geht zweimal und nur am eigenen (F8, B12)', () async {
    final (String account, int fact) = await writer();
    final String other = await world.newAccount();
    final String id = (await post(account, fact, 'Weg damit')).id;
    await expectLater(
      world.user(other).delete(id, operationId: newOperationId()),
      refused(CommentFailureKind.notAllowed),
    );
    await world.user(account).delete(id, operationId: newOperationId());
    await world.user(account).delete(id, operationId: newOperationId());
    expect((await world.user(account).page(fact)).mine, isEmpty);
    expect((await world.user(account).mine()).items, isEmpty);
  });

  test('Coins nur nach geprüftem Besuch und je Geschichte einmal '
      '(F9)', () async {
    final String mod = await moderator();
    final (String visitor, int fact) = await writer();
    final int before = await world.coinsOf(visitor);
    final PostedComment first = await post(visitor, fact, 'War da');
    await decide(mod, first.id, CommentDecision.approve);
    expect(await world.coinsOf(visitor), before + 2);
    await world.user(visitor).delete(first.id, operationId: newOperationId());
    final PostedComment second = await post(visitor, fact, 'Noch einmal');
    await decide(mod, second.id, CommentDecision.approve);
    expect(await world.coinsOf(visitor), before + 2);

    final (String faker, int far) = await writer(onSite: false);
    final int untouched = await world.coinsOf(faker);
    expect((await world.user(faker).page(far)).coinsPossible, isFalse);
    final PostedComment third = await post(faker, far, 'Nur behauptet');
    await decide(mod, third.id, CommentDecision.approve);
    expect(await world.coinsOf(faker), untouched);
  });

  test('ein Block blendet Kommentare aus und passt zur Zahl, das Herz '
      'zählt weiter (F10, F11)', () async {
    final String mod = await moderator();
    final (String writerId, int fact) = await writer();
    final String reader = await world.newAccount();
    final PostedComment posted = await post(writerId, fact, 'Hallo');
    await decide(mod, posted.id, CommentDecision.approve);
    await world
        .user(writerId)
        .setLiked(fact, liked: true, operationId: newOperationId());
    await world.block(reader, writerId);

    final CommentPage blocked = await world.user(reader).page(fact);
    expect(blocked.items, isEmpty);
    expect(blocked.commentCount, 0);
    expect(blocked.likeCount, 1);
    expect(await read(writerId, fact), <String>['Hallo']);
    expect(await read(null, fact), <String>['Hallo']);
  });

  test('ein Block auf die Geschichten verrät keinen Kommentar der '
      'Verfasserin (F12)', () async {
    final String mod = await moderator();
    final String author = await world.newAccount();
    final int story = await world.newStory(author: author);
    final int elsewhere = await world.newStory();
    await world.collect(author, elsewhere);
    final PostedComment posted = await post(author, elsewhere, 'Bin da');
    await decide(mod, posted.id, CommentDecision.approve);
    final String reader = await world.newAccount();
    await world.block(reader, author, onlyStories: true);

    await expectLater(
      world.user(reader).page(story),
      refused(CommentFailureKind.factUnavailable),
    );
    expect(await read(reader, elsewhere), <String>['Bin da']);
  });

  test('die Verfasserin steht nur da, wenn ihr Name es auch tut '
      '(F13)', () async {
    final String mod = await moderator();
    final String author = await world.newAccount();
    for (final bool shows in <bool>[false, true]) {
      final int story = await world.newStory(
        author: author,
        showsAuthor: shows,
      );
      final PostedComment posted = await post(author, story, 'Von mir, $shows');
      await decide(mod, posted.id, CommentDecision.approve);
      expect((await world.user(null).page(story)).items.single.isAuthor, shows);
    }
  });

  test('45 Kommentare, dazwischen kommt einer dazu: jeder genau einmal '
      '(F14)', () async {
    final String mod = await moderator();
    final int fact = await world.newStory();
    Future<void> add(String text) async {
      final String account = await world.newAccount();
      await world.collect(account, fact);
      final PostedComment posted = await post(account, fact, text);
      await decide(mod, posted.id, CommentDecision.approve);
    }

    for (int i = 0; i < 45; i++) {
      await add('Nummer $i');
    }
    final List<String> seen = <String>[];
    String? cursor;
    do {
      final CommentPage page = await world
          .user(null)
          .page(fact, cursor: cursor);
      seen.addAll(page.items.map((Comment c) => c.text));
      cursor = page.nextCursor;
      if (seen.length == 20) {
        await add('Neu dazwischen');
      }
    } while (cursor != null);
    expect(seen, hasLength(45));
    expect(seen.toSet(), hasLength(45));
    for (final int limit in <int>[0, 51]) {
      await expectLater(
        world.user(null).page(fact, limit: limit),
        refused(CommentFailureKind.invalid),
      );
    }
    await expectLater(
      world.user(null).page(fact, cursor: 'kaputt'),
      refused(CommentFailureKind.invalid),
    );
  });

  test('archiviert: Sammelnde lesen, neue Kommentare und Herzen gehen '
      'nicht, wartende werden entschieden (F15)', () async {
    final String mod = await moderator();
    final (String account, int fact) = await writer();
    final int before = await world.coinsOf(account);
    final PostedComment waiting = await post(account, fact, 'Wartet noch');
    await world.archive(fact);

    expect(
      (await world.user(account).page(fact)).permission.refusal,
      CommentFailureKind.factArchived,
    );
    await expectLater(
      world.user(null).page(fact),
      refused(CommentFailureKind.factUnavailable),
    );
    await expectLater(
      post(account, fact, 'Neu'),
      refused(CommentFailureKind.factArchived),
    );
    await expectLater(
      world
          .user(account)
          .setLiked(fact, liked: true, operationId: newOperationId()),
      refused(CommentFailureKind.factUnavailable),
    );
    await world
        .user(account)
        .setLiked(fact, liked: false, operationId: newOperationId());
    await decide(mod, waiting.id, CommentDecision.approve);
    expect(await world.coinsOf(account), before + 2);
  });

  test('nur die Übergänge der Tabelle gehen, alles andere ist ein '
      'Konflikt (F16)', () async {
    final String mod = await moderator();
    const Map<CommentState, Set<CommentDecision>> allowed =
        <CommentState, Set<CommentDecision>>{
          CommentState.pending: <CommentDecision>{
            CommentDecision.approve,
            CommentDecision.reject,
          },
          CommentState.visible: <CommentDecision>{
            CommentDecision.remove,
            CommentDecision.check,
          },
          CommentState.rejected: <CommentDecision>{CommentDecision.restore},
          CommentState.removed: <CommentDecision>{CommentDecision.restore},
          CommentState.deleted: <CommentDecision>{},
        };
    for (final CommentState from in CommentState.values) {
      for (final CommentDecision decision in CommentDecision.values) {
        final (String account, int fact) = await writer();
        final String id = (await post(account, fact, 'Von $from')).id;
        switch (from) {
          case CommentState.pending:
            break;
          case CommentState.visible:
            await decide(mod, id, CommentDecision.approve);
          case CommentState.rejected:
            await decide(
              mod,
              id,
              CommentDecision.reject,
              reason: CommentReason.spam,
            );
          case CommentState.removed:
            await decide(mod, id, CommentDecision.approve);
            await decide(
              mod,
              id,
              CommentDecision.remove,
              reason: CommentReason.spam,
            );
          case CommentState.deleted:
            await world.user(account).delete(id, operationId: newOperationId());
        }
        final Future<CommentState> result = decide(
          mod,
          id,
          decision,
          reason: decision.needsReason ? CommentReason.spam : null,
        );
        if (allowed[from]!.contains(decision)) {
          await result;
        } else {
          await expectLater(
            result,
            refused(CommentFailureKind.conflict),
            reason: '$from $decision',
          );
        }
      }
    }
  });

  test('ablehnen verlangt einen Grund, „anderer“ eine Notiz, und eine '
      'Rolle (E3, F16)', () async {
    final String mod = await moderator();
    final (String account, int fact) = await writer();
    final String id = (await post(account, fact, 'Prüf mich')).id;
    await expectLater(
      decide(mod, id, CommentDecision.reject),
      refused(CommentFailureKind.invalid),
    );
    await expectLater(
      decide(mod, id, CommentDecision.reject, reason: CommentReason.other),
      refused(CommentFailureKind.invalid),
    );
    await expectLater(
      decide(account, id, CommentDecision.approve),
      refused(CommentFailureKind.notAllowed),
    );
    await expectLater(
      world.reviewer(account).queue(CommentQueue.pending),
      refused(CommentFailureKind.notAllowed),
    );
    await decide(
      mod,
      id,
      CommentDecision.reject,
      reason: CommentReason.other,
      note: 'Bitte ohne Namen',
    );
    final MyComment own = (await world.user(account).mine()).items.single;
    expect(own.state, CommentState.rejected);
    expect(own.reason, CommentReason.other);
    expect(own.note, 'Bitte ohne Namen');
  });

  test(
    'gemeldet und schon gelöscht: „angesehen“ schließt die Meldung ohne '
    'Folgen, „entfernen“ kostet das Vertrauen, beides einmal (F16)',
    () async {
      final String mod = await moderator();
      for (final (CommentDecision decision, CommentState next)
          in <(CommentDecision, CommentState)>[
            (CommentDecision.check, CommentState.visible),
            (CommentDecision.remove, CommentState.pending),
          ]) {
        final String account = await trusted(mod);
        final int fact = await world.newStory();
        await world.collect(account, fact);
        final String id = (await post(account, fact, 'Gemeldet $decision')).id;
        await world.report(id, await world.newAccount());
        await world.user(account).delete(id, operationId: newOperationId());
        final CommentToReview item =
            (await world.reviewer(mod).queue(CommentQueue.reported))
                .items
                .single;
        expect(item.text, isNull);
        expect(item.reportedText, 'Gemeldet $decision');

        final CommentReason? reason = decision.needsReason
            ? CommentReason.spam
            : null;
        expect(
          await decide(mod, id, decision, reason: reason),
          CommentState.deleted,
        );
        expect(
          (await world.reviewer(mod).queue(CommentQueue.reported)).items,
          isEmpty,
        );
        await expectLater(
          decide(mod, id, decision, reason: reason),
          refused(CommentFailureKind.conflict),
        );
        expect((await post(account, fact, 'Danach')).state, next);
      }
    },
  );

  test('aufräumen, Links und Wiederholung (F17)', () async {
    final Map<String, Object?> examples =
        jsonDecode(
              File(
                'test/features/comments/domain/comment_text_examples.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    List<String> of(String name) => (examples[name]! as List<Object?>).cast();
    final (String account, int fact) = await writer();
    for (final String link in of('links')) {
      await expectLater(
        post(account, fact, link),
        refused(CommentFailureKind.link),
        reason: link,
      );
    }
    for (final String text in <String>[...of('invisible'), 'a' * 501]) {
      await expectLater(
        post(account, fact, text),
        refused(CommentFailureKind.badLength),
      );
    }
    await expectLater(
      post(account, fact, 'Hallo', language: 'xx'),
      refused(CommentFailureKind.badLanguage),
    );
    await post(account, fact, 'Hallo');
    await expectLater(
      post(account, fact, ' Hallo\u200b'),
      refused(CommentFailureKind.repeated),
    );
    for (final String text in of('notLinks')) {
      final (String fresh, int story) = await writer();
      await post(fresh, story, text);
    }
    for (final Object? pair in examples['clean']! as List<Object?>) {
      final List<Object?> both = pair! as List<Object?>;
      if (both[1] == '') {
        continue;
      }
      final (String fresh, int story) = await writer();
      // U+0000 kommt nie an: die App nimmt es heraus, und weder JSON in
      // Postgres noch ein Textfeld kann es tragen.
      final String raw = (both[0]! as String).replaceAll('\u0000', '');
      await post(fresh, story, raw);
      expect((await world.user(fresh).page(story)).mine.single.text, both[1]);
    }
  });

  test('ein gesperrter Name fehlt allen außer der Moderation '
      '(F18)', () async {
    final String mod = await moderator();
    final (String account, int fact) = await writer();
    final String id = (await post(account, fact, 'Wer bin ich')).id;
    await world.banNameOf(account);
    final CommentToReview row =
        (await world.reviewer(mod).queue(CommentQueue.pending)).items
            .singleWhere((CommentToReview c) => c.id == id);
    expect(row.username, isNotNull);
    await decide(mod, id, CommentDecision.approve);
    expect((await world.user(null).page(fact)).items.single.username, isNull);
  });

  test('Hinweise zählen je Geschichte und erst ab dem Erscheinen '
      '(F20)', () async {
    final String mod = await moderator();
    final String author = await world.newAccount();
    final int first = await world.newStory(author: author);
    final int second = await world.newStory(author: author);
    final String account = await world.newAccount();
    await world.collect(account, first);
    await world.collect(account, second);
    final PostedComment waiting = await post(account, first, 'Montag');
    final PostedComment other = await post(account, second, 'Auch da');
    await decide(mod, other.id, CommentDecision.approve);
    final PostedComment own = await post(author, first, 'Von mir selbst');
    await decide(mod, own.id, CommentDecision.approve);

    CommentNews news = await world.user(author).news();
    expect(countsOf(news), <int, int>{second: 1});
    await world.user(author).markNewsSeen(first, until: news.serverTime);
    await world.passTime?.call(const Duration(days: 1));
    await decide(mod, waiting.id, CommentDecision.approve);
    news = await world.user(author).news();
    expect(countsOf(news), <int, int>{first: 1, second: 1});
    await world.user(author).markNewsSeen(first, until: news.serverTime);
    expect(countsOf(await world.user(author).news()), <int, int>{second: 1});
    expect(countsOf(await world.user(account).news()), isEmpty);
  });

  test('schreiben braucht Konto, Namen und die Geschichte in der '
      'Sammlung', () async {
    final int fact = await world.newStory();
    await expectLater(
      post(null, fact, 'Gast'),
      refused(CommentFailureKind.accountRequired),
    );
    final String nameless = await world.newAccount(hasName: false);
    await world.collect(nameless, fact);
    expect(
      (await world.user(nameless).page(fact)).permission.refusal,
      CommentFailureKind.usernameRequired,
    );
    await expectLater(
      post(nameless, fact, 'Ohne Namen'),
      refused(CommentFailureKind.usernameRequired),
    );
    final String stranger = await world.newAccount();
    await expectLater(
      post(stranger, fact, 'Nie da'),
      refused(CommentFailureKind.notCollected),
    );
  });
});

/// Wie viele neue je Geschichte.
Map<int, int> countsOf(CommentNews news) => news.stories.map(
  (int factId, StoryNews story) => MapEntry<int, int>(factId, story.count),
);
