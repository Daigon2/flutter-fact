import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/comment_text.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';

/// Ein Konto auf dem [FakeCommentServer].
class FakeAccount {
  FakeAccount(this.username);

  String? username;
  final Set<int> collected = <int>{};

  /// Fakten mit vor Ort geprüftem Besuch. Nur dafür gibt es Coins.
  final Set<int> visited = <int>{};
  final Set<String> blockedPeople = <String>{};
  final Set<String> blockedStoryAuthors = <String>{};
  int coins = 0;
  bool isModerator = false;
  bool isClosed = false;
}

/// Eine Geschichte auf dem [FakeCommentServer].
class FakeStory {
  FakeStory({
    this.titles = const <String, String>{'de': 'Der Turm', 'en': 'The tower'},
    this.author,
    this.showsAuthor = false,
    this.submissionId,
  });

  Map<String, String> titles;
  String? author;
  bool showsAuthor;
  String? submissionId;
  bool isArchived = false;
}

/// Eine Zeile `app.fact_comments`.
class FakeCommentRow {
  FakeCommentRow({
    required this.id,
    required this.factId,
    required this.author,
    required this.body,
    required this.language,
    required this.createdAt,
    required this.state,
    this.hasCoinSlot = false,
  });

  final String id;
  final int factId;
  final String author;
  final String language;
  final DateTime createdAt;
  final bool hasCoinSlot;
  String? body;
  CommentState state;
  DateTime? visibleAt;
  DateTime? approvedAt;
  DateTime? refusedAt;
  CommentReason? reason;
  String? note;
  final Map<String, String> openReports = <String, String>{};

  /// Zählt gegen das Vertrauen und die Schreibpause.
  bool get isSeriousRefusal =>
      refusedAt != null &&
      reason != CommentReason.outdated &&
      reason != CommentReason.spoiler;
}

/// Der Server aus Abschnitt 4 und 5 des Plans, im Speicher und so streng wie
/// dort beschrieben. Was hier geht, muss auch der echte annehmen; dafür ist
/// `comment_contract.dart` da.
class FakeCommentServer {
  FakeCommentServer({DateTime? now})
    : now = now ?? DateTime.utc(2026, 12, 23, 12);

  DateTime now;
  bool commentsEnabled = true;
  bool likesEnabled = true;

  /// `all`, `trusted` oder `none`.
  String reviewMode = 'trusted';
  int coinRule = 2;
  Set<String> reviewWords = <String>{'dummkopf'};
  Set<String> bannedNames = <String>{};

  final Map<String, FakeAccount> accounts = <String, FakeAccount>{};
  final Map<int, FakeStory> stories = <int, FakeStory>{};
  final List<FakeCommentRow> rows = <FakeCommentRow>[];
  final Map<(String, int), DateTime> likes = <(String, int), DateTime>{};
  final Set<(String, int)> paid = <(String, int)>{};
  final Map<(String, int), DateTime> newsSeen = <(String, int), DateTime>{};
  final Map<(String, String), (String, Object?)> _receipts =
      <(String, String), (String, Object?)>{};
  int _ids = 0;

  /// Jeder Aufruf, als Name und Konto, in Reihenfolge.
  final List<String> calls = <String>[];

  /// Die Kennungen jedes schreibenden Aufrufs, in Reihenfolge.
  final List<String> operations = <String>[];

  /// Was beim Schreiben ankam.
  final List<CommentDraft> drafts = <CommentDraft>[];

  /// Der nächste Aufruf mit diesem Namen scheitert, ohne dass etwas ankommt.
  final Map<String, List<CommentFailure>> failNext =
      <String, List<CommentFailure>>{};

  /// So viele Aufrufe mit diesem Namen gehen noch durch, danach fehlt das Netz.
  final Map<String, int> failAfter = <String, int>{};

  /// Beim nächsten Aufruf mit diesem Namen wird gebucht, die Antwort fehlt.
  final Set<String> loseAnswer = <String>{};

