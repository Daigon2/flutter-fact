import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/tours/curated_tour.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/tours/tour_fixtures.dart';
import '../tours/tour_map_harness.dart' show WatchedStore;

/// „Tour starten“ auf der Tourseite (P170).
void main() {
  late WatchedStore device;
  setUp(() => device = WatchedStore());

  Future<ProviderContainer> pumpPage(
    WidgetTester tester, {
    Set<NewFeature> on = const <NewFeature>{
      NewFeature.discover,
      NewFeature.walkingTour,
    },
    DiscoverRepository repository = const _WalkRepository(),
    int stories = 3,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 2400),
    String id = 'old-town',
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...toursOverrides(),
          newFeaturesProvider.overrideWithValue(on),
          discoverRepositoryProvider.overrideWithValue(repository),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          activeTourStoreForAccountProvider.overrideWith(
            (ref, String? account) =>
                KeyValueActiveTourStore(device, account: account),
          ),
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[
              for (int i = 1; i <= stories; i++) factAt(i, north: i * 300),
            ],
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(FactApp)),
    );
    container.read(appRouterProvider).go(DiscoverTourRoute(id: id).location);
    await tester.pumpAndSettle();
    return container;
  }

  Finder button() => find.byKey(CuratedTourStart.buttonKey);

  testWidgets('startet die Tour und wechselt zur Karte', (tester) async {
    final ProviderContainer container = await pumpPage(tester);

    await tester.tap(button());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final TourRun run =
        (container.read(activeTourProvider)! as TourRunning).run;
    expect(run.curatedId, 'old-town');
    expect(run.goal!.name, 'Friedensengel');
    expect(
      container
          .read(appRouterProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .toString(),
      const MapRoute().location,
    );
    expect(find.text('Stopp 1 von 3'), findsOneWidget);
  });

  testWidgets('auf der Karte liegt dann kein Blatt', (tester) async {
    final ProviderContainer container = await pumpPage(tester);

    await tester.tap(button());
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DiscoverSheet), findsNothing, reason: 'Bild $i');
    }
    expect(find.byType(DiscoverSheet, skipOffstage: false), findsOneWidget);
    expect(container.read(discoverSheetStageProvider), SheetStage.medium);
  });

  testWidgets('läuft schon ein Rundgang, fragt er erst', (tester) async {
    final ProviderContainer container = await pumpPage(tester);
    container.read(activeTourProvider.notifier)
      ..propose(TourPlan(start: center, minutes: 90, stops: <Fact>[factAt(1)]))
      ..setOff();
    await tester.pump();

    await tester.tap(button());
    await tester.pumpAndSettle();
    expect(find.text('Rundgang beenden?'), findsOneWidget);
    await tester.tap(find.text('Weitergehen'));
    await tester.pumpAndSettle();

    expect(
      (container.read(activeTourProvider)! as TourRunning).run.curatedId,
      isNull,
    );

    await tester.tap(button());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beenden'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      (container.read(activeTourProvider)! as TourRunning).run.curatedId,
      'old-town',
    );
  });

  testWidgets('weniger als drei Geschichten: kein Knopf', (tester) async {
    await pumpPage(tester, stories: 2);

    expect(button(), findsNothing);
  });

  testWidgets('die Beispieltouren haben keinen Knopf', (tester) async {
    await pumpPage(tester, repository: const SampleDiscoverRepository());

    expect(button(), findsNothing);
  });

  testWidgets('Schalter aus: kein Knopf, kein gelesener Stand', (tester) async {
    await pumpPage(tester, on: <NewFeature>{NewFeature.discover});

    expect(button(), findsNothing);
    expect(device.read, isEmpty);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('Schrift 2 auf 320 Pixel, ${language.code}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpPage(tester, language: language, size: const Size(320, 3000));

      expect(tester.takeException(), isNull);
      expect(tester.getSize(button()).height, greaterThanOrEqualTo(48));
    });
  }
}

/// Eine gehbare Tour über drei Fakten.
class _WalkRepository implements DiscoverRepository {
  const _WalkRepository();

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async => TourDetail(
    id: id,
    title: 'Tour',
    question: 'Frage',
    minutes: 60,
    lengthMeters: 2400,
    start: 'Marienplatz',
    end: 'Friedensengel',
    walk: (
      stops: <DiscoverWalkStop>[
        for (int i = 1; i <= 3; i++) (factId: i, line: null),
      ],
      start: (
        name: 'Marienplatz',
        latitude: centerLatitude,
        longitude: centerLongitude,
      ),
      goal: (
        name: 'Friedensengel',
        latitude: centerLatitude + 0.02,
        longitude: centerLongitude,
      ),
    ),
  );

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) =>
      noDiscoverRepository.load(citySlug: citySlug, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadTopic(
    String id, {
    required String languageCode,
  }) async => null;

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => null;
}
