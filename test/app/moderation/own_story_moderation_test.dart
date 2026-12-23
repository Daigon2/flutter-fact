import 'dart:async';

import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/moderation/fake_moderation_repository.dart';

/// Unter der eigenen Geschichte steht weder „Verfasser blockieren“ noch
/// „Geschichte melden“ (P104, E-260).
///
/// Der Weg ist der echte: Repository, `allFactsProvider`, `factByIdProvider`
/// und die Knöpfe aus der Komposition, für Akte und Leser.
void main() {
  /// Eine Geschichte aus der Community, wie der Server sie liefert.
  Fact story({bool isMine = false}) => Fact(
    id: const FactId(1),
    categoryId: 'hist',
    content: const FactText(title: 'Die Nachbarin', body: 'Sie wusste alles.'),
    isUserCreated: true,
    isMine: isMine,
  );

  late _Facts facts;
  late String? account;
  late ProviderContainer container;

  setUp(() {
    facts = _Facts();
    account = 'user-a';
  });

  Future<void> pumpActions(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        factRepositoryProvider.overrideWithValue(facts),
        collectedFactsAccountProvider.overrideWith((ref) => account),
        moderationRepositoryProvider.overrideWithValue(
          FakeModerationRepository(),
        ),
        moderationSignedInProvider.overrideWithValue(true),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? child) {
                final Fact? fact = ref
                    .watch(factByIdProvider(const FactId(1)))
                    .value;
                if (fact == null) {
                  return const Text('leer');
                }
                return ListView(
                  children: <Widget>[
                    Text(fact.canonicalTitle),
                    ?storyModerationActions(
                      context,
                      ref,
                      fact,
                      account: ref.watch(collectedFactsAccountProvider),
                      onSignIn: () {},
                    ),
                    ?readerStoryModerationActions(
                      ref,
                      fact,
                      account: ref.watch(collectedFactsAccountProvider),
                      onSignIn: () {},
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Die Nachbarin'), findsOneWidget);
  }

  testWidgets('eigene Geschichte: weder blockieren noch melden', (
    tester,
  ) async {
    facts.answer = () async => story(isMine: true);
    await pumpActions(tester);

    expect(find.byType(ModerationActions), findsNothing);
    expect(find.text('Verfasser blockieren'), findsNothing);
    expect(find.text('Geschichte melden'), findsNothing);
  });

  testWidgets('fremde Geschichte, oder ein Server ohne is_mine: wie bisher '
      'beides', (tester) async {
    facts.answer = () async => story();
    await pumpActions(tester);

    // Je einmal in der Akte und im Leser.
    expect(find.text('Verfasser blockieren'), findsNWidgets(2));
    expect(find.text('Geschichte melden'), findsNWidgets(2));
  });

  testWidgets('nach einem Kontowechsel gilt sie sofort als fremd, auch '
      'solange das Neuladen läuft und wenn es scheitert', (tester) async {
    facts.answer = () async => story(isMine: true);
    await pumpActions(tester);
    expect(find.byType(ModerationActions), findsNothing);

    final Completer<Fact> pending = Completer<Fact>();
    facts.answer = () => pending.future;
    account = 'user-b';
    container.invalidate(collectedFactsAccountProvider);
    await tester.pump();
    await tester.pump();

    // Die alten Fakten bleiben stehen, die Kennzeichnung nicht.
    expect(find.text('Die Nachbarin'), findsOneWidget);
    expect(find.text('Verfasser blockieren'), findsNWidgets(2));

    pending.completeError(StateError('kein Netz'));
    await tester.pumpAndSettle();
    expect(find.text('Verfasser blockieren'), findsNWidgets(2));
  });
}

/// Ein Server, der [answer] auf jede Frage gibt.
class _Facts implements FactRepository {
  late Future<Fact> Function() answer;

  Future<FactBatch> _batch() async =>
      FactBatch(facts: <Fact>[await answer()], report: FactImportReport.clean);

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) => _batch();

  @override
  Future<FactBatch> fetchFactById(FactId id) => _batch();

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}
