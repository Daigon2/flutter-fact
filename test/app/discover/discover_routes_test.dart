import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/city/city_intro_host.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/restored_pages.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_topic_page.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';
import '../../support/recording_map_host.dart';

/// „Entdecken“ hat keinen Reiter mehr (P173, S7): Seine Seiten liegen über der
/// Karte, alte Adressen leiten um.
void main() {
  setUpAll(loadAppFonts);

  final DateTime now = DateTime(2026, 12, 30, 12);

  late ProviderContainer container;
  late RecordingMapHost host;
  final List<String> platformCalls = <String>[];

  setUp(() {
    host = RecordingMapHost();
    platformCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call.method);
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );

  bool leftTheApp() => platformCalls.contains('SystemNavigator.pop');

  /// Startet die App, auf Wunsch über den Link [link].
  Future<void> pumpApp(
    WidgetTester tester, {
    String? link,
    bool isOn = true,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    if (link != null) {
      tester.platformDispatcher.defaultRouteNameTestValue = link;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (isOn) NewFeature.discover,
          }),
          discoverRepositoryProvider.overrideWithValue(
            const SampleDiscoverRepository(),
          ),
          discoverMixStoreProvider.overrideWithValue(
            InMemoryDiscoverMixStore(DiscoverMix(number: 0, seenAt: now)),
          ),
          discoverClockProvider.overrideWithValue(() => now),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          mapHostProvider.overrideWithValue(host),
          allFactsProvider.overrideWith(
            (ref) async => const <Fact>[
              Fact(
                id: FactId(7),
                content: FactText(title: 'Geschichte 7', body: 'Ein Absatz.'),
                isApproved: true,
              ),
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
    container = ProviderScope.containerOf(tester.element(find.byType(FactApp)));
  }

  GoRouter router() => container.read(appRouterProvider);

  String path() =>
      router().routerDelegate.currentConfiguration.last.matchedLocation;

  SheetStage stage() => container.read(discoverSheetStageProvider);

  Future<void> show(WidgetTester tester, SheetStage wanted) async {
    container.read(discoverSheetStageProvider.notifier).show(wanted);
    await tester.pumpAndSettle();
  }

  final Finder surface = find.byKey(DiscoverSheet.surfaceKey);

  double sheetTop(WidgetTester tester) => tester.getTopLeft(surface).dy;

  double scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(DiscoverSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  Future<void> open(WidgetTester tester, String location) async {
    router().push<void>(location).ignore();
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  const List<(String, Type)> pages = <(String, Type)>[
    ('story/7', FactPage),
    ('tour/river', DiscoverTourPage),
    ('topic/beer', DiscoverTopicPage),
    ('district/giesing', DiscoverTopicPage),
  ];

  group('ein Link beim Kaltstart', () {
    for (final (String, Type) page in pages) {
      for (final String base in <String>['/map', '/discover']) {
        testWidgets('$base/${page.$1}: die Seite, Zurück führt zur Karte', (
          tester,
        ) async {
          await pumpApp(tester, link: '$base/${page.$1}');

          expect(path(), '/map/${page.$1}');
          expect(find.byType(page.$2), findsOneWidget);
          expect(find.byType(FloatingTabBar), findsOneWidget);

          await back(tester);
          expect(leftTheApp(), isFalse);
          expect(path(), '/map');
          expect(find.byType(MapPage), findsOneWidget);
          expect(stage(), SheetStage.medium);
          expect(surface.hitTestable(), findsOneWidget);

          await back(tester);
          expect(leftTheApp(), isTrue);
        });
      }

      testWidgets('${page.$1}: der Knopf auf der Seite führt zur Karte', (
        tester,
      ) async {
        await pumpApp(tester, link: '/map/${page.$1}');

        await tester.tap(
          page.$2 == FactPage
              ? find.byKey(FactPage.backButtonKey)
              : find.text('‹ Zurück'),
        );
        await tester.pumpAndSettle();

        expect(path(), '/map');
        expect(find.byType(MapPage), findsOneWidget);
      });
    }

    testWidgets('/discover landet auf /map, mit dem Blatt', (tester) async {
      await pumpApp(tester, link: '/discover');

      expect(path(), '/map');
      expect(find.byType(MapPage), findsOneWidget);
      expect(surface.hitTestable(), findsOneWidget);
    });
  });

  group('eine alte Adresse in der laufenden App', () {
    for (final (String, String) link in const <(String, String)>[
      ('/discover', '/map'),
      ('/discover/', '/map'),
      ('/discover/tour/river', '/map/tour/river'),
      ('/discover/story/7', '/map/story/7'),
      ('/discover/story/sieben', '/map'),
      ('/discover/podcast/1', '/map'),
    ]) {
      testWidgets('${link.$1} führt nach ${link.$2}', (tester) async {
        await pumpApp(tester);
        await openTab(tester, 'Profil');

        router().go(link.$1);
        await tester.pumpAndSettle();

        expect(path(), link.$2);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('eine Kennung mit Sonderzeichen kommt heil an', (tester) async {
      await pumpApp(tester);

      router().go('/discover/tour/a%2Fb%20c');
      await tester.pumpAndSettle();

      expect(
        tester.widget<DiscoverTourPage>(find.byType(DiscoverTourPage)).id,
        'a/b c',
      );
    });
  });

  group('von Android aufgehoben', () {
    for (final (String old, String now) in <(String, String)>[
      ('/discover', '/map'),
      ('/discover/story/7', '/map/story/7'),
      ('/map/story/7', '/map/story/7'),
      ('/map/tour/river', '/map'),
    ]) {
      testWidgets('$old kommt als $now wieder', (tester) async {
        await pumpApp(tester);
        final RouteInformation kept = router().routeInformationParser
            .restoreRouteInformation(
              router().routerDelegate.currentConfiguration,
            )!;
        final Map<Object?, Object?> state =
            kept.state! as Map<Object?, Object?>;
        // Sonst schriebe der Test am Aufgehobenen vorbei.
        expect(state['location'], '/map');

        final RouteMatchList again =
            await RestoredPagesParser(
              router().routeInformationParser,
            ).parseRouteInformationWithDependencies(
              RouteInformation(
                uri: Uri.parse(old),
                state: <Object?, Object?>{...state, 'location': old},
              ),
              tester.element(find.byType(MapPage)),
            );

        expect(again.uri.path, now);
        expect(again.isError, isFalse);
      });
    }
  });

  group('ohne den Schalter', () {
    for (final String link in <String>[
      '/discover',
      for (final String base in <String>['/map', '/discover'])
        for (final (String, Type) page in pages) '$base/${page.$1}',
    ]) {
      testWidgets('führt $link auf die Karte', (tester) async {
        await pumpApp(tester, link: link, isOn: false);

        expect(path(), '/map');
        expect(find.byType(MapPage), findsOneWidget);
        for (final (String, Type) page in pages) {
          expect(find.byType(page.$2, skipOffstage: false), findsNothing);
        }
        expect(find.byType(DiscoverSheet, skipOffstage: false), findsNothing);
      });
    }
  });

  group('der Reiter „Karte“', () {
    for (final SheetStage before in SheetStage.values) {
      testWidgets('schließt eine offene Seite und zeigt das Blatt halb, aus '
          '${before.name}', (tester) async {
        await pumpApp(tester);
        final double medium = sheetTop(tester);
        await show(tester, before);
        await open(tester, '/map/topic/beer');
        await open(tester, '/map/tour/river');

        await openTab(tester, 'Karte');

        expect(path(), '/map');
        expect(find.byType(DiscoverTourPage), findsNothing);
        expect(stage(), SheetStage.medium);
        expect(sheetTop(tester), moreOrLessEquals(medium));
      });
    }

    testWidgets('aus einem anderen Reiter steht die offene Seite noch da, '
        'darunter das Blatt wie zuvor', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      final double top = sheetTop(tester);
      final double before = scrolled(tester);
      expect(before, greaterThan(100));
      await open(tester, '/map/tour/river');

      await openTab(tester, 'Profil');
      expect(find.byType(DiscoverTourPage), findsNothing);
      await openTab(tester, 'Karte');
      expect(path(), '/map/tour/river');
      expect(find.byType(DiscoverTourPage), findsOneWidget);

      await back(tester);
      expect(path(), '/map');
      expect(stage(), SheetStage.full);
      expect(sheetTop(tester), top);
      expect(scrolled(tester), before);

      // Erst jetzt ist das Blatt an der Reihe.
      await back(tester);
      expect(stage(), SheetStage.medium);
      expect(leftTheApp(), isFalse);
    });

    testWidgets('Zurück aus einem anderen Reiter ebenso', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      await open(tester, '/map/tour/river');
      await openTab(tester, 'Profil');

      await back(tester);

      expect(path(), '/map/tour/river');
      expect(stage(), SheetStage.full);
    });
  });

  group('Wischen vom linken Rand auf iOS', () {
    for (final (String, Type) page in pages) {
      testWidgets(
        'schließt ${page.$1}, das volle Blatt bleibt',
        (tester) async {
          await pumpApp(tester);
          await show(tester, SheetStage.full);
          await open(tester, '/map/${page.$1}');
          expect(find.byType(page.$2), findsOneWidget);

          await tester.flingFrom(
            const Offset(5, 400),
            const Offset(300, 0),
            1000,
          );
          await tester.pumpAndSettle();

          expect(path(), '/map');
          expect(find.byType(page.$2), findsNothing);
          expect(stage(), SheetStage.full);
          expect(leftTheApp(), isFalse);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  });

  testWidgets('die Karte bleibt beim Öffnen und Schließen dieselbe und steht '
      'still', (tester) async {
    await pumpApp(tester);
    final Finder map = find.byType(MapSurface, skipOffstage: false);
    final State<StatefulWidget> before = tester.state(map);
    host.intents.clear();

    for (final (String, Type) page in pages) {
      await open(tester, '/map/${page.$1}');
      // Sonst käme die Einladung zur Stadt über der Seite.
      expect(
        tester.widget<CityIntroHost>(find.byType(CityIntroHost)).mapIsShown,
        isFalse,
      );
      expect(find.byType(page.$2), findsOneWidget);
      expect(tester.state(map), same(before), reason: page.$1);
      await back(tester);
      expect(path(), '/map');
      expect(tester.state(map), same(before), reason: page.$1);
    }
    await tester.pump(const Duration(seconds: 5));

    expect(host.intents, isEmpty);
  });
}