  /// Hält Antworten auf, bis der Test sie freigibt.
  final Map<String, Completer<void>> gates = <String, Completer<void>>{};

  FakeAccount account(String id, {String? username}) =>
      accounts.putIfAbsent(id, () => FakeAccount(username ?? id));

  FakeStory story(int id, [FakeStory? story]) =>
      stories.putIfAbsent(id, () => story ?? FakeStory());

  void passTime(Duration time) => now = now.add(time);

  CommentRepository asUser(String? account) => _FakeRepository(this, account);

  CommentReviewRepository asReviewer(String? account) =>
      _FakeReviewRepository(this, account);

  /// Legt einen schon sichtbaren Kommentar an, ohne die Regeln.
  FakeCommentRow seed(
    int factId,
    String author,
    String body, {
    Duration age = const Duration(hours: 2),
    CommentState state = CommentState.visible,
    String language = 'de',
    CommentReason? reason,
    String? note,
    bool isApproved = false,
  }) {
    account(author);
    story(factId);
    final DateTime at = now.subtract(age);
    final bool wasShown =
        state == CommentState.visible || state == CommentState.removed;
    final bool isRefused =
        state == CommentState.rejected || state == CommentState.removed;
    final FakeCommentRow row =
        FakeCommentRow(
            id: _nextId(),
            factId: factId,
            author: author,
            body: body,
            language: language,
            createdAt: at,
            state: state,
          )
          ..visibleAt = wasShown ? at : null
          ..approvedAt = isApproved ? at : null
          ..refusedAt = isRefused ? at : null
          ..reason = reason
          ..note = note;
    rows.add(row);
    return row;
  }

  String _nextId() => 'c${(_ids++).toString().padLeft(4, '0')}';

  Never fail(CommentFailureKind kind, [DateTime? until]) =>
      throw CommentFailure(kind, until: until);

  Future<T> _call<T>(String name, String? account, T Function() run) async {
    calls.add('$name:${account ?? 'gast'}');
    await gates[name]?.future;
    if (failNext[name] case final List<CommentFailure> planned
        when planned.isNotEmpty) {
      throw planned.removeAt(0);
    }
    if (failAfter[name] case final int left) {
      if (left == 0) {
        fail(CommentFailureKind.offline);
      }
      failAfter[name] = left - 1;
    }
    final T result = run();
    if (loseAnswer.remove(name)) {
      fail(CommentFailureKind.unclear);
    }
    return result;
  }

  /// `command_begin` und `command_finish`.
  T _once<T>(String account, String operation, String payload, T Function() f) {
    operations.add(operation);
    final (String, Object?)? receipt = _receipts[(account, operation)];
    if (receipt != null) {
      return receipt.$1 == payload
          ? receipt.$2 as T
          : fail(CommentFailureKind.invalid);
    }
    final T result = f();
    _receipts[(account, operation)] = (payload, result);
    return result;
  }

  String _registered(String? account) {
    final FakeAccount? known = accounts[account];
    if (known == null || known.isClosed) {
      fail(CommentFailureKind.accountRequired);
    }
    return account!;
  }

  bool _isBlockedStory(String? reader, FakeStory story) =>
      story.author != null &&
      (accounts[reader]?.blockedStoryAuthors.contains(story.author) ?? false);

  FakeStory _readable(String? reader, int factId) {
    final FakeStory? story = stories[factId];
    if (story == null || _isBlockedStory(reader, story)) {
      fail(CommentFailureKind.factUnavailable);
    }
    if (story.isArchived && !_mayWriteAt(reader, factId)) {
      fail(CommentFailureKind.factUnavailable);
    }
    return story;
  }

  bool _mayWriteAt(String? account, int factId) =>
      account != null &&
      ((accounts[account]?.collected.contains(factId) ?? false) ||
          stories[factId]?.author == account);

  Iterable<FakeCommentRow> _visibleTo(String? reader, int factId) => rows.where(
    (FakeCommentRow r) =>
        r.factId == factId &&
        r.state == CommentState.visible &&
        !accounts[r.author]!.isClosed &&
        !(accounts[reader]?.blockedPeople.contains(r.author) ?? false),
  );

