import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/discover/discover_composition.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/sealed_fact_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/presentation/map_camera_driver.dart';
import 'package:fact_app/map/presentation/map_camera_host.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/daily/fake_daily_repository.dart';
import '../../support/app_fonts.dart';
import '../../support/recording_map_host.dart';

/// Eine Geschichte und die Geschichte des Tages, aus „Entdecken“ geöffnet
/// (P172).
void main() {
  setUpAll(loadAppFonts);

  final DateTime now = DateTime(2026, 12, 29, 12);

  const City munich = City(id: CityId('m'), slug: 'muenchen', name: 'München');

  Fact fact(int id) => Fact(
    id: FactId(id),
    content: FactText(
      title: 'Geschichte $id',
      body: 'Ein Absatz, lang genug, um als Text zu gelten. ' * 6,
    ),
    city: const FactCity('München', id: CityId('m')),
    coordinates: const FactCoordinates(latitude: 48.19, longitude: 11.65),
    isApproved: true,
  );

  late RecordingMapHost host;
  late InMemoryCollectedFactsStore collected;

  setUp(() {
    host = RecordingMapHost();
    collected = InMemoryCollectedFactsStore();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    List<int> ids = const <int>[1, 2],
    Set<int> sealed = const <int>{},
    Size size = const Size(390, 844),
    double textScale = 1,
    AppLanguage language = AppLanguage.de,
    bool stays = false,
    bool realHost = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            NewFeature.discover,
          }),
          discoverRepositoryProvider.overrideWithValue(
            const SampleDiscoverRepository(),
          ),
          discoverLiveProvider.overrideWith(discoverLiveOf),
          mapDailyInviteProvider.overrideWith(mapDailyInviteOf),
          discoverMixStoreProvider.overrideWithValue(
            InMemoryDiscoverMixStore(DiscoverMix(number: 0, seenAt: now)),
          ),
          discoverClockProvider.overrideWithValue(() => now),
          // Heute gibt es keine Geschichte.
          dailyRepositoryProvider.overrideWithValue(
            FakeDailyRepository(DailyFeed(serverDay: FakeDailyRepository.day)),
          ),
          citiesProvider.overrideWith((ref) async => const <City>[munich]),
          currentCityProvider.overrideWithValue(munich),
          sealedFactsProvider.overrideWithValue(<int, int>{
            for (final int id in sealed) id: 1,
          }),
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[for (final int id in ids) fact(id)],
          ),
          collectedFactsStoreProvider.overrideWithValue(collected),
          if (!realHost) mapHostProvider.overrideWithValue(host),
          // Rund zwei Kilometer vom Fakt entfernt.
          userLocationProvider.overrideWithBuild(
            (ref, notifier) => UserLocationState(
              fix: DevicePosition(
                latitude: 48.17,
                longitude: 11.65,
                accuracyInMeters: 5,
                measuredAtUtc: now.toUtc(),
              ),
            ),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(FactApp)),
    );
    if (!stays) {
      container.read(discoverSheetStageProvider.notifier).show(SheetStage.full);
      await tester.pumpAndSettle();
    }
    return container;
  }

  String path(ProviderContainer container) => container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  Future<void> openStory(
    WidgetTester tester,
    ProviderContainer container, [
    int id = 1,
  ]) async {
    container
        .read(appRouterProvider)
        .push<void>(DiscoverStoryRoute(factId: id).location)
        .ignore();
    await tester.pumpAndSettle();
  }

  Future<void> scrollToEnd(WidgetTester tester) async {
    final ScrollableState scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(FactPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  /// Ab jetzt nimmt der echte Host Fahrten an.
  Future<_Driver> bringMapToLife(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    final _Driver driver = _Driver();
    final MapCameraHost camera = MapCameraHost(
      diagnostics: const SilentDiagnosticSink(),
    );
    container.read(mapHostRegistryProvider).attach(camera);
    camera.bindSurface(
      driver: driver,
      camera: const MapCameraView(
        center: MapPosition(latitude: 48, longitude: 11),
        zoom: 14,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    return driver;
  }

  Finder next(String id) => find.descendant(
    of: find.byType(FactPage),
    matching: find.byKey(Key('discover-entry-$id')),
  );

  Finder section() => find.descendant(
    of: find.byType(FactPage),
    matching: find.byKey(const Key('discover-section-next')),
  );

  group('Hinlaufen', () {
    testWidgets('öffnet die Karte und fliegt zum Ort der Geschichte', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      await openStory(tester, container);
      host.intents.clear();

      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pumpAndSettle();

      expect(path(container), '/map');
      final MapFlightRequest flight = container.read(mapFlightRequestProvider)!;
      expect((flight as MapFlightToFact).factId, '1');
      expect(flight.position.latitude, 48.19);
      expect(host.intents, isNotEmpty);
    });

    testWidgets('fliegt auch, wenn die Karte noch nie zu sehen war', (
      tester,
    ) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/map/story/1';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      // Der echte Host: ohne Fläche lässt er jede Absicht fallen.
      final ProviderContainer container = await pumpApp(
        tester,
        stays: true,
        realHost: true,
      );
      expect(find.byType(FactPage), findsOneWidget);
      expect(find.byType(MapPage), findsNothing);

      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pumpAndSettle();
      expect(path(container), '/map');

      final _Driver driver = await bringMapToLife(tester, container);

      // Genau ein Flug, und der Anflug auf den Standort überschreibt ihn nicht.
      expect(driver.targets, hasLength(1));
      expect(driver.targets.single.center.latitude, 48.19);
      expect(driver.targets.single.zoom, factFlightZoom);
      expect(find.byType(FactTeaserCard), findsOneWidget);
    });

    /// Kaltstart in der Geschichte, dann „Hinlaufen“. Die Karte lebt noch
    /// nicht.
    Future<ProviderContainer> walkFromColdStart(WidgetTester tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/map/story/1';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      final ProviderContainer container = await pumpApp(
        tester,
        stays: true,
        realHost: true,
      );
      expect(find.byType(FactPage), findsOneWidget);
      expect(find.byType(MapPage), findsNothing);
      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('nach Kaltstart: Blatt klein, dann die Karte zum Fakt', (
      tester,
    ) async {
      final ProviderContainer container = await walkFromColdStart(tester);

      expect(find.byKey(DiscoverSheet.pillKey).hitTestable(), findsOneWidget);
      expect(find.byKey(DiscoverSheet.surfaceKey).hitTestable(), findsNothing);

      await bringMapToLife(tester, container);
      expect(find.byType(FactTeaserCard), findsOneWidget);
      // Die Karte unten meldet sich nach dem Bild, das Blatt weicht im nächsten.
      await tester.pump();
      expect(find.byType(DiscoverSheet), findsNothing);

      // Nach dem Flug bleibt es klein.
      await tester.drag(find.byType(FactTeaserCard), const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(find.byType(FactTeaserCard), findsNothing);
      expect(find.byKey(DiscoverSheet.pillKey).hitTestable(), findsOneWidget);
      expect(container.read(discoverSheetStageProvider), SheetStage.small);
    });

    testWidgets('wer das Blatt bedient, verwirft den wartenden Flug nicht', (
      tester,
    ) async {
      final ProviderContainer container = await walkFromColdStart(tester);

      await tester.tap(find.byKey(DiscoverSheet.pillKey));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(DiscoverSheet.gripKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(container.read(discoverSheetStageProvider), SheetStage.full);

      final _Driver driver = await bringMapToLife(tester, container);

      expect(driver.targets.single.center.latitude, 48.19);
      expect(find.byType(FactTeaserCard), findsOneWidget);
      // Der Flug ändert nicht noch einmal, was danach eingestellt wurde.
      expect(container.read(discoverSheetStageProvider), SheetStage.full);
    });

    testWidgets('schließt die Geschichte, danach zeigt „Karte“ das Blatt', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      await openStory(tester, container);
      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(FloatingTabBar),
          matching: find.text('Karte'),
        ),
      );
      await tester.pumpAndSettle();

      expect(path(container), '/map');
      expect(find.byType(FactPage, skipOffstage: false), findsNothing);
      expect(container.read(discoverSheetStageProvider), SheetStage.medium);
    });

    testWidgets('auf der Karte geöffnet schließt der Knopf wie bisher', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      container.read(appRouterProvider).go(const MapRoute().location);
      await tester.pumpAndSettle();
      const FactRoute(
        factId: 1,
      ).go(tester.element(find.byType(FloatingTabBar)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pumpAndSettle();

      expect(path(container), '/map');
      expect(container.read(mapFlightRequestProvider), isNull);
    });
  });

  group('„Weiter“ unter der Geschichte', () {
    testWidgets('schlägt Verschiedenes vor, nie die offene Geschichte', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      await openStory(tester, container);
      await scrollToEnd(tester);

      expect(section(), findsOneWidget);
      expect(next('history'), findsOneWidget);
      expect(next('old-town'), findsOneWidget);
      expect(next('story-2'), findsOneWidget);
      expect(next('story-1'), findsNothing);
      // Der große Knopf verdeckt nichts davon.
      expect(
        tester.getRect(next('story-2')).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(FactPage.collectButtonKey)).top,
        ),
      );
    });

    testWidgets('ein Tipp geht weiter, zurück führt zur Geschichte', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      await openStory(tester, container);
      await scrollToEnd(tester);

      await tester.tap(next('old-town'));
      await tester.pumpAndSettle();
      expect(find.byType(DiscoverTourPage), findsOneWidget);

      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      expect(path(container), '/map/story/1');
    });

    testWidgets('gibt es nur die offene, fehlt der dritte Vorschlag', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(
        tester,
        ids: const <int>[1],
      );
      await openStory(tester, container);
      await scrollToEnd(tester);

      expect(next('history'), findsOneWidget);
      expect(next('story-1'), findsNothing);
      expect(next('daily'), findsNothing);
    });

    testWidgets('nicht unter einem geschlossenen Halt', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        sealed: <int>{1},
      );
      await openStory(tester, container);
      await scrollToEnd(tester);

      expect(section(), findsNothing);
    });

    testWidgets('nicht auf der Karte', (tester) async {
      final ProviderContainer container = await pumpApp(tester);
      container.read(appRouterProvider).go(const MapRoute().location);
      await tester.pumpAndSettle();
      const FactRoute(
        factId: 1,
      ).go(tester.element(find.byType(FloatingTabBar)));
      await tester.pumpAndSettle();
      await scrollToEnd(tester);

      expect(section(), findsNothing);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('Schrift 2 auf 320 Pixel, ${language.code}', (tester) async {
        final ProviderContainer container = await pumpApp(
          tester,
          size: const Size(320, 640),
          textScale: 2,
          language: language,
        );
        await openStory(tester, container);
        await scrollToEnd(tester);

        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(next('story-2')).bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byKey(FactPage.collectButtonKey)).top,
          ),
        );
      });
    }
  });

  testWidgets('Zurück führt ins Blatt, in dieselbe Höhe und Rollstelle', (
    tester,
  ) async {
    final ProviderContainer container = await pumpApp(tester);
    final Finder inSheet = find
        .descendant(
          of: find.byType(DiscoverSheet),
          matching: find.byType(Scrollable),
        )
        .first;
    final Finder tile = find.byKey(DiscoverRow.tileKey('story-1'));
    await tester.scrollUntilVisible(tile, 150, scrollable: inSheet);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    double scrolled() => tester.state<ScrollableState>(inSheet).position.pixels;
    final double before = scrolled();
    expect(before, greaterThan(50));

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(path(container), '/map/story/1');
    expect(find.byType(FactPage), findsOneWidget);
    await tester.tap(find.byKey(FactPage.backButtonKey));
    await tester.pumpAndSettle();

    expect(path(container), '/map');
    expect(container.read(discoverSheetStageProvider), SheetStage.full);
    expect(scrolled(), before);
    expect(tile.hitTestable(), findsOneWidget);
  });

  group('die leere Geschichte des Tages', () {
    testWidgets('führt aus „Weiterstöbern“ zurück ins Blatt', (tester) async {
      final ProviderContainer container = await pumpApp(tester);
      await tester.scrollUntilVisible(
        find.byKey(DiscoverContentView.doorKey),
        300,
        scrollable: find
            .descendant(
              of: find.byType(DiscoverSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(DiscoverContentView.doorKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DiscoverContentView.doorKey));
      await tester.pumpAndSettle();
      expect(find.byType(DailyPage), findsOneWidget);
      expect(find.text('Zurück zur Karte'), findsNothing);

      await tester.tap(find.text('Zurück'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyPage), findsNothing);
      expect(path(container), '/map');
      expect(container.read(discoverSheetStageProvider), SheetStage.full);
      expect(
        find.byKey(DiscoverContentView.doorKey).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('heißt von der Karte aus weiter „Zurück zur Karte“', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      container.read(appRouterProvider).go(const MapRoute().location);
      await tester.pumpAndSettle();
      const DailyRoute()
          .push<void>(tester.element(find.byType(FloatingTabBar)))
          .ignore();
      await tester.pumpAndSettle();

      expect(find.text('Zurück zur Karte'), findsOneWidget);
    });
  });
}

/// Das SDK, so schmal wie die Naht [MapCameraDriver].
class _Driver implements MapCameraDriver {
  final List<MapCameraView> targets = <MapCameraView>[];

  @override
  Future<bool?> animate(MapCameraView target, Duration duration) async {
    targets.add(target);
    return true;
  }

  @override
  Future<bool?> jump(MapCameraView target) async {
    targets.add(target);
    return true;
  }

  @override
  Future<void> setTopInset(double insetInScreenPixels) async {}
}
