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

  @override
  Future<ProgressSnapshot> read(String userId) async {
    reads.add(userId);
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
      await container.read(progressProvider.future),
      ProgressSnapshot.zero,
    );
    expect(repository.reads, isEmpty);
  });

  test('ein Konto liest seinen Stand', () async {
    final container = scope('a');

    expect(
      await container.read(progressProvider.future),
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
    await container.read(progressProvider.future);

    account = 'b';
    container.invalidate(progressionAccountProvider);

    expect(
      await container.read(progressProvider.future),
      repository.byAccount['b'],
    );
  });

  test('die Antwort einer Buchung ersetzt den Stand', () async {
    final container = scope('a');
    await container.read(progressProvider.future);

    container
        .read(progressProvider.notifier)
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
      container.read(progressProvider.future),
      throwsA(isA<ProgressUnavailable>()),
    );

    expect(container.read(shownProgressProvider), ProgressSnapshot.zero);
    expect(
      container.read(shownLevelProvider),
      const LevelInfo(level: 1, percent: 0),
    );
  });
}