  Iterable<FakeCommentRow> _by(String account) =>
      rows.where((FakeCommentRow r) => r.author == account);

  bool isTrusted(String account) {
    final DateTime since = now.subtract(const Duration(days: 90));
    return _by(account).where((r) => r.approvedAt != null).length >= 3 &&
        !_by(
          account,
        ).any((r) => r.isSeriousRefusal && r.refusedAt!.isAfter(since));
  }

  DateTime? _pausedUntil(String account) {
    final List<DateTime> refusals =
        _by(
            account,
          ).where((r) => r.isSeriousRefusal).map((r) => r.refusedAt!).toList()
          ..sort((DateTime a, DateTime b) => b.compareTo(a));
    if (refusals.length < 3) {
      return null;
    }
    final DateTime until = refusals[2].add(const Duration(days: 30));
    return until.isAfter(now) ? until : null;
  }

  DateTime? _dayLimitUntil(String account) {
    final DateTime since = now.subtract(const Duration(hours: 24));
    final List<DateTime> recent =
        _by(
            account,
          ).map((r) => r.createdAt).where((d) => d.isAfter(since)).toList()
          ..sort((DateTime a, DateTime b) => b.compareTo(a));
    return recent.length < 10 ? null : recent[9].add(const Duration(hours: 24));
  }

  CommentPermission permission(String? account, int factId) {
    final FakeAccount? known = accounts[account];
    if (known == null || known.isClosed) {
      return const CommentPermission.refused(
        CommentFailureKind.accountRequired,
      );
    }
    if (!commentsEnabled) {
      return const CommentPermission.refused(CommentFailureKind.disabled);
    }
    if (known.username == null) {
      return const CommentPermission.refused(
        CommentFailureKind.usernameRequired,
      );
    }
    if (stories[factId]!.isArchived) {
      return const CommentPermission.refused(CommentFailureKind.factArchived);
    }
    if (!_mayWriteAt(account, factId)) {
      return const CommentPermission.refused(CommentFailureKind.notCollected);
    }
    final int open = _by(account!)
        .where(
          (r) =>
              r.factId == factId &&
              (r.state == CommentState.pending ||
                  r.state == CommentState.visible),
        )
        .length;
    if (open >= 3) {
      return const CommentPermission.refused(CommentFailureKind.factLimit);
    }
    if (_dayLimitUntil(account) case final DateTime until) {
      return CommentPermission.refused(
        CommentFailureKind.dayLimit,
        until: until,
      );
    }
    if (_pausedUntil(account) case final DateTime until) {
      return CommentPermission.refused(CommentFailureKind.paused, until: until);
    }
    return const CommentPermission.granted();
  }

  bool _getsCoinSlot(String account, int factId) =>
      coinRule > 0 &&
      accounts[account]!.visited.contains(factId) &&
      !paid.contains((account, factId)) &&
      _by(account)
              .where(
                (r) =>
                    r.hasCoinSlot &&
                    r.createdAt.isAfter(
                      now.subtract(const Duration(hours: 24)),
                    ),
              )
              .length <
          5;

  String? _publicName(String account) {
    final String? name = accounts[account]!.username;
    return bannedNames.contains(name) ? null : name;
  }

  Comment _commentOf(FakeCommentRow row, String? reader) => Comment(
    id: row.id,
    text: row.body!,
    languageCode: row.language,
    state: row.state,
    shownAt: row.visibleAt ?? row.createdAt,
    isMine: row.author == reader,
    username: _publicName(row.author),
    isAuthor:
        stories[row.factId]!.showsAuthor &&
        stories[row.factId]!.author == row.author,
    reason: row.reason,
    note: row.note,
  );

