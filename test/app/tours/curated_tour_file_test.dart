import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/tours/tour_fixtures.dart';
import 'tour_map_harness.dart';

/// Die Akte eines geschlossenen Halts (P170).
void main() {
  final List<Fact> facts = <Fact>[
    for (int i = 1; i <= 3; i++)
      factAt(i).copyWith(
        content: FactText(
          title: 'Geheimer Titel $i',
          body: 'Geheimer Text $i',
          place: 'Geheimer Ort $i',
        ),
      ),
  ];

  Future<void> open(
    WidgetTester tester, {
    bool isOn = true,
    AppLanguage language = AppLanguage.de,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        ...toursOverrides(),
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          if (isOn) NewFeature.walkingTour,
        }),
        huntRunningProvider.overrideWithValue(false),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        tourClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 29)),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(WatchedStore(), account: account),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(),
        ),
        audioModeStoreProvider.overrideWithValue(InMemoryAudioModeStore()),
        allFactsProvider.overrideWith((ref) async => facts),
        for (final Fact fact in facts)
          factByIdProvider(fact.id).overrideWith((ref) => fact),
      ],
    );
    addTearDown(container.dispose);
    container.listen(activeTourProvider, (_, _) {});
    container
        .read(activeTourProvider.notifier)
        .startCurated(
          curatedId: 'old-town',
          start: center,
          goal: const TourGoal(latitude: 48.2, longitude: 11.6, name: 'Ziel'),
          factIds: <int>[1, 2, 3],
          minutes: 60,
          meters: 2400,
        );
    final GoRouter router = GoRouter(
      initialLocation: const FactRoute(factId: 2).location,
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (_, _) => const SizedBox.shrink(),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: const FactRoute(factId: 2).build(context, state),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('zu: Kategorie und Nummer, weder Titel noch Text noch Teilen', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Öffnet sich, wenn du da bist'), findsOneWidget);
    expect(find.text('Stopp 2 von 3'), findsOneWidget);
    expect(find.textContaining('Geheim', findRichText: true), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Geheim')), findsNothing);
    expect(find.byKey(FactPage.shareButtonKey), findsNothing);
    expect(find.byKey(FactPage.saveButtonKey), findsNothing);
    expect(find.byKey(FactPage.listenKey), findsNothing);
  });

  testWidgets('„Trotzdem lesen“ öffnet die ganze Geschichte, ohne Sammeln', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.byKey(FactPage.readAnywayKey));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Geheimer Titel 2', findRichText: true),
      findsWidgets,
    );
    expect(find.byKey(FactPage.readAnywayKey), findsNothing);
    expect(find.byKey(FactPage.discoveredKey), findsNothing);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('Schrift 2 auf 320 Pixel, ${language.code}', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await open(tester, language: language);

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(FactPage.readAnywayKey)).height,
        greaterThanOrEqualTo(48),
      );
    });
  }

  testWidgets('ohne den Schalter ist nichts zu', (tester) async {
    await open(tester, isOn: false);

    expect(find.byKey(FactPage.readAnywayKey), findsNothing);
    expect(
      find.textContaining('Geheimer Titel 2', findRichText: true),
      findsWidgets,
    );
  });
}
