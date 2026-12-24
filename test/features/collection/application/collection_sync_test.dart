import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Server implements CollectionRepository {
  _Server(this.collected);

  final List<int> collected;
  final List<int> recorded = <int>[];
  final Set<int> unpublished = <int>{};
  int? offlineAfter;
  Future<void> Function()? whileRecording;
  Completer<void>? slowList;
  int reads = 0;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) =>
      throw UnimplementedError();

  @override
  Future<List<int>> collectedFactIds(String userId) async {
    reads++;
    final List<int> list = List<int>.of(collected);
    await slowList?.future;
    return list;
  }

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {
    if (offlineAfter != null && recorded.length >= offlineAfter!) {
      throw const CollectUnavailable(code: 'SocketException');
    }
    if (unpublished.contains(factId)) {
      throw const CollectFactUnavailable(code: '22023');
    }
    await whileRecording?.call();
    recorded.add(factId);
    collected.add(factId);
  }
}

List<FactId> ids(List<int> values) => values.map(FactId.new).toList();

void main() {
  late InMemoryCollectedFactsStore guest;
  late InMemoryCollectedFactsStore account;

  ProviderContainer scope(_Server server, {String? signedIn = 'a'}) {
    final container = ProviderContainer(
      overrides: [
        collectionRepositoryProvider.overrideWithValue(server),
        collectedFactsAccountProvider.overrideWithValue(signedIn),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? key) => key == null ? guest : account,
        ),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    guest = InMemoryCollectedFactsStore();
    account = InMemoryCollectedFactsStore();
  });

  test('ein Gast gleicht nichts ab', () async {
    final server = _Server(<int>[1]);
    final container = scope(server, signedIn: null);

    await container.read(collectionSyncProvider.future);

    expect(server.recorded, isEmpty);
    expect(container.read(collectedFactsProvider), isEmpty);
  });

  test('die Sammlung des Servers kommt aufs Gerät', () async {
    // Ein neues Handy: lokal nichts, auf dem Server drei Fakten.
    final container = scope(_Server(<int>[4, 2, 9]));

    await container.read(collectionSyncProvider.future);

    expect(container.read(collectedFactsProvider), ids(<int>[4, 2, 9]));
    expect(account.readCollectedFacts(), ids(<int>[4, 2, 9]));
  });

  test('lokal Gesammeltes ohne Server-Eintrag wird nachgetragen', () async {
    account = InMemoryCollectedFactsStore(ids(<int>[2, 7]));
    final server = _Server(<int>[2]);
    final container = scope(server);

    await container.read(collectionSyncProvider.future);

    expect(server.recorded, <int>[7]);
    expect(container.read(collectedFactsProvider), ids(<int>[2, 7]));
  });

  test('die Sammlung als Gast geht beim Anmelden ins Konto über', () async {
    // Erst als Gast gesammelt, dann ein Konto angelegt: die Funde bleiben,
    // ohne Münzen (record_offline_collection), und die Gast-Liste ist danach
    // leer, damit ein zweites Konto sie nicht noch einmal bekommt.
    guest = InMemoryCollectedFactsStore(ids(<int>[5, 6]));
    final server = _Server(<int>[]);
    final container = scope(server);

    await container.read(collectionSyncProvider.future);

    expect(server.recorded, <int>[5, 6]);
    expect(container.read(collectedFactsProvider), ids(<int>[5, 6]));
    expect(guest.readCollectedFacts(), isEmpty);
  });

  test(
    'ein Gast-Fund, den der Server schon kennt, verlässt die Gast-Liste',
    () async {
      guest = InMemoryCollectedFactsStore(ids(<int>[4]));
      final server = _Server(<int>[4]);
      final container = scope(server);

      await container.read(collectionSyncProvider.future);

      expect(server.recorded, isEmpty);
      expect(guest.readCollectedFacts(), isEmpty);
    },
  );

  test('ein nicht mehr veröffentlichter Fakt fällt weg', () async {
    account = InMemoryCollectedFactsStore(ids(<int>[3]));
    final server = _Server(<int>[])..unpublished.add(3);
    final container = scope(server);

    await container.read(collectionSyncProvider.future);

    expect(container.read(collectedFactsProvider), isEmpty);
  });

  test(
    'ohne Netz bleibt der Rest lokal und wird beim nächsten Mal nachgetragen',
    () async {
      guest = InMemoryCollectedFactsStore(ids(<int>[5, 6, 8]));
      final server = _Server(<int>[])..offlineAfter = 1;
      final container = scope(server);

      await container.read(collectionSyncProvider.future);

      expect(server.recorded, <int>[5]);
      expect(container.read(collectedFactsProvider), ids(<int>[5, 6, 8]));
      // Nur was angekommen ist, verlässt die Gast-Liste.
      expect(guest.readCollectedFacts(), ids(<int>[6, 8]));

      // Mit dem Netz geht der Rest von selbst hinaus (P121, E-553).
      server.offlineAfter = null;
      container.read(loadRecoveryProvider).retryNow();
      await container.read(collectionSyncProvider.future);
      expect(server.recorded, <int>[5, 6, 8]);
      expect(guest.readCollectedFacts(), isEmpty);
      expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
    },
  );

  test('was während des Abgleichs gesammelt wird, bleibt', () async {
    // Seit E-553 läuft der Abgleich auch mitten im Spiel.
    account = InMemoryCollectedFactsStore(ids(<int>[3]));
    final server = _Server(<int>[1]);
    final container = scope(server);
    server.whileRecording = () =>
        container.read(collectedFactsProvider.notifier).collect(FactId(9));

    await container.read(collectionSyncProvider.future);

    expect(container.read(collectedFactsProvider), ids(<int>[1, 3, 9]));
  });

  test('was gesammelt wird, während die Liste noch unterwegs ist, gilt nicht '
      'als Fund ohne Netz', () async {
    final server = _Server(<int>[1])..slowList = Completer<void>();
    final container = scope(server);
    final Future<void> sync = container.read(collectionSyncProvider.future);
    await container.read(collectedFactsProvider.notifier).collect(FactId(9));
    server.slowList!.complete();
    await sync;

    expect(server.recorded, isEmpty);
    expect(container.read(collectedFactsProvider), ids(<int>[1, 9]));
  });

  test('bringt der Abgleich nichts Neues, baut niemand neu', () async {
    account = InMemoryCollectedFactsStore(ids(<int>[4, 2]));
    final container = scope(_Server(<int>[4, 2]));
    int changes = 0;
    container.listen(collectedFactsProvider, (_, _) => changes++);
    await container.read(collectionSyncProvider.future);

    expect(changes, 0);
  });

  group('nach einer längeren Pause (E-680)', () {
    late DateTime now;
    late int probes;

    ProviderContainer play(_Server server, {required String? signedIn}) {
      now = DateTime.utc(2026, 12, 24, 12);
      probes = 0;
      final container = ProviderContainer(
        overrides: [
          collectionRepositoryProvider.overrideWithValue(server),
          collectedFactsAccountProvider.overrideWithValue(signedIn),
          collectedFactsStoreForAccountProvider.overrideWith(
            (ref, String? key) => key == null ? guest : account,
          ),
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
        ..listen(collectionSyncProvider, (_, _) {});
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

    test('kommt an, was am zweiten Gerät gesammelt wurde', () async {
      final server = _Server(<int>[1]);
      final container = play(server, signedIn: 'a');
      await pumpEventQueue();
      server.collected.addAll(<int>[2, 3]);
      await comeBack(container);

      expect(container.read(collectedFactsProvider), ids(<int>[1, 2, 3]));
      expect(server.reads, 2);
      expect(server.recorded, isEmpty);
    });

    test('fragt ein Gast nichts', () async {
      final server = _Server(<int>[1]);
      final container = play(server, signedIn: null);
      await pumpEventQueue();
      await comeBack(container);

      expect(server.reads, 0);
      expect(probes, 0);
    });
  });
}