  CommentPage _page(String? reader, int factId, String? cursor, int limit) {
    if (limit < 1 || limit > 50) {
      fail(CommentFailureKind.invalid);
    }
    _readable(reader, factId);
    final (DateTime, String)? after = cursor == null ? null : _decode(cursor);
    final List<FakeCommentRow> all = commentsEnabled
        ? (_visibleTo(reader, factId).toList()..sort(_newestFirst))
        : <FakeCommentRow>[];
    final List<FakeCommentRow> rest = after == null
        ? all
        : all
              .where(
                (r) =>
                    r.visibleAt!.isBefore(after.$1) ||
                    (r.visibleAt == after.$1 && r.id.compareTo(after.$2) < 0),
              )
              .toList();
    final List<FakeCommentRow> shown = rest.take(limit).toList();
    final CommentPermission can = permission(reader, factId);
    return CommentPage(
      commentsEnabled: commentsEnabled,
      likesEnabled: likesEnabled,
      serverTime: now,
      commentCount: all.length,
      likeCount: likesEnabled ? _likeCount(factId) : 0,
      isLiked: likes.containsKey((reader, factId)),
      permission: can,
      coinsPossible: can.refusal == null && _getsCoinSlot(reader!, factId),
      mine: <Comment>[
        if (cursor == null && commentsEnabled && reader != null)
          for (final FakeCommentRow r in _by(reader).toList().reversed)
            if (r.factId == factId &&
                r.state != CommentState.visible &&
                r.state != CommentState.deleted)
              _commentOf(r, reader),
      ],
      items: <Comment>[
        for (final FakeCommentRow r in shown) _commentOf(r, reader),
      ],
      nextCursor: rest.length > shown.length ? _encode(shown.last) : null,
    );
  }

  int _likeCount(int factId) => likes.keys
      .where((k) => k.$2 == factId && !accounts[k.$1]!.isClosed)
      .length;

  static int _newestFirst(FakeCommentRow a, FakeCommentRow b) {
    final int byTime = b.visibleAt!.compareTo(a.visibleAt!);
    return byTime != 0 ? byTime : b.id.compareTo(a.id);
  }

  String _encode(FakeCommentRow r) => base64Encode(
    utf8.encode('${(r.visibleAt ?? r.createdAt).toIso8601String()}|${r.id}'),
  );

  (DateTime, String) _decode(String cursor) {
    try {
      final List<String> parts = utf8.decode(base64Decode(cursor)).split('|');
      return (DateTime.parse(parts[0]), parts[1]);
    } on Object {
      fail(CommentFailureKind.invalid);
    }
  }

  PostedComment _post(String? reader, CommentDraft draft) {
    drafts.add(draft);
    final String account = _registered(reader);
    return _once(
      account,
      draft.operationId,
      'post|${draft.factId}|${draft.languageCode}|${draft.text}',
      () {
        if (!commentsEnabled) {
          fail(CommentFailureKind.disabled);
        }
        final FakeAccount who = accounts[account]!;
        if (who.username == null) {
          fail(CommentFailureKind.usernameRequired);
        }
        final FakeStory? story = stories[draft.factId];
        if (story == null || _isBlockedStory(account, story)) {
          fail(CommentFailureKind.factUnavailable);
        }
        final CommentPermission can = permission(account, draft.factId);
        if (can.refusal == CommentFailureKind.factArchived ||
            can.refusal == CommentFailureKind.notCollected) {
          fail(can.refusal!);
        }
        final String text = cleanCommentText(draft.text);
        final CommentTextIssue? issue = checkCommentText(text);
        if (issue == CommentTextIssue.empty ||
            issue == CommentTextIssue.tooLong) {
          fail(CommentFailureKind.badLength);
        }
        if (!const <String>{'de', 'en'}.contains(draft.languageCode)) {
          fail(CommentFailureKind.badLanguage);
        }
        if (issue == CommentTextIssue.link) {
          fail(CommentFailureKind.link);
        }
        final DateTime since = now.subtract(const Duration(hours: 24));
        if (_by(
          account,
        ).any((r) => r.body == text && r.createdAt.isAfter(since))) {
          fail(CommentFailureKind.repeated);
        }
        if (can.refusal case final CommentFailureKind refusal) {
          fail(refusal, can.until);
        }
        final bool isHit = hitsIn(text).isNotEmpty || text.contains('@');
        final bool isShown =
            !isHit &&
            (reviewMode == 'none' ||
                (reviewMode == 'trusted' && isTrusted(account)));
        final FakeCommentRow row = FakeCommentRow(
          id: _nextId(),
          factId: draft.factId,
          author: account,
          body: text,
          language: draft.languageCode,
          createdAt: now,
          state: isShown ? CommentState.visible : CommentState.pending,
          hasCoinSlot: _getsCoinSlot(account, draft.factId),
        );
        rows.add(row);
        if (isShown) {
          row.visibleAt = now;
        }
        return PostedComment(
          id: row.id,
          state: row.state,
          creditedCoins: isShown ? _pay(row) : 0,
          coinBalance: who.coins,
        );
      },
    );
  }

