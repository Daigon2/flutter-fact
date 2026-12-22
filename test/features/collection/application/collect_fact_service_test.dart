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
  late Duration elapsed;
  late Duration clockJumpPerWait;
  late _RecordingRepository repository;
  late List<Duration> waited;
  setUp(() {
    now = DateTime.utc(2026, 12, 15, 18, 0, 10);
    elapsed = Duration.zero;
    clockJumpPerWait = Duration.zero;
    repository = _RecordingRepository();
    waited = <Duration>[];
  });

  ProviderContainer scope({required bool signedIn}) {
    final container = ProviderContainer(
      overrides: [
        collectionRepositoryProvider.overrideWithValue(repository),
        collectionSignedInProvider.overrideWithValue(signedIn),
        collectClockProvider.overrideWithValue(() => now),
        // Beide Uhren laufen mit dem Warten mit, sonst ließe sich das Ende
        // des Messfensters nicht prüfen. [clockJumpPerWait] verstellt nur die
        // Geräteuhr, wie es ein Nutzer oder ein Zeitabgleich täte (P77).
        collectWaitProvider.overrideWithValue((Duration d) async {
          waited.add(d);
          now = now.add(d).add(clockJumpPerWait);
          elapsed += d;
        }),
        collectElapsedProvider.overrideWithValue(() => elapsed),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<CollectOutcome?> collect(
    ProviderContainer container, {
    double accuracy = 8,
    Duration age = const Duration(seconds: 2),
    CollectRemeasure? remeasure,
  }) => container
      .read(collectFactServiceProvider)
      .collect(
        factId: 11,
        latitude: 51.53,
        longitude: 9.93,
        accuracyMeters: accuracy,
        measuredAtUtc: now.subtract(age),
        remeasure: remeasure,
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

  group('P77: Messalter und Geräteuhr', () {
    // Die Zeit des Fix kommt vom Fix selbst (`Position.timestamp`). Unter
    // Android kann sie die Uhr der Satelliten sein und nicht die des Geräts,
    // unter iOS ist sie die Geräteuhr (`docs/rebuild/p77-messalter.md`).
    // Deshalb stehen die Fälle hier mit ausdrücklicher Uhr des Fix.
    late int remeasured;
    setUp(() => remeasured = 0);

    CollectRemeasure answering(CollectFix? Function() next) => () async {
      remeasured++;
      return next();
    };

    CollectFix fixAt(
      DateTime measuredAtUtc, {
      double latitude = 51.531,
      double accuracy = 7,
    }) => (
      latitude: latitude,
      longitude: 9.931,
      accuracyMeters: accuracy,
      measuredAtUtc: measuredAtUtc,
    );

    test('eine frische Messung wird nicht neu gemessen', () async {
      await collect(
        scope(signedIn: true),
        remeasure: answering(() => fixAt(now)),
      );

      expect(remeasured, 0);
      expect(
        repository.attempts.single.measuredAtUtc,
        now.subtract(const Duration(seconds: 2)),
      );
    });

    test('ein alter Fix aus dem Zwischenspeicher wird einmal neu gemessen, '
        'gesendet wird der neue', () async {
      final container = scope(signedIn: true);
      final DateTime freshAt = now.subtract(const Duration(seconds: 1));

      final outcome = await collect(
        container,
        age: const Duration(minutes: 10),
        remeasure: answering(() => fixAt(freshAt)),
      );

      expect(outcome?.creditedCoins, 50);
      expect(remeasured, 1);
      final CollectAttempt sent = repository.attempts.single;
      expect(sent.measuredAtUtc, freshAt);
      expect(sent.latitude, 51.531);
      expect(sent.longitude, 9.931);
      expect(sent.accuracyMeters, 7);
    });

    test('ein alter Fix gilt nie als frisch, auch ohne Neumessung', () async {
      await expectLater(
        collect(scope(signedIn: true), age: const Duration(minutes: 10)),
        throwsA(isA<CollectMeasurementStale>()),
      );
      expect(repository.attempts, isEmpty);
    });

    test('kommt keine neue Ortung, bleibt es bei der Ablehnung', () async {
      await expectLater(
        collect(
          scope(signedIn: true),
          age: const Duration(minutes: 10),
          remeasure: answering(() => null),
        ),
        throwsA(isA<CollectMeasurementStale>()),
      );
      expect(remeasured, 1);
      expect(repository.attempts, isEmpty);
    });

    test('eine Neumessung, die scheitert, zählt wie keine', () async {
      await expectLater(
        collect(
          scope(signedIn: true),
          age: const Duration(minutes: 10),
          remeasure: () async => throw StateError('kein Strom'),
        ),
        throwsA(isA<CollectMeasurementStale>()),
      );
      expect(repository.attempts, isEmpty);
    });

    test('die neue Messung durchläuft dieselbe Vorprüfung', () async {
      await expectLater(
        collect(
          scope(signedIn: true),
          age: const Duration(minutes: 10),
          remeasure: answering(() => fixAt(now, accuracy: 31)),
        ),
        throwsA(isA<CollectGpsTooInaccurate>()),
      );
      expect(repository.attempts, isEmpty);
    });

    test('Geräteuhr eine Minute vor, Fix mit Satellitenzeit: einmal neu '
        'gemessen, dann abgelehnt, nichts geht ins Netz', () async {
      // Die echte Zeit ist `now - 60 s`; das Gerät zeigt `now`.
      final DateTime trueNow = now.subtract(const Duration(minutes: 1));

      await expectLater(
        collect(
          scope(signedIn: true),
          age: const Duration(seconds: 61),
          remeasure: answering(() => fixAt(trueNow)),
        ),
        throwsA(isA<CollectMeasurementStale>()),
      );
      expect(remeasured, 1);
      expect(repository.attempts, isEmpty);
    });

    test('Geräteuhr eine Minute nach: ein Fix „aus der Zukunft“ wird nicht '
        'geglaubt', () async {
      final DateTime trueNow = now.add(const Duration(minutes: 1));

      await expectLater(
        collect(
          scope(signedIn: true),
          age: const Duration(seconds: -59),
          remeasure: answering(() => fixAt(trueNow)),
        ),
        throwsA(isA<CollectMeasurementStale>()),
      );
      expect(remeasured, 1);
      expect(repository.attempts, isEmpty);
    });

    test('Geräteuhr falsch, Fix mit derselben Uhr: das Alter stimmt, '
        'gesendet wird', () async {
      // iOS: `CLLocation.timestamp` kommt von der Geräteuhr. Ob der Server
      // die Zeit annimmt, entscheidet er (E-237); die App misst richtig.
      await collect(
        scope(signedIn: true),
        remeasure: answering(() => fixAt(now)),
      );

      expect(remeasured, 0);
      expect(repository.attempts, hasLength(1));
    });

    test('Uhrwechsel zwischen Fix und Tippen: neu gemessen mit der neuen '
        'Uhr', () async {
      final container = scope(signedIn: true);
      final DateTime fixedAt = now.subtract(const Duration(seconds: 2));
      // Die Uhr springt eine Stunde vor, bevor gesammelt wird.
      now = now.add(const Duration(hours: 1));
      final DateTime freshAt = now.subtract(const Duration(seconds: 1));

      await container
          .read(collectFactServiceProvider)
          .collect(
            factId: 11,
            latitude: 51.53,
            longitude: 9.93,
            accuracyMeters: 8,
            measuredAtUtc: fixedAt,
            remeasure: answering(() => fixAt(freshAt)),
          );

      expect(remeasured, 1);
      expect(repository.attempts.single.measuredAtUtc, freshAt);
    });

    test('Uhr springt während der Wiederholungen zurück: das Fenster misst '
        'die monotone Uhr', () async {
      // Nach der Geräteuhr bliebe die Messung ewig jung, und die App
      // versuchte weiter, obwohl der Server sie längst nicht mehr nähme.
      clockJumpPerWait = const Duration(hours: -1);
      repository.unavailableTimes = 99;

      await expectLater(
        collect(scope(signedIn: true), age: const Duration(seconds: 25)),
        throwsA(isA<CollectUnavailable>()),
      );
      expect(repository.attempts, hasLength(2));
    });

    test('Uhr springt während der Wiederholungen vor: es wird trotzdem '
        'weiter versucht', () async {
      // Nach der Geräteuhr wäre die Messung nach der ersten Pause eine
      // Stunde alt; tatsächlich vergehen nur 2 + 4 + 8 Sekunden.
      clockJumpPerWait = const Duration(hours: 1);
      repository.unavailableTimes = 3;

      final outcome = await collect(scope(signedIn: true));

      expect(outcome?.creditedCoins, 50);
      expect(
        repository.attempts,
        hasLength(CollectFactService.retryDelays.length + 1),
      );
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
