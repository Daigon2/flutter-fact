import 'dart:async';

import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// P77: eine Ortung außerhalb des Messfensters wird beim Sammeln einmal neu
/// gemessen, über die nächste Ortung des Kartenzustands.
void main() {
  final DateTime now = DateTime.utc(2026, 12, 22, 12);
  late _RecordingCollection collection;
  late _NextFix location;
  late ProviderContainer container;
  late WidgetRef widgetRef;

  DevicePosition positionAt(DateTime measuredAtUtc, {double latitude = 48.1}) =>
      DevicePosition(
        latitude: latitude,
        longitude: 11.5,
        accuracyInMeters: 6,
        measuredAtUtc: measuredAtUtc,
      );

  String? account = 'a';
  setUp(() => account = 'a');

  Future<void> book(WidgetTester tester, {required DevicePosition fix}) async {
    collection = _RecordingCollection();
    // Im Test angelegt und nicht in `setUp`: so gehört der Completer zur
    // Zone des Widget-Tests, und `pump` arbeitet seine Antwort ab.
    location = _NextFix();
    container = ProviderContainer(
      overrides: [
        progressRepositoryProvider.overrideWithValue(const _Progress()),
        progressionAccountProvider.overrideWith((ref) => account),
        collectionRepositoryProvider.overrideWithValue(collection),
        collectionSignedInProvider.overrideWithValue(true),
        collectClockProvider.overrideWithValue(() => now),
        userLocationProvider.overrideWith(() => location),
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
    bookFactCollect(widgetRef, factId: 7, fix: fix, messenger: null);
    await tester.pump();
  }

  testWidgets('ein alter Fix wartet auf die nächste Ortung und sendet sie', (
    tester,
  ) async {
    await book(
      tester,
      fix: positionAt(now.subtract(const Duration(minutes: 5))),
    );
    expect(location.asked, 1);
    expect(collection.attempts, isEmpty);

    location.answer.complete(
      positionAt(now.subtract(const Duration(seconds: 1)), latitude: 48.2),
    );
    await tester.pump();

    final CollectAttempt sent = collection.attempts.single;
    expect(sent.latitude, 48.2);
    expect(sent.measuredAtUtc, now.subtract(const Duration(seconds: 1)));
  });

  testWidgets('ein frischer Fix fragt nicht nach einer neuen Ortung', (
    tester,
  ) async {
    await book(tester, fix: positionAt(now));

    expect(location.asked, 0);
    expect(collection.attempts, hasLength(1));
  });

  testWidgets('auch wer die Seite schließt, bekommt den Fund (E-631)', (
    tester,
  ) async {
    await book(
      tester,
      fix: positionAt(now.subtract(const Duration(minutes: 5))),
    );
    await tester.pumpWidget(const SizedBox.shrink());

    location.answer.complete(positionAt(now));
    await tester.pump(const Duration(milliseconds: 1));

    expect(collection.attempts, hasLength(1));
  });

  testWidgets('nach einem Kontowechsel geht der Fund nicht an das neue Konto', (
    tester,
  ) async {
    await book(
      tester,
      fix: positionAt(now.subtract(const Duration(minutes: 5))),
    );
    account = 'b';
    container.invalidate(progressionAccountProvider);

    location.answer.complete(positionAt(now));
    await tester.pump();

    expect(collection.attempts, isEmpty);
  });

  test('collectFixOf übernimmt jedes Feld an seinen Platz', () {
    final CollectFix fix = collectFixOf(
      DevicePosition(
        latitude: 48.1,
        longitude: 11.5,
        accuracyInMeters: 6,
        measuredAtUtc: now,
      ),
    );

    expect(fix.latitude, 48.1);
    expect(fix.longitude, 11.5);
    expect(fix.accuracyMeters, 6);
    expect(fix.measuredAtUtc, now);
  });
}

/// Der Kartenzustand, dessen nächste Ortung der Test liefert.
class _NextFix extends UserLocationNotifier {
  final Completer<DevicePosition?> answer = Completer<DevicePosition?>();
  int asked = 0;

  @override
  UserLocationState build() => const UserLocationState();

  @override
  Future<DevicePosition?> nextFix({
    Duration timeout = UserLocationNotifier.remeasureTimeout,
  }) {
    asked++;
    return answer.future;
  }
}

class _RecordingCollection implements CollectionRepository {
  final List<CollectAttempt> attempts = <CollectAttempt>[];

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    attempts.add(attempt);
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: attempt.measuredAtUtc,
      rewarded: true,
      alreadyClaimed: false,
      creditedCoins: 50,
      creditedXp: 10,
      creditedScore: 10,
      coinBalance: 50,
      xp: 10,
      score: 10,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 0, xp: 0, score: 0);
}