  List<String> hitsIn(String text) => <String>[
    for (final RegExpMatch word in RegExp(
      r'[\p{L}]+',
      unicode: true,
    ).allMatches(text.toLowerCase()))
      if (reviewWords.contains(word[0])) word[0]!,
  ];

  int _pay(FakeCommentRow row) {
    if (!row.hasCoinSlot ||
        coinRule == 0 ||
        !paid.add((row.author, row.factId))) {
      return 0;
    }
    accounts[row.author]!.coins += coinRule;
    return coinRule;
  }

  FakeCommentRow? row(String id) =>
      rows.where((FakeCommentRow r) => r.id == id).firstOrNull;

  void _delete(String? reader, String id, String operation) {
    final String account = _registered(reader);
    final FakeCommentRow? found = row(id);
    if (found == null || found.author != account) {
      fail(CommentFailureKind.notAllowed);
    }
    _once<void>(account, operation, 'delete|$id', () {
      found
        ..body = null
        ..state = CommentState.deleted;
    });
  }

  LikeState _setLiked(
    String? reader,
    int factId,
    String operation, {
    required bool liked,
  }) {
    final String account = _registered(reader);
    return _once(account, operation, 'like|$factId|$liked', () {
      final (String, int) key = (account, factId);
      if (!liked) {
        likes.remove(key);
      } else if (!likes.containsKey(key)) {
        final FakeStory? story = stories[factId];
        if (!likesEnabled ||
            story == null ||
            story.isArchived ||
            _isBlockedStory(account, story)) {
          fail(CommentFailureKind.factUnavailable);
        }
        final DateTime since = now.subtract(const Duration(hours: 24));
        if (likes.entries
                .where((e) => e.key.$1 == account && e.value.isAfter(since))
                .length >=
            500) {
          fail(CommentFailureKind.likeLimit);
        }
        likes[key] = now;
      }
      return (isLiked: likes.containsKey(key), likeCount: _likeCount(factId));
    });
  }

  MyCommentsPage _mine(String? reader, String? cursor) {
    final String account = _registered(reader);
    final (DateTime, String)? after = cursor == null ? null : _decode(cursor);
    final List<FakeCommentRow> all =
        _by(account).where((r) => r.state != CommentState.deleted).toList()
          ..sort((a, b) {
            final int byTime = b.createdAt.compareTo(a.createdAt);
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          });
    final List<FakeCommentRow> rest = after == null
        ? all
        : all
              .where(
                (r) =>
                    r.createdAt.isBefore(after.$1) ||
                    (r.createdAt == after.$1 && r.id.compareTo(after.$2) < 0),
              )
              .toList();
    final List<FakeCommentRow> shown = rest.take(20).toList();
    return (
      items: <MyComment>[
        for (final FakeCommentRow r in shown)
          MyComment(
            id: r.id,
            factId: r.factId,
            titles: _isBlockedStory(account, stories[r.factId]!)
                ? const <String, String>{}
                : stories[r.factId]!.titles,
            text: r.body!,
            state: r.state,
            createdAt: r.createdAt,
            reason: r.reason,
            note: r.note,
          ),
      ],
      nextCursor: rest.length <= shown.length
          ? null
          : base64Encode(
              utf8.encode(
                '${shown.last.createdAt.toIso8601String()}|${shown.last.id}',
              ),
            ),
    );
  }

