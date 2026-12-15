import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingRepository implements CollectionRepository {
  final List<CollectAttempt> attempts = <CollectAttempt>[];
  CollectFailure? failure;

  /// So viele Aufrufe scheitern zuerst mit [CollectUnavailable].
  int unavailableTimes = 0;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    attempts.add(attempt);
    if (unavailableTimes > 0) {
      unavailableTimes--;
      throw const CollectUnavailable(code: 'SocketException');
    }
    final problem = failure;
    if (problem != null) {
      throw problem;
    }
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: DateTime.utc(2026, 12, 15, 18),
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

void main() {
  late DateTime now;
  late _RecordingRepository repository;
  late List<Duration> waited;
  setUp(() {
    now = DateTime.utc(2026, 12, 15, 18, 0, 10);
    repository = _RecordingRepository();
    waited = <Duration>[];
  });

  ProviderContainer scope({required bool signedIn}) {
    final container = ProviderContainer(
      overrides: [
        collectionRepositoryProvider.overrideWithValue(repository),
        collectionSignedInProvider.overrideWithValue(signedIn),
        collectClockProvider.overrideWithValue(() => now),
        // Die Uhr läuft mit dem Warten mit, sonst ließe sich das Ende des
        // Messfensters nicht prüfen.
        collectWaitProvider.overrideWithValue((Duration d) async {
          waited.add(d);
          now = now.add(d);
        }),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<CollectOutcome?> collect(
    ProviderContainer container, {
    double accuracy = 8,
    Duration age = const Duration(seconds: 2),
  }) => container
      .read(collectFactServiceProvider)
      .collect(
        factId: 11,
        latitude: 51.53,
        longitude: 9.93,
        accuracyMeters: accuracy,
        measuredAtUtc: now.subtract(age),
      );

  test('ein Gast sammelt nicht auf dem Server', () async {
    // Entscheidung Runde 2: Gäste erkunden und sammeln lokal, Münzen gibt
    // es nur mit Konto. Ein Aufruf würde ohnehin 42501 liefern.
    final outcome = await collect(scope(signedIn: false));

    expect(outcome, isNull);
    expect(repository.attempts, isEmpty);
  });

  test('angemeldet geht der Versuch mit allen Werten an den Server', () async {
    final outcome = await collect(scope(signedIn: true));

    expect(outcome?.creditedCoins, 50);
    final CollectAttempt sent = repository.attempts.single;
    expect(sent.factId, 11);
    expect(sent.latitude, 51.53);
    expect(sent.longitude, 9.93);
    expect(sent.accuracyMeters, 8);
    expect(sent.measuredAtUtc, now.subtract(const Duration(seconds: 2)));
    expect(
      sent.operationId,
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-')),
    );
  });

  test('jeder Versuch bekommt eine eigene Operationskennung', () async {
    final container = scope(signedIn: true);
    await collect(container);
    await collect(container);

    expect(
      repository.attempts.first.operationId,
      isNot(repository.attempts.last.operationId),
    );
  });

  test('was die Vorprüfung ablehnt, geht nicht ins Netz', () async {
    await expectLater(
      collect(scope(signedIn: true), accuracy: 31),
      throwsA(isA<CollectGpsTooInaccurate>()),
    );
    await expectLater(
      collect(scope(signedIn: true), age: const Duration(seconds: 31)),
      throwsA(isA<CollectMeasurementStale>()),
    );
    expect(repository.attempts, isEmpty);
  });

  test('eine Ablehnung des Servers kommt unverändert an', () async {
    repository.failure = const CollectOutOfRange(code: '22023');

    await expectLater(
      collect(scope(signedIn: true)),
      throwsA(isA<CollectOutOfRange>()),
    );
  });

  group('Ohne Netz (P08d)', () {
    test('ein Netzfehler wird mit derselben Kennung wiederholt', () async {
      // Dieselbe Operationskennung macht die Wiederholung sicher: kam der
      // erste Aufruf doch an, antwortet der Server aus seinem Journal und
      // bucht nicht zweimal.
      repository.unavailableTimes = 2;

      final outcome = await collect(scope(signedIn: true));

      expect(outcome?.creditedCoins, 50);
      expect(repository.attempts, hasLength(3));
      expect(
        repository.attempts.map((CollectAttempt a) => a.operationId).toSet(),
        hasLength(1),
      );
      expect(waited, CollectFactService.retryDelays.take(2).toList());
    });

    test('nach dem Messfenster wird nicht mehr wiederholt', () async {
      // 25 s alt: Versuch 1 bei 25 s, nach 2 s Pause Versuch 2 bei 27 s,
      // nach 4 s Pause wären es 31 s. Der Server nähme die Messung nicht
      // mehr, also kein dritter Aufruf. Was ankommt, ist der Netzfehler und
      // nicht „Messung zu alt": der Grund für den Nutzer ist das Netz.
      repository.unavailableTimes = 99;

      await expectLater(
        collect(scope(signedIn: true), age: const Duration(seconds: 25)),
        throwsA(isA<CollectUnavailable>()),
      );
      expect(repository.attempts, hasLength(2));
    });

    test('scheitert jede Wiederholung, kommt CollectUnavailable an', () async {
      repository.unavailableTimes = 99;

      await expectLater(
        collect(scope(signedIn: true)),
        throwsA(isA<CollectUnavailable>()),
      );
      expect(
        repository.attempts,
        hasLength(CollectFactService.retryDelays.length + 1),
      );
    });

    test('eine Ablehnung des Servers wird nicht wiederholt', () async {
      repository.failure = const CollectOutOfRange(code: '22023');

      await expectLater(
        collect(scope(signedIn: true)),
        throwsA(isA<CollectOutOfRange>()),
      );
      expect(repository.attempts, hasLength(1));
      expect(waited, isEmpty);
    });
  });

  test('ohne Verdrahtung ist der Server nicht erreichbar', () async {
    // Der Standard des Providers, solange `bootstrap()` ihn nicht ersetzt.
    final container = ProviderContainer(
      overrides: [
        collectionSignedInProvider.overrideWithValue(true),
        collectWaitProvider.overrideWithValue((Duration _) async {}),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container
          .read(collectFactServiceProvider)
          .collect(
            factId: 1,
            latitude: 0,
            longitude: 0,
            accuracyMeters: 1,
            measuredAtUtc: DateTime.now().toUtc(),
          ),
      throwsA(isA<CollectUnavailable>()),
    );
  });
}
