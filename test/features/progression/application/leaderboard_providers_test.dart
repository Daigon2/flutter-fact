import 'dart:async';

import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_leaderboard_repository.dart';

void main() {
  late FakeLeaderboardRepository repository;
  late String? account;

  setUp(() {
    account = 'a';
    repository = FakeLeaderboardRepository()
      ..ownByAccount = <String, RankedPlayer?>{
        'a': const RankedPlayer(
          handle: 'ha',
          username: 'anna',
          score: 30,
          rank: 12,
        ),
        'b': const RankedPlayer(
          handle: 'hb',
          username: 'ben',
          score: 10,
          rank: 40,
        ),
        'neu': const RankedPlayer(
          handle: 'hn',
          username: 'neu',
          score: 0,
          rank: 1,
        ),
      };
  });

  ProviderContainer scope() {
    final container = ProviderContainer(
      overrides: [
        leaderboardRepositoryProvider.overrideWithValue(repository),
        progressRepositoryProvider.overrideWithValue(_Progress()),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    return container;
  }

  void switchTo(ProviderContainer container, String? next) {
    account = next;
    container.invalidate(progressionAccountProvider);
  }

  test('ein Gast hat keinen Platz und fragt den Server nicht', () async {
    account = null;
    final container = scope();

    expect(container.listen(ownRankProvider, (_, _) {}).read(), isNull);
    await pumpEventQueue();

    expect(repository.ownReads, isEmpty);
    expect(repository.topReads, 0);
  });

  test('der eigene Platz', () async {
    final container = scope();
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();

    expect(rank.read(), 12);
  });

  test('die Pille fragt nach global und dieser Woche, wie die PWA', () async {
    final container = scope();
    container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();

    expect(repository.ownFilters, <LeaderboardFilter>[
      const LeaderboardFilter(),
    ]);
  });

  test('die Auswahl beginnt bei Woche und global und wechselt', () {
    final container = scope();
    container.listen(leaderboardFilterProvider, (_, _) {});
    const berlin = CityId('berlin');

    expect(
      container.read(leaderboardFilterProvider),
      LeaderboardFilter.initial,
    );
    container.read(leaderboardFilterProvider.notifier)
      ..selectCity(berlin)
      ..selectPeriod(RankingPeriod.allTime);
    expect(
      container.read(leaderboardFilterProvider),
      const LeaderboardFilter(period: RankingPeriod.allTime, city: berlin),
    );
    container.read(leaderboardFilterProvider.notifier).selectCity(null);
    expect(
      container.read(leaderboardFilterProvider),
      const LeaderboardFilter(period: RankingPeriod.allTime),
    );
  });

  test('jede Liste fragt mit ihrem Filter, der eigene Platz auch', () async {
    const filter = LeaderboardFilter(
      period: RankingPeriod.allTime,
      city: CityId('berlin'),
    );
    repository.ownBoards[('a', filter)] = const RankedPlayer(
      handle: 'ha',
      username: 'anna',
      score: 90,
      rank: 3,
    );
    final container = scope();
    final list = container.listen(
      leaderboardProvider((account: 'a', filter: filter)),
      (_, _) {},
    );
    final own = container.listen(
      ownRankedPlayerProvider((account: 'a', filter: filter)),
      (_, _) {},
    );
    await pumpEventQueue();

    expect(list.read().hasValue, isTrue);
    expect(repository.topFilters, <LeaderboardFilter>[filter]);
    expect(own.read().value?.rank, 3);
  });

  test('ohne Punkte gibt es keinen Platz, auch nicht Platz 1', () async {
    account = 'neu';
    final container = scope();
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();

    expect(repository.ownReads, <String>['neu']);
    expect(rank.read(), isNull);
  });

  test('nach dem Kontowechsel ist der alte Platz sofort weg', () async {
    final container = scope();
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();
    repository.holdOwn['b'] = Completer<void>();

    switchTo(container, 'b');

    expect(rank.read(), isNull, reason: 'B lädt noch, A darf nicht dastehen');
    repository.holdOwn['b']!.complete();
    await pumpEventQueue();
    expect(rank.read(), 40);
  });

  test('eine späte Antwort für das alte Konto kommt nicht mehr an', () async {
    repository.holdOwn['a'] = Completer<void>();
    final container = scope();
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();

    switchTo(container, 'b');
    await pumpEventQueue();
    expect(rank.read(), 40);
    repository.holdOwn['a']!.complete();
    await pumpEventQueue();

    expect(rank.read(), 40);
  });

  test('scheitert B, steht nicht der Platz von A da', () async {
    final container = scope();
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();
    expect(rank.read(), 12);

    repository.offline = true;
    switchTo(container, 'b');
    await pumpEventQueue();

    expect(rank.read(), isNull);
  });

  test('ein neuer Punktestand lädt Platz und Liste neu', () async {
    final container = scope();
    container
      ..listen(ownRankProvider, (_, _) {})
      ..listen(
        leaderboardProvider((account: 'a', filter: LeaderboardFilter.initial)),
        (_, _) {},
      );
    await pumpEventQueue();
    // Das erste Laden des Punktestands ist keine Änderung.
    expect(repository.topReads, 1);
    expect(repository.ownReads, <String>['a']);

    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 50, xp: 40, score: 40);
    await pumpEventQueue();

    expect(repository.topReads, 2);
    expect(repository.ownReads, <String>['a', 'a']);
  });
}

class _Progress implements ProgressRepository {
  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 0, xp: 30, score: 30);
}
