import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// E-141: die Akte ohne Netz, mit den echten Providern und nur dem
/// Repository als Attrappe. Ein überschriebener `factByIdProvider` hätte den
/// Fehler nie gezeigt.
void main() {
  Fact factWith(int id, String title) => Fact(
    id: FactId(id),
    content: FactText(title: title),
  );

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    _FakeFactRepository repository, {
    bool factsLoaded = true,
    AppLanguage language = AppLanguage.de,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        factRepositoryProvider.overrideWithValue(repository),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (factsLoaded) {
      await container.read(allFactsProvider.future);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: FactPage(
              factId: const FactId(7),
              collectGate: FactCollectGate.noLocation,
              collectReward: const FactCollectReward(coins: 1, xp: 1),
              onCollect: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  final Finder spinner = find.byType(CircularProgressIndicator);
  Finder text(String key, [AppLanguage language = AppLanguage.de]) =>
      find.text(AppStrings.of(language).text(key));

  testWidgets('ein Fakt, den die App schon hat, steht auch ohne Netz da', (
    tester,
  ) async {
    final _FakeFactRepository repository = _FakeFactRepository(
      all: <Fact>[factWith(7, 'Alter Peter')],
      byId: () async => throw const FactBackendUnreachable(code: 'offline'),
    );

    await pumpPage(tester, repository);

    expect(find.text('Alter Peter'), findsOneWidget);
    expect(spinner, findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Alter Peter'), findsOneWidget);
  });

  testWidgets('er wartet auch nicht auf eine Antwort, die nie kommt', (
    tester,
  ) async {
    await pumpPage(
      tester,
      _FakeFactRepository(
        all: <Fact>[factWith(7, 'Alter Peter')],
        byId: () => Completer<Fact?>().future,
      ),
    );

    expect(find.text('Alter Peter'), findsOneWidget);
  });

  testWidgets('mit Netz kommt im Hintergrund die frische Fassung', (
    tester,
  ) async {
    final Completer<Fact?> answer = Completer<Fact?>();
    await pumpPage(
      tester,
      _FakeFactRepository(
        all: <Fact>[factWith(7, 'Alter Peter')],
        byId: () => answer.future,
      ),
    );
    expect(find.text('Alter Peter'), findsOneWidget);

    answer.complete(factWith(7, 'Alter Peter, neu'));
    await tester.pumpAndSettle();

    expect(find.text('Alter Peter, neu'), findsOneWidget);
    expect(find.text('Alter Peter'), findsNothing);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('ein fremder Fakt endet im Fehler mit Knopf, nicht im Kreis '
        '(${language.code})', (tester) async {
      bool online = false;
      final _FakeFactRepository repository = _FakeFactRepository(
        all: <Fact>[factWith(8, 'Neues Rathaus')],
        byId: () async => online
            ? factWith(7, 'Alter Peter')
            : throw const FactBackendUnreachable(code: 'offline'),
      );

      await pumpPage(tester, repository, language: language);
      await tester.pump();

      expect(spinner, findsNothing);
      expect(
        find.textContaining(AppStrings.of(language).text('fact.loadFailed')),
        findsOneWidget,
      );
      expect(text('fact.notFound', language), findsNothing);
      expect(repository.requests, 1);

      online = true;
      await tester.tap(find.byKey(FactPage.retryKey));
      await tester.pumpAndSettle();

      expect(find.text('Alter Peter'), findsOneWidget);
      expect(repository.requests, 2);
    });
  }

  testWidgets('kennt ihn auch der Server nicht, steht das da', (tester) async {
    await pumpPage(
      tester,
      _FakeFactRepository(all: const <Fact>[], byId: () async => null),
    );
    await tester.pump();

    expect(text('fact.notFound'), findsOneWidget);
    expect(find.byKey(FactPage.retryKey), findsNothing);
  });

  testWidgets('kommt die Faktenliste erst danach, öffnet sich die Akte', (
    tester,
  ) async {
    final Completer<List<Fact>> list = Completer<List<Fact>>();
    await pumpPage(
      tester,
      _FakeFactRepository(
        loadAll: () => list.future,
        byId: () => Completer<Fact?>().future,
      ),
      factsLoaded: false,
    );
    expect(spinner, findsOneWidget);

    list.complete(<Fact>[factWith(7, 'Alter Peter')]);
    await tester.pumpAndSettle();

    expect(find.text('Alter Peter'), findsOneWidget);
  });
}

class _FakeFactRepository implements FactRepository {
  _FakeFactRepository({
    required this.byId,
    this.all = const <Fact>[],
    this.loadAll,
  });

  final List<Fact> all;
  final Future<List<Fact>> Function()? loadAll;
  final Future<Fact?> Function() byId;

  /// Wie oft einzeln gefragt wurde.
  int requests = 0;

  @override
  Future<FactBatch> fetchFactById(FactId id) async {
    requests++;
    final Fact? fact = await byId();
    return FactBatch(facts: <Fact>[?fact], report: FactImportReport.clean);
  }

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      FactBatch(
        facts: await (loadAll?.call() ?? Future<List<Fact>>.value(all)),
        report: FactImportReport.clean,
      );

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}
