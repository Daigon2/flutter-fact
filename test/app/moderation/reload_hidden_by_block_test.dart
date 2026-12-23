import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/moderation/fake_moderation_repository.dart';
import '../../features/progression/fake_leaderboard_repository.dart';

/// Nach dem Aufheben eines Blocks ist wieder da, was er ausgeblendet hat
/// (P98). Die Verdrahtung ist die aus `bootstrap()`.
void main() {
  const Fact story = Fact(
    id: FactId(1),
    categoryId: 'hist',
    content: FactText(title: 'Die Nachbarin', body: 'Sie wusste alles.'),
    isUserCreated: true,
  );
  const LeaderboardKey board = (
    account: 'user-a',
    filter: LeaderboardFilter.initial,
  );

  late List<Fact> published;
  late FakeLeaderboardRepository leaderboard;
  late ProviderContainer container;

  setUp(() {
    published = <Fact>[];
    leaderboard = FakeLeaderboardRepository();
    container = ProviderContainer(
      overrides: [
        moderationRepositoryProvider.overrideWithValue(
          FakeModerationRepository(),
        ),
        moderationAccountProvider.overrideWithValue('user-a'),
        moderationReloadProvider.overrideWith(reloadHiddenByBlock),
        allFactsProvider.overrideWith((ref) async => published),
        leaderboardRepositoryProvider.overrideWithValue(leaderboard),
      ],
    );
    addTearDown(container.dispose);
  });

  test('die Geschichten stehen wieder in jeder Anzeige der Fakten', () async {
    container.listen(allFactsProvider, (_, _) {});
    expect(await container.read(allFactsProvider.future), isEmpty);

    published = <Fact>[story];
    await container
        .read(moderationProvider.notifier)
        .unblock(const BlockedStoryAuthor(blockId: 'b'));

    expect(await container.read(allFactsProvider.future), <Fact>[story]);
  });

  test('auch der Name an einer Geschichte kommt zurück, wenn die Person '
      'selbst blockiert war (P111)', () async {
    // `author_name` hängt am Block der Person, nicht nur an dem der Geschichten.
    published = <Fact>[story];
    container.listen(allFactsProvider, (_, _) {});
    await container.read(allFactsProvider.future);

    published = <Fact>[story.copyWith(authorName: 'bert')];
    await container
        .read(moderationProvider.notifier)
        .unblock(const BlockedPlayer(blockId: 'b', username: 'bert'));

    expect(
      (await container.read(allFactsProvider.future)).single.authorName,
      'bert',
    );
  });

  test('die Person steht wieder in der Rangliste', () async {
    container.listen(leaderboardProvider(board), (_, _) {});
    expect(await container.read(leaderboardProvider(board).future), isEmpty);

    const RankedPlayer bert = RankedPlayer(
      handle: 'h',
      username: 'bert',
      score: 5,
      rank: 1,
    );
    leaderboard.players = const <RankedPlayer>[bert];
    await container
        .read(moderationProvider.notifier)
        .unblock(const BlockedPlayer(blockId: 'b', username: 'bert'));

    expect(
      await container.read(leaderboardProvider(board).future),
      <RankedPlayer>[bert],
    );
  });
}
