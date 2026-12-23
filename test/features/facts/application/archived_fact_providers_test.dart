import 'dart:async';

import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Archivierte Fakten im Reisebuch des Sammlers (P96, J79).
///
/// Karte, Jagd und Daily lesen weiter [allFactsProvider], und da ist ein
/// archivierter Fakt nie dabei. Nur das Reisebuch und die Akte sehen ihn,
/// über [travelBookFactsProvider] und [factByIdProvider].
void main() {
  Fact fact(int id, {bool archived = false}) => Fact(
    id: FactId(id),
    content: FactText(title: 'Fakt $id'),
    isApproved: !archived,
    isArchived: archived,
  );

  ProviderContainer containerWith(
    _ArchiveRepository repository, {
    String? account = 'anna',
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        factRepositoryProvider.overrideWithValue(repository),
        collectedFactsAccountProvider.overrideWith((Ref ref) => account),
      ],
      // Ohne Wiederholung: `allFactsProvider` versuchte es sonst mit Pause
      // erneut, und ein Fehlschlag käme im Test nie an.
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    return container;
  }

  group('myArchivedFactsProvider', () {
    test('ein Gast fragt gar nicht erst', () async {
      // Der Server antwortet ohne Konto mit 42501; die Frage wäre verschenkt.
      final _ArchiveRepository repository = _ArchiveRepository(
        archived: <Fact>[fact(9, archived: true)],
      );
      final ProviderContainer container = containerWith(
        repository,
        account: null,
      );

      expect(await container.read(myArchivedFactsProvider.future), isEmpty);
      expect(repository.archivedRequests, 0);
    });

    test('mit Konto kommt die Liste des Servers', () async {
      final _ArchiveRepository repository = _ArchiveRepository(
        archived: <Fact>[fact(9, archived: true)],
      );
      final ProviderContainer container = containerWith(repository);

      final List<Fact> archived = await container.read(
        myArchivedFactsProvider.future,
      );

      expect(archived.map((Fact f) => f.id.value), <int>[9]);
      expect(repository.archivedRequests, 1);
    });

    test('scheitert die Frage, bleibt es still bei keinem', () async {
      // Kein Netz, keine Berechtigung, eine unbekannte Ablehnung: das Reisebuch
      // sieht aus wie vor P96, statt einen Fehler zu zeigen.
      for (final FactFailure failure in <FactFailure>[
        const FactBackendUnreachable(code: 'SocketException'),
        const FactAccessDenied(code: '42501'),
        const FactRequestRejected(code: '42883'),
      ]) {
        final ProviderContainer container = containerWith(
          _ArchiveRepository(failure: failure),
        );

        expect(
          await container.read(myArchivedFactsProvider.future),
          isEmpty,
          reason: '${failure.code}',
        );
      }
    });

    test('ein Kontowechsel fragt neu, für das neue Konto', () async {
      final _ArchiveRepository repository = _ArchiveRepository(
        archived: <Fact>[fact(9, archived: true)],
      );
      String? account = 'anna';
      final ProviderContainer container = ProviderContainer(
        overrides: [
          factRepositoryProvider.overrideWithValue(repository),
          collectedFactsAccountProvider.overrideWith((Ref ref) => account),
        ],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<AsyncValue<List<Fact>>> sub = container.listen(
        myArchivedFactsProvider,
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(myArchivedFactsProvider.future);

      account = null;
      container.invalidate(collectedFactsAccountProvider);

      // Abgemeldet: die Liste der Vorgängerin bleibt nicht stehen.
      expect(await container.read(myArchivedFactsProvider.future), isEmpty);
      expect(repository.archivedRequests, 1);
    });
  });

  group('scheitert das Neuladen der archivierten', () {
    late _ArchiveRepository repository;
    late String? account;
    late ProviderContainer container;

    Future<List<int>> load() async => <int>[
      for (final Fact f in await container.read(myArchivedFactsProvider.future))
        f.id.value,
    ];

    setUp(() async {
      repository = _ArchiveRepository(
        archived: <Fact>[fact(9, archived: true)],
      );
      account = 'anna';
      container = ProviderContainer(
        overrides: [
          factRepositoryProvider.overrideWithValue(repository),
          collectedFactsAccountProvider.overrideWith((Ref ref) => account),
        ],
      );
      addTearDown(container.dispose);
      container.listen(myArchivedFactsProvider, (_, _) {});
      expect(await load(), <int>[9]);
      repository.failure = const FactBackendUnreachable(code: 'offline');
    });

    void signIn(String? who) {
      account = who;
      container.invalidate(collectedFactsAccountProvider);
    }

    test('bleiben die bisherigen stehen', () async {
      container.invalidate(myArchivedFactsProvider);
      expect(await load(), <int>[9]);
      expect(repository.archivedRequests, 2);
    });

    test('aber nie die eines anderen Kontos, auch nicht nach der '
        'Rückkehr', () async {
      signIn('bert');
      expect(await load(), isEmpty);
      signIn('anna');
      expect(await load(), isEmpty);
    });

    test('auch nach dem Abmelden ist alles weg', () async {
      signIn(null);
      expect(await load(), isEmpty);
      signIn('anna');
      expect(await load(), isEmpty);
    });

    test('eine Antwort, die erst nach dem Kontowechsel kommt, bleibt '
        'liegen', () async {
      repository.failure = null;
      final Completer<void> annas = Completer<void>();
      final Completer<void> berts = Completer<void>();
      repository.hold = annas.future;
      container.invalidate(myArchivedFactsProvider);
      await pumpEventQueue();
      repository
        ..hold = berts.future
        ..failure = const FactBackendUnreachable(code: 'offline');
      signIn('bert');
      await pumpEventQueue();
      expect(repository.archivedRequests, 3);
      annas.complete();
      await pumpEventQueue();
      berts.complete();
      expect(await load(), isEmpty);
    });
  });

  group('Die Fakten hängen am Konto (P104, E-277)', () {
    /// Ein Container, dessen Konto sich über `account.value` ändern lässt.
    ({ProviderContainer container, void Function(String?) signIn}) switchable(
      _ArchiveRepository repository,
    ) {
      String? account = 'anna';
      final ProviderContainer container = ProviderContainer(
        overrides: [
          factRepositoryProvider.overrideWithValue(repository),
          collectedFactsAccountProvider.overrideWith((Ref ref) => account),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      return (
        container: container,
        signIn: (String? next) {
          account = next;
          container.invalidate(collectedFactsAccountProvider);
        },
      );
    }

    test(
      'An- und Abmelden lädt neu, dasselbe Konto noch einmal nicht',
      () async {
        final _ArchiveRepository repository = _ArchiveRepository(
          published: <Fact>[fact(1)],
        );
        final (:container, :signIn) = switchable(repository);
        container.listen(allFactsProvider, (_, _) {});
        container.listen(fetchedFactProvider(const FactId(1)), (_, _) {});
        await container.read(allFactsProvider.future);
        await container.read(fetchedFactProvider(const FactId(1)).future);

        // Die Sitzung meldet sich beim Start und bei jedem erneuerten Token mit
        // derselben Kennung noch einmal.
        signIn('anna');
        await container.read(allFactsProvider.future);
        await container.read(fetchedFactProvider(const FactId(1)).future);
        expect(repository.publishedRequests, 1);
        expect(repository.singleRequests, 1);

        for (final String? next in <String?>['bert', null]) {
          signIn(next);
          await container.read(allFactsProvider.future);
          await container.read(fetchedFactProvider(const FactId(1)).future);
        }
        expect(repository.publishedRequests, 3);
        expect(repository.singleRequests, 3);
      },
    );

    test(
      'jeder Weg merkt sich, für welches Konto der Fakt der eigene ist',
      () async {
        final _ArchiveRepository repository = _ArchiveRepository(
          published: <Fact>[fact(1).copyWith(isMine: true), fact(2)],
          archived: <Fact>[fact(5, archived: true).copyWith(isMine: true)],
        );
        final (:container, signIn: _) = switchable(repository);

        final List<Fact> all = await container.read(allFactsProvider.future);
        expect(all.first.isOwnStoryOf('anna'), isTrue);
        expect(all.last.isOwnStoryOf('anna'), isFalse);
        expect(
          (await container.read(
            fetchedFactProvider(const FactId(1)).future,
          ))!.isOwnStoryOf('anna'),
          isTrue,
        );
        expect(
          (await container.read(
            myArchivedFactsProvider.future,
          )).single.isOwnStoryOf('anna'),
          isTrue,
        );
      },
    );
  });

  group('travelBookFactsProvider', () {
    test('Veröffentlichte und eigene archivierte, ohne Doppel', () async {
      final ProviderContainer container = containerWith(
        _ArchiveRepository(
          published: <Fact>[fact(1), fact(2)],
          archived: <Fact>[fact(5, archived: true), fact(2, archived: true)],
        ),
      );

      final List<Fact> book = await container.read(
        travelBookFactsProvider.future,
      );

      expect(book.map((Fact f) => f.id.value), <int>[1, 2, 5]);
      // Steht ein Fakt in beiden Listen, gilt die veröffentlichte Fassung.
      expect(book[1].isArchived, isFalse);
      expect(book[2].isArchived, isTrue);
    });

    test('die Karte sieht davon nichts', () async {
      final ProviderContainer container = containerWith(
        _ArchiveRepository(
          published: <Fact>[fact(1)],
          archived: <Fact>[fact(5, archived: true)],
        ),
      );

      await container.read(travelBookFactsProvider.future);

      expect(
        (await container.read(
          allFactsProvider.future,
        )).map((Fact f) => f.id.value),
        <int>[1],
      );
    });

    test('ohne Server-Funktion genau die veröffentlichten', () async {
      final ProviderContainer container = containerWith(
        _ArchiveRepository(
          published: <Fact>[fact(1)],
          failure: const FactRequestRejected(code: 'PGRST202'),
        ),
      );

      expect(
        (await container.read(
          travelBookFactsProvider.future,
        )).map((Fact f) => f.id.value),
        <int>[1],
      );
    });

    test('scheitert die Liste selbst, bleibt das ein Fehler', () async {
      final ProviderContainer container = containerWith(
        _ArchiveRepository(
          publishedFailure: const FactBackendUnreachable(code: 'offline'),
        ),
      );

      await expectLater(
        container.read(travelBookFactsProvider.future),
        throwsA(isA<FactBackendUnreachable>()),
      );
    });
  });

  group('factByIdProvider', () {
    test('die Akte öffnet einen eigenen archivierten Fakt', () async {
      // `public.facts` verbirgt ihn, der Einzelabruf liefert also nichts.
      final ProviderContainer container = containerWith(
        _ArchiveRepository(archived: <Fact>[fact(5, archived: true)]),
      );
      final ProviderSubscription<AsyncValue<Fact?>> sub = container.listen(
        factByIdProvider(const FactId(5)),
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(myArchivedFactsProvider.future);
      await container.read(fetchedFactProvider(const FactId(5)).future);

      final Fact? opened = await container.read(
        factByIdProvider(const FactId(5)).future,
      );

      expect(opened?.id.value, 5);
      expect(opened?.isArchived, isTrue);
    });

    test('für jemand anderen bleibt er unauffindbar', () async {
      final ProviderContainer container = containerWith(
        _ArchiveRepository(archived: const <Fact>[]),
      );
      final ProviderSubscription<AsyncValue<Fact?>> sub = container.listen(
        factByIdProvider(const FactId(5)),
        (_, _) {},
      );
      addTearDown(sub.close);

      expect(
        await container.read(factByIdProvider(const FactId(5)).future),
        isNull,
      );
    });
  });
}

/// Ein Server mit veröffentlichten und archivierten Fakten.
class _ArchiveRepository implements FactRepository {
  _ArchiveRepository({
    this.published = const <Fact>[],
    this.archived = const <Fact>[],
    this.failure,
    this.publishedFailure,
  });

  final List<Fact> published;
  final List<Fact> archived;

  /// Wirft [fetchMyArchivedFacts], wenn gesetzt.
  FactFailure? failure;

  /// Hält [fetchMyArchivedFacts] auf.
  Future<void>? hold;

  /// Wirft [fetchFacts], wenn gesetzt.
  final FactFailure? publishedFailure;

  int archivedRequests = 0;
  int publishedRequests = 0;
  int singleRequests = 0;

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async {
    publishedRequests++;
    if (publishedFailure case final FactFailure failure) {
      throw failure;
    }
    return FactBatch(facts: published, report: FactImportReport.clean);
  }

  /// Wie `public.facts`: nur Veröffentlichtes.
  @override
  Future<FactBatch> fetchFactById(FactId id) async {
    singleRequests++;
    return FactBatch(
      facts: <Fact>[
        for (final Fact fact in published)
          if (fact.id == id) fact,
      ],
      report: FactImportReport.clean,
    );
  }

  @override
  Future<FactBatch> fetchMyArchivedFacts() async {
    archivedRequests++;
    final FactFailure? failure = this.failure;
    await hold;
    if (failure != null) {
      throw failure;
    }
    return FactBatch(facts: archived, report: FactImportReport.clean);
  }

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}