  CommentNews _news(String? reader) {
    final String account = _registered(reader);
    final Map<int, StoryNews> news = <int, StoryNews>{};
    stories.forEach((int id, FakeStory story) {
      if (story.author != account) {
        return;
      }
      final DateTime? seen = newsSeen[(account, id)];
      final int fresh = _visibleTo(account, id)
          .where(
            (r) =>
                r.author != account &&
                (seen == null || r.visibleAt!.isAfter(seen)),
          )
          .length;
      if (fresh > 0) {
        news[id] = (count: fresh, submissionId: story.submissionId);
      }
    });
    return CommentNews(stories: news, serverTime: now);
  }

  void _markSeen(String? reader, int factId, DateTime until) {
    final String account = _registered(reader);
    final DateTime capped = until.isAfter(now) ? now : until;
    final DateTime? seen = newsSeen[(account, factId)];
    if (seen == null || capped.isAfter(seen)) {
      newsSeen[(account, factId)] = capped;
    }
  }

  /// Eine Meldung von [reporter], wie `report_content` sie anlegt.
  void report(String id, String reporter) {
    final FakeCommentRow found = row(id)!;
    if (found.state == CommentState.visible && found.author != reporter) {
      found.openReports[reporter] = found.body!;
    }
  }

  void _moderator(String? account) {
    if (accounts[account]?.isModerator != true) {
      fail(CommentFailureKind.notAllowed);
    }
  }

  int _recentRefusals(String account) => _by(account)
      .where(
        (r) =>
            r.isSeriousRefusal &&
            r.refusedAt!.isAfter(now.subtract(const Duration(days: 90))),
      )
      .length;

