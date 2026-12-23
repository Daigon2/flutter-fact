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

/// Der Zugang zu Fakten, wie höhere Schichten ihn sehen.
///
/// Dieser Provider ist die Behebung eines Fundes, den `dependency-rules.md`
/// seit E-32 führt: `factRepositoryProvider` lag neben der Supabase-Fassung in
/// `data/` und war für `presentation` unerreichbar (Regel 17), obwohl sein
/// Kommentar das Gegenteil behauptete. Er heißt jetzt
/// `supabaseFactRepositoryProvider`, und der hier ist der erreichbare.
void main() {
  test('ohne Override antwortet der untätige Standard', () {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      identical(
        container.read(factRepositoryProvider),
        unavailableFactRepository,
      ),
      isTrue,
    );
  });

  test('der Standard wirft, statt eine leere Liste zu liefern', () async {
    // **Der Unterschied zu `unavailableAuthRepository` ist Absicht.** Eine
    // leere Faktenliste ist eine plausible Antwort: eine Stadt ohne Fakten
    // sieht genauso aus. Fehlte der Override in `bootstrap.dart`, zeigte die
    // App eine leere Karte, und niemand könnte sie von einer richtigen
    // unterscheiden.
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    final FactRepository repository = container.read(factRepositoryProvider);

    await expectLater(
      repository.fetchFacts(),
      throwsA(
        isA<FactBackendUnreachable>().having(
          (FactFailure failure) => failure.code,
          'code',
          'fact_repository_not_configured',
        ),
      ),
    );
  });

  test('auch der Einzelabruf und der Strom scheitern sichtbar', () async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    final FactRepository repository = container.read(factRepositoryProvider);

    await expectLater(
      repository.fetchFactById(const FactId(1)),
      throwsA(isA<FactBackendUnreachable>()),
    );
    expect(repository.watchFacts, throwsA(isA<FactBackendUnreachable>()));
  });

  test('wechselt das Konto mitten im Laden, zählt nur der neue Lauf', () async {
    final List<Completer<FactBatch>> runs = <Completer<FactBatch>>[];
    final accountProvider = NotifierProvider<_Account, String?>(_Account.new);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        factRepositoryProvider.overrideWithValue(_PendingRepository(runs)),
        collectedFactsAccountProvider.overrideWith(
          (ref) => ref.watch(accountProvider),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(allFactsProvider, (_, _) {});
    FactBatch batchOf(int id) => FactBatch(
      facts: <Fact>[
        Fact(
          id: FactId(id),
          content: const FactText(title: 'Die Glyptothek'),
        ),
      ],
      report: FactImportReport.clean,
    );

    container.read(accountProvider.notifier).change('anna');
    await container.pump();
    expect(runs, hasLength(2));
    runs[1].complete(batchOf(2));
    await container.pump();
    runs[0].complete(batchOf(1));
    await container.pump();

    final List<Fact> facts = await container.read(allFactsProvider.future);
    expect(facts.single.id, const FactId(2));
  });

  group('factByIdProvider', () {
    Fact factWith(FactId id) => Fact(
      id: id,
      content: const FactText(title: 'Die Glyptothek'),
    );

    /// Mit Zuhörer, denn ohne einen räumt `autoDispose` mitten im Laden auf.
    Future<Fact?> read(ProviderContainer container, FactId id) {
      container.listen(factByIdProvider(id), (_, _) {});
      return container.read(factByIdProvider(id).future);
    }

    test('liefert den Fakt zur angefragten Kennung', () async {
      final _RecordingFactRepository repository = _RecordingFactRepository(
        <FactId, Fact>{const FactId(7): factWith(const FactId(7))},
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [factRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final Fact? fact = await read(container, const FactId(7));

      expect(fact, factWith(const FactId(7)));
      // Die Kennung wird durchgereicht und nicht verworfen: ein Provider, der
      // immer den ersten Fakt liefert, käme sonst durch.
      expect(repository.requested, <FactId>[const FactId(7)]);
    });

    test('zwei Kennungen sind zwei Zustände, nicht einer', () async {
      final _RecordingFactRepository repository =
          _RecordingFactRepository(<FactId, Fact>{
            const FactId(1): factWith(const FactId(1)),
            const FactId(2): factWith(const FactId(2)),
          });
      final ProviderContainer container = ProviderContainer(
        overrides: [factRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      expect((await read(container, const FactId(1)))!.id, const FactId(1));
      expect((await read(container, const FactId(2)))!.id, const FactId(2));
      expect(repository.requested, hasLength(2));
    });

    test('ein leeres Ergebnis ist null und kein Fehlschlag', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          factRepositoryProvider.overrideWithValue(
            _RecordingFactRepository(const <FactId, Fact>{}),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(await read(container, const FactId(9)), isNull);
    });

    test('ein vorhandener Fakt ist ohne Warten da und bleibt, wenn der '
        'Server ihn nicht mehr kennt (E-141)', () async {
      final _RecordingFactRepository repository = _RecordingFactRepository(
        const <FactId, Fact>{},
        list: <Fact>[factWith(const FactId(7))],
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [factRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      await container.read(allFactsProvider.future);
      container.listen(factByIdProvider(const FactId(7)), (_, _) {});

      Fact? shown() => container.read(factByIdProvider(const FactId(7))).value;
      expect(shown(), factWith(const FactId(7)));

      await container.pump();
      await container.pump();
      expect(repository.requested, <FactId>[const FactId(7)]);
      expect(shown(), factWith(const FactId(7)));
    });

    test('jedes Öffnen fragt den Server einmal neu', () async {
      final _RecordingFactRepository repository = _RecordingFactRepository(
        <FactId, Fact>{const FactId(7): factWith(const FactId(7))},
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [factRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      for (var opening = 1; opening <= 2; opening++) {
        final ProviderSubscription<AsyncValue<Fact?>> page = container.listen(
          factByIdProvider(const FactId(7)),
          (_, _) {},
        );
        await container.read(factByIdProvider(const FactId(7)).future);
        page.close();
        await container.pump();
        expect(repository.requested, hasLength(opening));
      }
    });
  });
}

class _Account extends Notifier<String?> {
  @override
  String? build() => null;

  void change(String? account) => state = account;
}

/// Ein Repository, dessen Läufe der Test einzeln beendet.
class _PendingRepository extends _RecordingFactRepository {
  _PendingRepository(this.runs) : super(const <FactId, Fact>{});

  final List<Completer<FactBatch>> runs;

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) {
    runs.add(Completer<FactBatch>());
    return runs.last.future;
  }
}

/// Ein Repository, das sich merkt, wonach gefragt wurde.
class _RecordingFactRepository implements FactRepository {
  _RecordingFactRepository(this._facts, {this.list = const <Fact>[]});

  final Map<FactId, Fact> _facts;

  /// Was [fetchFacts] liefert. Leer, damit sonst nur der Einzelabruf zählt.
  final List<Fact> list;

  /// Jede Kennung, die [fetchFactById] gesehen hat, in Aufrufreihenfolge.
  final List<FactId> requested = <FactId>[];

  @override
  Future<FactBatch> fetchFactById(FactId id) async {
    requested.add(id);
    final Fact? fact = _facts[id];
    return FactBatch(facts: <Fact>[?fact], report: FactImportReport.clean);
  }

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      FactBatch(facts: list, report: FactImportReport.clean);

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}
