import 'dart:async';

import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/application/ranking_visibility_provider.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_leaderboard_repository.dart';

/// Der Schalter „In der Rangliste zeigen“ (P10b): was dasteht, hat der Server
/// bestätigt.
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
      };
  });

  ProviderContainer scope() {
    final container = ProviderContainer(
      overrides: [
        leaderboardRepositoryProvider.overrideWithValue(repository),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<ProviderSubscription<AsyncValue<RankingVisibility>>> opened(
    ProviderContainer container, [
    String account = 'a',
  ]) async {
    final subscription = container.listen(
      rankingVisibilityProvider(account),
      (_, _) {},
    );
    await pumpEventQueue();
    return subscription;
  }

  Future<void> change(ProviderContainer container, {required bool visible}) =>
      container
          .read(rankingVisibilityProvider('a').notifier)
          .change(visible: visible);

  test('zeigt den Stand des Servers, nicht die Vorgabe', () async {
    repository.hidden.add('a');
    final shown = await opened(scope());

    expect(shown.read().value?.visible, isFalse);
  });

  test('während des Speicherns steht der bestätigte Stand da', () async {
    final container = scope();
    final shown = await opened(container);
    repository.holdWrite = Completer<void>();

    final saving = change(container, visible: false);
    await pumpEventQueue();

    expect(shown.read().value?.visible, isTrue);
    expect(shown.read().value?.isSaving, isTrue);

    repository.holdWrite!.complete();
    await saving;
    expect(shown.read().value?.visible, isFalse);
    expect(shown.read().value?.isSaving, isFalse);
    expect(shown.read().value?.saveFailed, isFalse);
  });

  test('ein zweiter Tipp während des Speicherns schreibt nicht', () async {
    final container = scope();
    await opened(container);
    repository.holdWrite = Completer<void>();
    final saving = change(container, visible: false);
    await change(container, visible: false);
    repository.holdWrite!.complete();
    await saving;

    expect(repository.visibilityWrites, <(String, bool)>[('a', false)]);
  });

  test('scheitert das Speichern, bleibt der alte Stand und sagt es', () async {
    final container = scope();
    final shown = await opened(container);
    repository.offline = true;

    await change(container, visible: false);

    expect(shown.read().value?.visible, isTrue);
    expect(shown.read().value?.saveFailed, isTrue);
    expect(shown.read().value?.isSaving, isFalse);

    repository.offline = false;
    await change(container, visible: false);
    expect(shown.read().value?.visible, isFalse);
    expect(shown.read().value?.saveFailed, isFalse);
  });

  test('ging nur die Antwort verloren, gilt, was der Server sagt', () async {
    final container = scope();
    final shown = await opened(container);
    repository.loseNextVisibilityAnswer = true;

    await change(container, visible: false);

    expect(repository.hidden, contains('a'));
    expect(shown.read().value?.visible, isFalse);
    expect(shown.read().value?.saveFailed, isFalse);
  });

  test('bestätigt der Server etwas anderes, gilt sein Stand', () async {
    final container = scope();
    final shown = await opened(container);
    repository.confirmInstead = true;

    await change(container, visible: false);

    expect(shown.read().value?.visible, isTrue);
    expect(shown.read().value?.saveFailed, isTrue);
  });

  test('nach dem Ausblenden ist der eigene Platz weg', () async {
    final container = scope();
    await opened(container);
    final rank = container.listen(ownRankProvider, (_, _) {});
    container.listen(
      leaderboardProvider((account: 'a', filter: LeaderboardFilter.initial)),
      (_, _) {},
    );
    await pumpEventQueue();
    expect(rank.read(), 12);
    final int listReads = repository.topReads;

    await change(container, visible: false);
    await pumpEventQueue();

    expect(rank.read(), isNull);
    expect(repository.topReads, listReads + 1);
  });

  test('lässt sich der Platz danach nicht lesen, bleibt der alte nicht '
      'stehen', () async {
    final container = scope();
    await opened(container);
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();
    expect(rank.read(), 12);
    repository.offlineAfterWrite = true;

    await change(container, visible: false);
    await pumpEventQueue();

    expect(rank.read(), isNull);
  });

  test('wer das Profil beim Speichern verlässt, sieht im Reisebuch trotzdem '
      'keinen alten Platz', () async {
    final container = scope();
    final shown = await opened(container);
    final rank = container.listen(ownRankProvider, (_, _) {});
    await pumpEventQueue();
    repository.holdWrite = Completer<void>();
    final saving = change(container, visible: false);

    shown.close();
    await pumpEventQueue();
    repository.holdWrite!.complete();
    await saving;
    await pumpEventQueue();

    expect(rank.read(), isNull);
  });

  test('ein anderes Konto beginnt ohne den Stand des vorigen', () async {
    repository.hidden.add('a');
    final container = scope();
    final current = Provider.autoDispose<AsyncValue<RankingVisibility>>(
      (ref) => ref.watch(
        rankingVisibilityProvider(ref.watch(progressionAccountProvider)!),
      ),
    );
    final shown = container.listen(current, (_, _) {});
    await pumpEventQueue();
    expect(shown.read().value?.visible, isFalse);

    repository.holdRead = Completer<void>();
    account = 'b';
    container.invalidate(progressionAccountProvider);
    await pumpEventQueue();
    expect(shown.read().value, isNull, reason: 'B lädt noch');

    repository.holdRead!.complete();
    await pumpEventQueue();
    expect(shown.read().value?.visible, isTrue);
  });

  test('eine späte Antwort für A ändert B nicht', () async {
    final container = scope();
    await opened(container);
    final other = await opened(container, 'b');
    repository.holdWrite = Completer<void>();
    final saving = change(container, visible: false);

    repository.holdWrite!.complete();
    await saving;
    await pumpEventQueue();

    expect(other.read().value?.visible, isTrue);
    expect(repository.visibilityWrites, <(String, bool)>[('a', false)]);
  });
}
