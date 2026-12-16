import 'dart:async';

import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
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
    container.listen(shownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);

    account = 'b';
    container.invalidate(progressionAccountProvider);
    await pumpEventQueue();

    expect(container.read(shownProgressProvider), repository.byAccount['b']);
  });

  group('folgt B direkt auf A (E-100)', () {
    late String? account;
    late ProviderContainer container;
    late ProviderSubscription<ProgressSnapshot> shown;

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
      shown = container.listen(shownProgressProvider, (_, _) {});
      await pumpEventQueue();
      expect(shown.read().coinBalance, 150);
    });

    void switchTo(String? next) {
      account = next;
      container.invalidate(progressionAccountProvider);
    }

    test('stehen die Münzen von A nicht bei B, solange B lädt', () async {
      repository.hold['b'] = Completer<void>();
      switchTo('b');
      await pumpEventQueue();
      expect(shown.read(), ProgressSnapshot.zero);

      repository.hold['b']!.complete();
      await pumpEventQueue();
      expect(shown.read().coinBalance, 7);
    });

    test('stehen sie auch ohne Netz nicht da', () async {
      repository.fail = true;
      switchTo('b');
      await pumpEventQueue();
      expect(shown.read(), ProgressSnapshot.zero);
    });

    test('landet eine späte Buchung von A nicht bei B', () async {
      switchTo('b');
      await pumpEventQueue();

      container
          .read(progressProvider('a').notifier)
          .applyServerTotals(coinBalance: 200, xp: 70, score: 40);
      await pumpEventQueue();

      expect(shown.read().coinBalance, 7);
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
      expect(shown.read().coinBalance, 500);
    });
  });

  test('die Antwort einer Buchung ersetzt den Stand', () async {
    final container = scope('a')..listen(shownProgressProvider, (_, _) {});
    await container.read(progressProvider('a').future);

    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 200, xp: 70, score: 40);

    expect(
      container.read(shownProgressProvider),
      const ProgressSnapshot(coinBalance: 200, xp: 70, score: 40),
    );
    expect(container.read(shownLevelProvider), levelForXp(70));
  });

  test('ohne Netz zeigt die Karte 0 und keinen Fehler', () async {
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

    expect(container.read(shownProgressProvider), ProgressSnapshot.zero);
    expect(
      container.read(shownLevelProvider),
      const LevelInfo(level: 1, percent: 0),
    );
  });
}
