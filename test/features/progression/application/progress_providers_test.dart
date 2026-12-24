import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository implements ProgressRepository {
  final Map<String, ProgressSnapshot> byAccount = <String, ProgressSnapshot>{};
  final List<String> reads = <String>[];
  bool fail = false;

  /// Hält die Antwort für ein Konto zurück.
  final Map<String, Completer<void>> hold = <String, Completer<void>>{};

  @override
  Future<ProgressSnapshot> read(String userId) async {
    reads.add(userId);
    await hold[userId]?.future;
    if (fail) {
      throw const ProgressUnavailable('SocketException');
    }
    return byAccount[userId] ?? ProgressSnapshot.zero;
  }
}

void main() {
  late _Repository repository;
  setUp(() {
    repository = _Repository()
      ..byAccount['a'] = const ProgressSnapshot(
        coinBalance: 150,
        xp: 60,
        score: 30,
      )
      ..byAccount['b'] = const ProgressSnapshot(
        coinBalance: 7,
        xp: 0,
        score: 0,
      );
  });

  ProviderContainer scope(String? account) {
    final container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(repository),
        progressionAccountProvider.overrideWithValue(account),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('ein Gast steht bei 0 und fragt den Server nicht', () async {
    final container = scope(null);

    expect(
      await container.read(progressProvider(null).future),
      ProgressSnapshot.zero,
    );
    expect(repository.reads, isEmpty);
  });

  test('ein Konto liest seinen Stand', () async {
    final container = scope('a');

    expect(
      await container.read(progressProvider('a').future),
      repository.byAccount['a'],
    );
    expect(repository.reads, <String>['a']);
  });

  test('der Kontowechsel vergisst den alten Stand', () async {
    // `.claude/rules/supabase.md`: kein Stand eines Kontos darf nach dem
    // Wechsel beim nächsten sichtbar bleiben.
    String? account = 'a';
    final container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(repository),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
    );
    addTearDown(container.dispose);
    container.listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);

    account = 'b';
    container.invalidate(progressionAccountProvider);
    await pumpEventQueue();

    expect(container.read(knownProgressProvider), repository.byAccount['b']);
  });

  group('folgt B direkt auf A (E-100)', () {
    late String? account;
    late ProviderContainer container;
    late ProviderSubscription<ProgressSnapshot?> shown;

    setUp(() async {
      account = 'a';
      container = ProviderContainer(
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          progressionAccountProvider.overrideWith((ref) => account),
        ],
        retry: (int count, Object error) => null,
      );
      addTearDown(container.dispose);
      shown = container.listen(knownProgressProvider, (_, _) {});
      await pumpEventQueue();
      expect(shown.read()?.coinBalance, 150);
    });

    void switchTo(String? next) {
      account = next;
      container.invalidate(progressionAccountProvider);
    }

    test('stehen die Münzen von A nicht bei B, solange B lädt', () async {
      repository.hold['b'] = Completer<void>();
      switchTo('b');
      await pumpEventQueue();
      expect(shown.read(), isNull);

      repository.hold['b']!.complete();
      await pumpEventQueue();
      expect(shown.read()?.coinBalance, 7);
    });

    test('stehen sie auch ohne Netz nicht da', () async {
      repository.fail = true;
      switchTo('b');
      await pumpEventQueue();
      expect(shown.read(), isNull);
    });

    test('landet eine späte Buchung von A nicht bei B', () async {
      switchTo('b');
      await pumpEventQueue();

      container
          .read(progressProvider('a').notifier)
          .applyServerTotals(coinBalance: 200, xp: 70, score: 40);
      await pumpEventQueue();

      expect(shown.read()?.coinBalance, 7);
    });

    test('kommt A zurück, wird neu gelesen', () async {
      switchTo('b');
      await pumpEventQueue();
      repository.byAccount['a'] = const ProgressSnapshot(
        coinBalance: 500,
        xp: 60,
        score: 30,
      );
      switchTo('a');
      await pumpEventQueue();
      expect(shown.read()?.coinBalance, 500);
    });
  });

  test('die Antwort einer Buchung ersetzt den Stand', () async {
    final container = scope('a')..listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);

    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 200, xp: 70, score: 40);

    expect(
      container.read(knownProgressProvider),
      const ProgressSnapshot(coinBalance: 200, xp: 70, score: 40),
    );
    expect(container.read(knownLevelProvider), levelForXp(70));
  });

  test('eine Buchung während des Lesens bleibt stehen (E-631)', () async {
    final container = scope('a')..listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);
    final Completer<void> slow = repository.hold['a'] = Completer<void>();
    container.invalidate(progressProvider('a'));
    await pumpEventQueue();

    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 200, xp: 70, score: 40);
    slow.complete();
    await pumpEventQueue();

    expect(container.read(knownProgressProvider)?.coinBalance, 200);
  });

  test(
    'eine Buchung von vor einem neuen Lesen überholt es nicht (E-631)',
    () async {
      final container = scope('a')..listen(knownProgressProvider, (_, _) {});
      await container.read(progressProvider('a').future);
      final ProgressNotifier notifier = container.read(
        progressProvider('a').notifier,
      );
      final Object sentAt = notifier.standing;
      // Ein Kauf dazwischen: der Kiosk lässt neu lesen.
      repository.byAccount['a'] = const ProgressSnapshot(
        coinBalance: 100,
        xp: 70,
        score: 40,
      );
      container.invalidate(progressProvider('a'));
      await pumpEventQueue();

      notifier.applyServerTotals(
        coinBalance: 200,
        xp: 70,
        score: 40,
        sentAt: sentAt,
      );
      await pumpEventQueue();

      expect(container.read(knownProgressProvider)?.coinBalance, 100);
    },
  );

  test('kommt sie erst während dieses Lesens an, überholt sie es auch '
      'nicht (E-631)', () async {
    final container = scope('a')..listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);
    final ProgressNotifier notifier = container.read(
      progressProvider('a').notifier,
    );
    final Object sentAt = notifier.standing;
    repository.byAccount['a'] = const ProgressSnapshot(
      coinBalance: 100,
      xp: 70,
      score: 40,
    );
    final Completer<void> slow = repository.hold['a'] = Completer<void>();
    container.invalidate(progressProvider('a'));
    await pumpEventQueue();

    notifier.applyServerTotals(
      coinBalance: 200,
      xp: 70,
      score: 40,
      sentAt: sentAt,
    );
    slow.complete();
    await pumpEventQueue();

    expect(container.read(knownProgressProvider)?.coinBalance, 100);
  });

  test('nach einer Buchung zählt ein neues Lesen wieder', () async {
    final container = scope('a')..listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);
    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 200, xp: 70, score: 40);
    repository.byAccount['a'] = const ProgressSnapshot(
      coinBalance: 100,
      xp: 70,
      score: 40,
    );
    container.invalidate(progressProvider('a'));
    await pumpEventQueue();

    expect(container.read(knownProgressProvider)?.coinBalance, 100);
  });

  test('zweimal kurz nacheinander gelesen gilt das zweite', () async {
    final container = scope('a')..listen(knownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);
    final Completer<void> slow = repository.hold['a'] = Completer<void>();
    container.invalidate(progressProvider('a'));
    await pumpEventQueue();
    repository.byAccount['a'] = const ProgressSnapshot(
      coinBalance: 100,
      xp: 70,
      score: 40,
    );
    container.invalidate(progressProvider('a'));
    await pumpEventQueue();
    slow.complete();
    await pumpEventQueue();

    expect(container.read(knownProgressProvider)?.coinBalance, 100);
  });

  group('nach einer längeren Pause (E-680)', () {
    late DateTime now;
    late int probes;

    ProviderContainer play(String? account) {
      now = DateTime.utc(2026, 12, 24, 12);
      probes = 0;
      final container = ProviderContainer(
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          progressionAccountProvider.overrideWithValue(account),
          loadRecoveryClockProvider.overrideWithValue(() => now),
          loadRecoveryProbeProvider.overrideWithValue(() async {
            probes++;
            return true;
          }),
        ],
      );
      addTearDown(container.dispose);
      container
        ..listen(loadRecoveryProvider, (_, _) {})
        ..listen(knownProgressProvider, (_, _) {});
      return container;
    }

    Future<void> comeBack(ProviderContainer container) async {
      final AppForegroundNotifier app = container.read(
        appForegroundProvider.notifier,
      )..apply(AppLifecycleState.paused);
      now = now.add(LoadRecovery.longAbsence);
      app.apply(AppLifecycleState.resumed);
      await pumpEventQueue();
    }

    test('steht da, was am zweiten Gerät dazukam', () async {
      final container = play('a');
      await pumpEventQueue();
      repository.byAccount['a'] = const ProgressSnapshot(
        coinBalance: 200,
        xp: 90,
        score: 60,
      );
      await comeBack(container);

      expect(container.read(knownProgressProvider)?.coinBalance, 200);
      expect(repository.reads, <String>['a', 'a']);
    });

    test('fragt ein Gast nichts', () async {
      final container = play(null);
      await pumpEventQueue();
      await comeBack(container);

      expect(repository.reads, isEmpty);
      expect(probes, 0);
    });

    test(
      'überholt das Lesen keine Buchung, die währenddessen ankommt',
      () async {
        final container = play('a');
        await pumpEventQueue();
        final Completer<void> slow = repository.hold['a'] = Completer<void>();
        await comeBack(container);
        expect(repository.reads, hasLength(2));
        expect(container.read(knownProgressProvider)?.coinBalance, 150);

        container
            .read(progressProvider('a').notifier)
            .applyServerTotals(coinBalance: 250, xp: 70, score: 40);
        slow.complete();
        await pumpEventQueue();

        expect(container.read(knownProgressProvider)?.coinBalance, 250);
      },
    );
  });

  test(
    'ohne Netz und ohne früheren Stand ist nichts bekannt (E-330)',
    () async {
      repository.fail = true;
      // Ohne `retry: null` wiederholt Riverpod 3 den Fehler selbst, mit
      // wachsender Pause, und der Future endet im Test nie.
      final container = ProviderContainer(
        overrides: [
          progressRepositoryProvider.overrideWithValue(repository),
          progressionAccountProvider.overrideWithValue('a'),
        ],
        retry: (int count, Object error) => null,
      );
      addTearDown(container.dispose);
      await expectLater(
        container.read(progressProvider('a').future),
        throwsA(isA<ProgressUnavailable>()),
      );

      expect(container.read(knownProgressProvider), isNull);
      expect(container.read(knownLevelProvider), isNull);
    },
  );
}
