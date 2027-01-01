import 'dart:convert';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/comments/comment_contract.dart';
import 'support/device.dart';
import 'support/world.dart';

/// Kommentare und Herzen (P129g): derselbe Vertragssatz, den der Fake hält,
/// dazu, was nur ein echter Server zeigen kann: mehrere Anfragen zugleich.
void commentsContract(World Function() world) {
  late _StackWorld comments;

  setUpAll(() async {
    comments = _StackWorld(world(), moderator: await world().person('mod'));
    // Ab Werk ist beides aus. Und die Listen der Moderation zeigen je fünfzig:
    // was ein früherer Lauf liegen ließ, stünde sonst davor.
    await world().stack.sql('''
with moderator as (
  insert into private.user_roles (user_id, role, granted_by)
  values ('${comments.moderator.id}', 'moderator', '${comments.moderator.id}')
), cleared as (delete from app.fact_comments)
update private.comment_settings
set comments_enabled = true, likes_enabled = true returning id''');
  });

  group('Supabase', () {
    commentContract('Supabase', () => comments);

    test('acht Anfragen zugleich bringen nicht mehr als drei Kommentare '
        '(F7)', () async {
      final String account = await comments.newAccount();
      final int fact = await comments.newStory();
      await comments.collect(account, fact);
      Future<CommentFailureKind?> post(int i) async {
        try {
          await comments
              .user(account)
              .post(
                CommentDraft(
                  factId: fact,
                  text: 'Zugleich $i',
                  languageCode: 'de',
                  operationId: newOperationId(),
                ),
              );
          return null;
        } on CommentFailure catch (failure) {
          return failure.kind;
        }
      }

      final List<CommentFailureKind?> answers = await Future.wait(
        List<Future<CommentFailureKind?>>.generate(8, post),
      );
      expect(answers.where((CommentFailureKind? k) => k == null), hasLength(3));
      expect(
        answers.where(
          (CommentFailureKind? k) => k == CommentFailureKind.factLimit,
        ),
        hasLength(5),
      );
      expect((await comments.user(account).page(fact)).mine, hasLength(3));
    });

    test('ein Hinweis nennt die Einreichung, unter der die Verfasserin ihre '
        'Geschichte findet', () async {
      final String author = await comments.newAccount();
      final int story = await comments.newStory(author: author);
      final String account = await comments.newAccount();
      await comments.collect(account, story);
      final PostedComment posted = await comments
          .user(account)
          .post(
            CommentDraft(
              factId: story,
              text: 'Schön erzählt',
              languageCode: 'de',
              operationId: newOperationId(),
            ),
          );
      await comments.moderator.commentReview.decide(
        posted.id,
        CommentDecision.approve,
        operationId: newOperationId(),
      );
      final MySubmission mine =
          (await comments.devices[author]!.submissions.mine(author)).single;
      expect(
        (await comments.user(author).news()).stories[story]!.submissionId,
        mine.id,
      );
    });
  });
}

/// Konten und Geschichten entstehen auf den Wegen der App. SQL nimmt der Lauf
/// nur für das, was dort niemand kann.
class _StackWorld implements CommentWorld {
  _StackWorld(this._world, {required this.moderator});

  final World _world;

  /// Das eine Konto mit der Rolle `moderator`.
  final Device moderator;

  /// Jedes Konto auf seinem Handy.
  late final Map<String, Device> devices = <String, Device>{
    moderator.id: moderator,
  };

  /// Schreibt die Geschichten, bei denen der Test nicht nach ihr fragt. Nach
  /// fünf kommt die nächste dran: mehr als zehn am Tag nimmt der Server nicht.
  String? _someAuthor;
  int _storiesBySomeAuthor = 0;
  int _next = 0;

  static final StoryPlace _place = StoryPlace.picked(
    latitude: 51.5341,
    longitude: 9.9357,
  );

  @override
  Future<String> newAccount({
    bool hasName = true,
    bool isModerator = false,
  }) async {
    if (isModerator) {
      return moderator.id;
    }
    final String name = 'k${_next++}';
    final Device device = hasName
        ? await _world.person(name)
        : await _withoutName(name);
    devices[device.id] = device;
    return device.id;
  }

