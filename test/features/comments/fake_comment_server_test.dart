import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';

import 'comment_contract.dart';
import 'fake_comment_server.dart';

/// Der Fake hält den Vertrag. Derselbe Satz läuft später gegen den Stapel.
void main() => commentContract('Fake', _FakeWorld.new);

class _FakeWorld implements CommentWorld {
  final FakeCommentServer _server = FakeCommentServer();
  int _next = 0;

  @override
  Future<String> newAccount({
    bool hasName = true,
    bool isModerator = false,
  }) async {
    final String id = 'konto${_next++}';
    _server.account(id)
      ..username = hasName ? id : null
      ..isModerator = isModerator;
    return id;
  }

  @override
  Future<int> newStory({String? author, bool showsAuthor = false}) async {
    final int id = 1000 + _next++;
    _server.story(id, FakeStory(author: author, showsAuthor: showsAuthor));
    return id;
  }

  @override
  Future<void> collect(String account, int factId, {bool onSite = true}) async {
    _server.accounts[account]!.collected.add(factId);
    if (onSite) {
      _server.accounts[account]!.visited.add(factId);
    }
  }

  @override
  Future<void> archive(int factId) async =>
      _server.stories[factId]!.isArchived = true;

  @override
  Future<void> block(
    String reader,
    String person, {
    bool onlyStories = false,
  }) async => onlyStories
      ? _server.accounts[reader]!.blockedStoryAuthors.add(person)
      : _server.accounts[reader]!.blockedPeople.add(person);

  @override
  Future<void> report(String commentId, String reporter) async =>
      _server.report(commentId, reporter);

  @override
  Future<void> banNameOf(String account) async =>
      _server.bannedNames.add(_server.accounts[account]!.username!);

  @override
  Future<int> coinsOf(String account) async => _server.accounts[account]!.coins;

  @override
  Future<void> Function(Duration time) get passTime =>
      (Duration time) async => _server.passTime(time);

  @override
  CommentRepository user(String? account) => _server.asUser(account);

  @override
  CommentReviewRepository reviewer(String account) =>
      _server.asReviewer(account);
}
