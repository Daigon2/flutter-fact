import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// E-100: wem die Antwort auf ein Sammeln gutgeschrieben wird.
void main() {
  late String? account;
  late _SlowCollection collection;
  late ProviderContainer container;
  late WidgetRef widgetRef;
  late _Progress progress;

  Future<ProviderSubscription<ProgressSnapshot?>> pumpBooking(
    WidgetTester tester,
  ) async {
    account = 'a';
    collection = _SlowCollection();
    progress = _Progress();
    container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(progress),
        progressionAccountProvider.overrideWith((ref) => account),
        collectionRepositoryProvider.overrideWithValue(collection),
        collectionSignedInProvider.overrideWithValue(true),
        collectedFactsAccountProvider.overrideWithValue('a'),
        collectClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 16, 12),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            widgetRef = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final shown = container.listen(knownProgressProvider, (_, _) {});
    await tester.pump();
    bookFactCollect(
      widgetRef,
      factId: 7,
      fix: DevicePosition(
        latitude: 48.1351,
        longitude: 11.582,
        accuracyInMeters: 8,
        measuredAtUtc: DateTime.utc(2026, 12, 16, 12),
      ),
      messenger: null,
    );
    await tester.pump();
    expect(collection.attempts, 1);
    return shown;
  }

  testWidgets('die Antwort setzt den Stand des Kontos, das gesammelt hat', (
    tester,
  ) async {
    final shown = await pumpBooking(tester);

    collection.answer.complete();
    await tester.pump();

    expect(shown.read()?.coinBalance, 200);
  });

  testWidgets('kommt die Antwort erst nach dem Kontowechsel, bleibt der Stand '
      'des neuen Kontos', (tester) async {
    final shown = await pumpBooking(tester);

    account = 'b';
    container.invalidate(progressionAccountProvider);
    await tester.pump();
    expect(shown.read()?.coinBalance, 7);
    collection.answer.complete();
    await tester.pump();

    expect(shown.read()?.coinBalance, 7);
  });

  testWidgets('solange sie unterwegs ist, wird nichts aufgefrischt (E-680)', (
    tester,
  ) async {
    await pumpBooking(tester);
    expect(container.read(loadRecoveryProvider).isHolding, isTrue);

    collection.answer.complete();
    await tester.pump();
    expect(container.read(loadRecoveryProvider).isHolding, isFalse);
  });

  testWidgets('die Seite darf vorher schließen (E-631)', (tester) async {
    final shown = await pumpBooking(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    collection.answer.complete();
    await tester.pump(const Duration(milliseconds: 1));

    expect(shown.read()?.coinBalance, 200);
  });

  testWidgets('hat eine andere Buchung den Stand überholt, liest die App neu '
      '(E-631)', (tester) async {
    final shown = await pumpBooking(tester);

    container
        .read(progressProvider('a').notifier)
        .applyServerTotals(coinBalance: 210, xp: 70, score: 40);
    progress.balance = 210;
    collection.answer.complete();
    await tester.pump();
    await tester.pump();

    expect(shown.read()?.coinBalance, 210);
  });

  testWidgets('kam der Fund ohne Netz nicht an, folgt der Abgleich mit der '
      'Verbindung (E-556)', (tester) async {
    await pumpBooking(tester);
    collection.answer.completeError(
      const CollectUnavailable(code: 'SocketException'),
    );
    // Erst versucht es der Dienst selbst noch dreimal.
    for (final Duration pause in CollectFactService.retryDelays) {
      await tester.pump(pause);
    }
    await tester.pump();
    // Die Karte kann inzwischen weg sein.
    await tester.pumpWidget(const SizedBox.shrink());
    container.listen(collectionSyncProvider, (_, _) {});
    await tester.pump();
    collection.offline.clear();

    container.read(loadRecoveryProvider).retryNow();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(collection.offline, <int>[7]);
    expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
  });

  testWidgets('eine Absage des Servers löst keinen Abgleich aus', (
    tester,
  ) async {
    await pumpBooking(tester);
    collection.answer.completeError(const CollectOutOfRange(code: '22023'));
    await tester.pump();
    expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
  });
}

/// Antwortet erst, wenn [answer] fertig ist.
class _SlowCollection implements CollectionRepository {
  final Completer<void> answer = Completer<void>();
  final List<int> offline = <int>[];
  int attempts = 0;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    attempts++;
    await answer.future;
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: DateTime.utc(2026, 12, 16, 12),
      rewarded: true,
      alreadyClaimed: false,
      creditedCoins: 50,
      creditedXp: 10,
      creditedScore: 10,
      coinBalance: 200,
      xp: 70,
      score: 40,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async => offline.add(factId);
}

class _Progress implements ProgressRepository {
  int balance = 150;

  @override
  Future<ProgressSnapshot> read(String userId) async => ProgressSnapshot(
    coinBalance: userId == 'a' ? balance : 7,
    xp: 0,
    score: 0,
  );
}