  Future<Device> _withoutName(String name) async {
    final Device device = Device(_world.stack);
    await device.auth.signUpWithPassword(
      email: _world.emailOf(name),
      password: newOperationId(),
      name: '',
    );
    return device;
  }

  @override
  Future<int> newStory({String? author, bool showsAuthor = false}) async {
    if (author == null) {
      if (_storiesBySomeAuthor++ % 5 == 0) {
        _someAuthor = await newAccount();
      }
      author = _someAuthor!;
    }
    final Device device = devices[author]!;
    final StoryDraft draft = StoryDraft(
      title: 'Geschichte ${_next++} "${_world.run}"',
      body:
          'Hinter der grünen Tür lag bis 1912 eine Druckerei. '
          'Wer genau hinsieht, findet am Rahmen noch den Haken für die Glocke.',
      languageCode: 'de',
      categoryId: 'hist',
      source: 'Stadtarchiv',
      place: _place,
      showsAuthorName: showsAuthor,
    );
    final SubmissionReceipt saved = await device.submissions.save(
      author,
      submissionId: null,
      expectedVersion: 0,
      payload: jsonEncode(
        draft.payload(
          languageCode: 'de',
          cityId: _world.city.id.value,
          canShowName: true,
        ),
      ),
      operation: newOperationId(),
    );
    final SubmissionReceipt sent = await device.submissions.submit(
      author,
      submissionId: saved.submissionId,
      expectedVersion: saved.version,
      operation: newOperationId(),
    );
    final Map<String, Object?> approved = await _world.editor.command(
      'approve_new_fact_submission',
      <String, Object?>{
        'p_id': sent.submissionId,
        'p_expected_version': sent.version,
        'p_quality_score': 2,
        'p_translations': <Object?>[
          <String, Object?>{
            'language_code': 'en',
            'title': 'Story',
            'body': 'Behind the green door was a print shop until 1912.',
          },
        ],
        'p_corrections': null,
        'p_reason': 'Belegt',
      },
    );
    return (approved['fact_id']! as num).toInt();
  }

  @override
  Future<void> collect(String account, int factId, {bool onSite = true}) async {
    final Device device = devices[account]!;
    if (!onSite) {
      return device.collection.recordOffline(
        factId: factId,
        operationId: newOperationId(),
      );
    }
    await device.collection.collect(
      CollectAttempt(
        factId: factId,
        latitude: _place.latitude,
        longitude: _place.longitude,
        accuracyMeters: 8,
        measuredAtUtc: DateTime.now().toUtc(),
        operationId: newOperationId(),
      ),
    );
  }

  @override
  Future<void> archive(int factId) async {
    final List<Map<String, Object?>> rows = await _world.stack.sql(
      'select version from app.facts where id = $factId',
    );
    await _world.editor.command('archive_fact', <String, Object?>{
      'p_id': factId,
      'p_expected_version': rows.single['version'],
      'p_reason': 'P129g',
    });
  }

  @override
  Future<void> block(
    String reader,
    String person, {
    bool onlyStories = false,
  }) async {
    final Map<String, Object?> row = (await _world.stack.sql('''
select public_handle,
  (select max(id) from app.facts where author_id = p.id) as story
from app.profiles p where id = '$person\'''')).single;
    await devices[reader]!.moderation.block(
      onlyStories
          ? StoryTarget((row['story']! as num).toInt())
          : PlayerTarget(row['public_handle']! as String),
    );
  }

  @override
  Future<void> report(String commentId, String reporter) => devices[reporter]!
      .moderation
      .report(CommentTarget(commentId), ReportReason.offensive);

  @override
  Future<void> banNameOf(String account) => _world.stack.sql('''
insert into private.username_blocked_terms (term)
select replace(username, '_', '') from app.profiles where id = '$account'
returning term''');

  @override
  Future<int> coinsOf(String account) async =>
      (await devices[account]!.progress.read(account)).coinBalance;

  @override
  Future<void> Function(Duration time)? get passTime => null;

  @override
  CommentRepository user(String? account) =>
      (account == null ? _world.guest : devices[account]!).comments;

  @override
  CommentReviewRepository reviewer(String account) =>
      devices[account]!.commentReview;
}
