import 'dart:async';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_medal_repository.dart';

class _Progress implements ProgressRepository {
  bool offline = false;
  Completer<void>? hold;
  ProgressSnapshot answer = const ProgressSnapshot(
    coinBalance: 150,
    xp: 60,
    score: 30,
  );

  @override
  Future<ProgressSnapshot> read(String userId) async {
    await hold?.future;
    if (offline) {
      throw const ProgressUnavailable('SocketException');
    }
    return answer;
  }
}

/// E-330: ohne Netz steht der letzte bekannte Stand da, und wer noch keinen
/// hat, sieht „unbekannt“ und keine Null (P117).
void main() {
  late InMemoryKeyValueStore device;
  late _Progress progress;
  late FakeMedalRepository medals;
  late String? account;

  setUp(() {
    device = InMemoryKeyValueStore();
    progress = _Progress();
    medals = FakeMedalRepository()
      ..boards['a'] = medalBoardWith(tier: MedalTier.silver);
    account = 'a';
  });

  /// Ein Start der App auf demselben Gerät.
  ProviderContainer start() {
    final container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(progress),
        medalRepositoryProvider.overrideWithValue(medals),
        lastStandingStoreProvider.overrideWithValue(
          KeyValueLastStandingStore(device),
        ),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    container
      ..listen(knownProgressProvider, (_, _) {})
      ..listen(earnedMedalCountProvider, (_, _) {});
    return container;
  }

  void goOffline() {
    progress.offline = true;
    medals.error = StateError('offline');
  }

  test(
    'nach einem Start mit Netz kennt der nächste ohne Netz den Stand',
    () async {
      start();
      await pumpEventQueue();

      goOffline();
      final ProviderContainer second = start();
      await pumpEventQueue();

      expect(second.read(knownProgressProvider), progress.answer);
      expect(second.read(knownProgressProvider), progress.answer);
      expect(second.read(knownLevelProvider)!.level, greaterThan(1));
      expect(second.read(progressLoadFailedProvider), isTrue);
      expect(second.read(earnedMedalCountProvider), 1);
    },
  );

  test('schon während des Ladens steht der letzte Stand da', () async {
    start();
    await pumpEventQueue();
    progress.hold = Completer<void>();

    final ProviderContainer second = start();
    await pumpEventQueue();

    expect(second.read(knownProgressProvider), progress.answer);
    expect(second.read(progressLoadFailedProvider), isFalse);
  });

  test('ohne Netz und ohne früheren Stand ist er unbekannt, nicht 0', () async {
    goOffline();
    final ProviderContainer container = start();
    await pumpEventQueue();

    expect(container.read(knownProgressProvider), isNull);
    expect(container.read(earnedMedalCountProvider), isNull);
  });

  test('ein Gast steht wirklich bei 0', () async {
    account = null;
    goOffline();
    final ProviderContainer container = start();
    await pumpEventQueue();

    expect(container.read(knownProgressProvider), ProgressSnapshot.zero);
    expect(container.read(earnedMedalCountProvider), 0);
    expect(container.read(progressLoadFailedProvider), isFalse);
  });

  test('auch eine Buchung wird gemerkt', () async {
    final ProviderContainer first = start();
    await pumpEventQueue();
    first
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 200, xp: 70, score: 40);
    first.read(progressProvider('a').notifier).applyCoinBalance(90);
    await pumpEventQueue();

    goOffline();
    final ProviderContainer second = start();
    await pumpEventQueue();
    expect(
      second.read(knownProgressProvider),
      const ProgressSnapshot(coinBalance: 90, xp: 70, score: 40),
    );
  });

  test('das nächste Konto sieht den Stand des vorigen nicht', () async {
    start();
    await pumpEventQueue();

    goOffline();
    account = 'b';
    final ProviderContainer second = start();
    await pumpEventQueue();

    expect(second.read(knownProgressProvider), isNull);
    expect(second.read(earnedMedalCountProvider), isNull);
  });

  test(
    'eine Antwort nach dem Abmelden schreibt nichts mehr ans Gerät',
    () async {
      progress.hold = Completer<void>();
      medals.gate = Completer<void>();
      final ProviderContainer container = start()
        ..listen(progressProvider('a'), (_, _) {})
        ..listen(myMedalsProvider('a'), (_, _) {});
      await pumpEventQueue();

      account = null;
      container.invalidate(progressionAccountProvider);
      await pumpEventQueue();
      progress.hold!.complete();
      medals.gate!.complete();
      await pumpEventQueue();

      expect(
        device.readString(KeyValueLastStandingStore.progressKeyFor('a')),
        isNull,
      );
      expect(
        device.readString(KeyValueLastStandingStore.medalsKeyFor('a')),
        isNull,
      );
    },
  );

  test('Unlesbares am Gerät gilt als unbekannt', () {
    for (final String raw in <String>['', 'x', '1,2', '1,2,x', '-1,2,3']) {
      final store = KeyValueLastStandingStore(
        InMemoryKeyValueStore(<String, Object>{
          KeyValueLastStandingStore.progressKeyFor('a'): raw,
          KeyValueLastStandingStore.medalsKeyFor('a'): raw,
        }),
      );
      expect(store.readProgress('a'), isNull, reason: raw);
      expect(store.readMedalCount('a'), isNull, reason: raw);
    }
  });
}