  CommentReviewPage _queue(
    String? account,
    CommentQueue queue,
    String? cursor,
  ) {
    _moderator(account);
    final List<FakeCommentRow> all = rows
        .where(
          (r) => switch (queue) {
            CommentQueue.pending => r.state == CommentState.pending,
            CommentQueue.reported => r.openReports.isNotEmpty,
            CommentQueue.unchecked =>
              r.state == CommentState.visible && r.approvedAt == null,
            CommentQueue.refused =>
              r.state == CommentState.rejected ||
                  r.state == CommentState.removed,
          },
        )
        .toList();
    if (queue == CommentQueue.unchecked) {
      all.sort((a, b) {
        final int byRefusal = (_recentRefusals(b.author) > 0 ? 1 : 0).compareTo(
          _recentRefusals(a.author) > 0 ? 1 : 0,
        );
        return byRefusal != 0 ? byRefusal : a.createdAt.compareTo(b.createdAt);
      });
    } else if (queue == CommentQueue.refused) {
      all.sort((a, b) => b.refusedAt!.compareTo(a.refusedAt!));
    } else {
      all.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    final int from = cursor == null
        ? 0
        : all.indexWhere((r) => r.id == cursor) + 1;
    final List<FakeCommentRow> shown = all.skip(from).take(50).toList();
    return (
      items: <CommentToReview>[
        for (final FakeCommentRow r in shown)
          CommentToReview(
            id: r.id,
            text: r.body,
            reportedText: r.openReports.values.firstOrNull,
            languageCode: r.language,
            state: r.state,
            createdAt: r.createdAt,
            factId: r.factId,
            factTitle: stories[r.factId]!.titles['de'],
            username: accounts[r.author]!.username,
            hits: hitsIn(r.body ?? r.openReports.values.firstOrNull ?? ''),
            recentRefusals: _recentRefusals(r.author),
            openReports: r.openReports.length,
          ),
      ],
      nextCursor: from + shown.length < all.length ? shown.last.id : null,
    );
  }

  CommentState _decide(
    String? account,
    String id,
    CommentDecision decision,
    CommentReason? reason,
    String? note,
    String operation,
  ) {
    _moderator(account);
    return _once(account!, operation, '$id|$decision|$reason|$note', () {
      if (decision.needsReason &&
          (reason == null ||
              (reason == CommentReason.other && (note ?? '').trim().isEmpty))) {
        fail(CommentFailureKind.invalid);
      }
      if ((note?.runes.length ?? 0) > commentNoteMaxLength) {
        fail(CommentFailureKind.invalid);
      }
      final FakeCommentRow found =
          row(id) ?? fail(CommentFailureKind.notAllowed);
      void refuse(CommentState next) {
        found
          ..state = next
          ..refusedAt = now
          ..reason = reason
          ..note = note
          ..openReports.clear();
      }

      void show() {
        found
          ..state = CommentState.visible
          ..visibleAt ??= now
          ..approvedAt = now
          ..refusedAt = null
          ..reason = null
          ..note = null;
        if (found.author != account) {
          _pay(found);
        }
      }

      switch ((decision, found.state)) {
        case (CommentDecision.approve, CommentState.pending):
          show();
        case (CommentDecision.reject, CommentState.pending):
          refuse(CommentState.rejected);
        case (CommentDecision.remove, CommentState.visible):
          refuse(CommentState.removed);
        case (CommentDecision.remove, CommentState.deleted)
            when found.openReports.isNotEmpty:
          refuse(CommentState.deleted);
        case (
          CommentDecision.restore,
          CommentState.rejected || CommentState.removed,
        ):
          show();
        case (CommentDecision.check, CommentState.deleted)
            when found.openReports.isNotEmpty:
          found.openReports.clear();
        case (CommentDecision.check, CommentState.visible):
          found
            ..approvedAt = now
            ..openReports.clear();
        case _:
          fail(CommentFailureKind.conflict);
      }
      return found.state;
    });
  }
}

class _FakeRepository implements CommentRepository {
  _FakeRepository(this._server, this._account);

  final FakeCommentServer _server;
  final String? _account;

  @override
  Future<CommentPage> page(int factId, {String? cursor, int limit = 20}) =>
      _server._call(
        'page',
        _account,
        () => _server._page(_account, factId, cursor, limit),
      );

  @override
  Future<PostedComment> post(CommentDraft draft) =>
      _server._call('post', _account, () => _server._post(_account, draft));

  @override
  Future<void> delete(String commentId, {required String operationId}) =>
      _server._call(
        'delete',
        _account,
        () => _server._delete(_account, commentId, operationId),
      );

  @override
  Future<LikeState> setLiked(
    int factId, {
    required bool liked,
    required String operationId,
  }) => _server._call(
    'like',
    _account,
    () => _server._setLiked(_account, factId, operationId, liked: liked),
  );

  @override
  Future<MyCommentsPage> mine({String? cursor}) =>
      _server._call('mine', _account, () => _server._mine(_account, cursor));

  @override
  Future<CommentNews> news() =>
      _server._call('news', _account, () => _server._news(_account));

  @override
  Future<void> markNewsSeen(int factId, {required DateTime until}) =>
      _server._call(
        'seen',
        _account,
        () => _server._markSeen(_account, factId, until),
      );
}

class _FakeReviewRepository implements CommentReviewRepository {
  _FakeReviewRepository(this._server, this._account);

  final FakeCommentServer _server;
  final String? _account;

  @override
  Future<CommentReviewPage> queue(CommentQueue queue, {String? cursor}) =>
      _server._call(
        'queue',
        _account,
        () => _server._queue(_account, queue, cursor),
      );

  @override
  Future<CommentState> decide(
    String commentId,
    CommentDecision decision, {
    required String operationId,
    CommentReason? reason,
    String? note,
  }) => _server._call(
    'decide',
    _account,
    () => _server._decide(
      _account,
      commentId,
      decision,
      reason,
      note,
      operationId,
    ),
  );
}
