import 'dart:async';

import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_medal_repository.dart';

class _Progress implements ProgressRepository {
  final Map<String, ProgressSnapshot> byAccount = <String, ProgressSnapshot>{};

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      byAccount[userId] ?? ProgressSnapshot.zero;
}

/// Medaillen je Konto (P23, E-100).
void main() {
  late FakeMedalRepository medals;
  late _Progress progress;
  late ProviderContainer container;
  String? account;

  setUp(() {
    account = 'a';
    medals = FakeMedalRepository()
      ..boards['a'] = medalBoardWith(tier: MedalTier.silver)
      ..boards['b'] = medalBoardWith(tier: null, value: 3);
    progress = _Progress();
    container = ProviderContainer(
      overrides: [
        medalRepositoryProvider.overrideWithValue(medals),
        progressRepositoryProvider.overrideWithValue(progress),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
  });

  test('ein Gast hat null Medaillen und fragt nicht', () async {
    account = null;
    container.invalidate(progressionAccountProvider);

    expect(container.read(earnedMedalCountProvider), 0);
    expect(medals.calls, isEmpty);
  });

  test('ein Konto liest seinen Stand', () async {
    final MedalBoard board = await container.read(myMedalsProvider('a').future);

    expect(board.medals.first.tier, MedalTier.silver);
    expect(medals.calls, <String>['a']);
  });

  test(
    'der Zähler zeigt nach einem Kontowechsel nie den vorigen Stand',
    () async {
      final ProviderSubscription<int?> count = container.listen(
        earnedMedalCountProvider,
        (_, _) {},
      );
      await container.read(myMedalsProvider('a').future);
      expect(count.read(), 1);

      medals.gate = Completer<void>();
      account = 'b';
      container.invalidate(progressionAccountProvider);
      expect(
        count.read(),
        isNull,
        reason: 'B lädt noch, A darf nicht stehen bleiben',
      );

      medals.gate!.complete();
      await container.read(myMedalsProvider('b').future);
      expect(count.read(), 0);
    },
  );

  test('nach einem Fehler bleibt die zuletzt bekannte Zahl (E-330)', () async {
    final ProviderSubscription<int?> count = container.listen(
      earnedMedalCountProvider,
      (_, _) {},
    );
    await container.read(myMedalsProvider('a').future);
    expect(count.read(), 1);

    medals.error = StateError('offline');
    container.invalidate(myMedalsProvider('a'));
    await expectLater(
      container.read(myMedalsProvider('a').future),
      throwsStateError,
    );
    expect(count.read(), 1);
  });

  test('ein neuer Spielstand liest die Medaillen neu', () async {
    final ProviderSubscription<AsyncValue<MedalBoard>> board = container.listen(
      myMedalsProvider('a'),
      (_, _) {},
    );
    container.listen(progressProvider('a'), (_, _) {});
    await container.read(progressProvider('a').future);
    await container.read(myMedalsProvider('a').future);
    expect(medals.calls, <String>['a']);

    medals.boards['a'] = medalBoardWith(tier: MedalTier.gold);
    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 10, xp: 5, score: 5);
    await container.read(myMedalsProvider('a').future);

    expect(medals.calls, <String>['a', 'a']);
    expect(board.read().value?.medals.first.tier, MedalTier.gold);
  });
}
