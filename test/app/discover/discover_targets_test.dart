import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_overview_sheet.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/next_rule.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_topic_page.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_news_line.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';

/// Die Ziele hinter „Entdecken“ (P168): jede Karte führt irgendwohin, die
/// Seite endet mit der Tür in den Feed.
void main() {
  setUpAll(loadAppFonts);

  final DateTime now = DateTime(2026, 12, 27, 12);

  /// Ohne [location] steht das Blatt voll auf der Karte.
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Set<NewFeature> on = const <NewFeature>{NewFeature.discover},
    DiscoverRepository repository = const SampleDiscoverRepository(),
    Size size = const Size(390, 3000),
    AppLanguage language = AppLanguage.de,
    double textScale = 1,
    int mix = 0,
    String? location,
    List<Fact> facts = const <Fact>[],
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
          newFeaturesProvider.overrideWithValue(on),
          discoverRepositoryProvider.overrideWithValue(repository),
          discoverMixStoreProvider.overrideWithValue(
            InMemoryDiscoverMixStore(DiscoverMix(number: mix, seenAt: now)),
          ),
          discoverClockProvider.overrideWithValue(() => now),
          cityRepositoryProvider.overrideWithValue(const _Cities()),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => facts),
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
    if (location != null) {
      container.read(appRouterProvider).go(location);
    } else if (on.contains(NewFeature.discover)) {
      container.read(discoverSheetStageProvider.notifier).show(SheetStage.full);
    }
    await tester.pumpAndSettle();
    return container;
  }

  String path(ProviderContainer container) => container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tile(DiscoverRowKind row, String id) => find.descendant(
    of: find.byKey(DiscoverRow.rowKey(row)),
    matching: find.byKey(DiscoverRow.tileKey(id)),
  );

  int branch(WidgetTester tester) => tester
      .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
      .currentIndex;

  double top(WidgetTester tester, String key) =>
      tester.getTopLeft(find.byKey(Key(key))).dy;

  group('die Bilder', () {
    testWidgets('eine Kachel mit Bild zeigt es, eine ohne nicht', (
      tester,
    ) async {
      await pumpApp(tester);
      Finder picture(Finder tile) =>
          find.descendant(of: tile, matching: find.byType(Image));
      expect(picture(tile(DiscoverRowKind.tours, 'river')), findsOneWidget);
      expect(picture(tile(DiscoverRowKind.cities, 'weimar')), findsOneWidget);
      expect(
        picture(tile(DiscoverRowKind.reading, 'read-gates')),
        findsNothing,
      );
    });

    for (final String? location in <String?>[null, '/map/tour/old-town']) {
      testWidgets('der Nachweis bleibt mit großer Schrift im Bild: '
          '${location ?? 'Blatt'}', (tester) async {
        await pumpApp(
          tester,
          size: const Size(320, 2400),
          textScale: 2,
          location: location,
        );
        final Rect badge = tester.getRect(
          find
              .descendant(
                of: find.byType(CityPictureCreditBadge).first,
                matching: find.byType(Text),
              )
              .first,
        );
        final Rect frame = tester.getRect(
          find.byType(PictureOverGradient).first,
        );
        expect(badge.left, greaterThanOrEqualTo(frame.left));
        expect(badge.right, lessThanOrEqualTo(frame.right));
      });
    }
  });

  group('die Ziele', () {
    for (final (DiscoverRowKind, String, String) entry
        in <(DiscoverRowKind, String, String)>[
          (DiscoverRowKind.resume, 'resume-beer', '/map/topic/beer'),
          (DiscoverRowKind.themes, 'water', '/map/topic/water'),
          (DiscoverRowKind.districts, 'giesing', '/map/district/giesing'),
          (DiscoverRowKind.tours, 'river', '/map/tour/river'),
        ]) {
      testWidgets('führt ${entry.$2} nach ${entry.$3}', (tester) async {
        final ProviderContainer container = await pumpApp(tester);

        await tap(tester, tile(entry.$1, entry.$2));

        expect(path(container), entry.$3);
        expect(find.byType(FloatingTabBar), findsOneWidget);
      });
    }

    for (final (String, int, String) card in <(String, int, String)>[
      ('tour', 2, '/map/tour/old-town'),
      ('theme', 3, '/map/topic/water'),
      ('story', 0, '/daily'),
      ('quiz', 1, '/daily'),
    ]) {
      testWidgets('führt die Bühnenkarte ${card.$1} nach ${card.$3}', (
        tester,
      ) async {
        final ProviderContainer container = await pumpApp(tester, mix: card.$2);

        await tap(tester, find.byKey(DiscoverStage.cardKey(card.$1)));

        expect(path(container), card.$3);
      });
    }

    testWidgets('fliegt die Karte zu einer Stadt aus dem Katalog', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);

      await tap(tester, tile(DiscoverRowKind.cities, 'regensburg'));

      expect(path(container), '/map');
      final MapFlightRequest? flight = container.read(mapFlightRequestProvider);
      expect(flight, isA<MapFlightToPlace>());
      expect(flight!.position.latitude, 49.0);
    });

    testWidgets('öffnet für eine fremde Stadt die Stadtübersicht', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);

      await tap(tester, tile(DiscoverRowKind.cities, 'weimar'));

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(path(container), '/map');
    });

    testWidgets('führt ein Spiel zu „Spielen“', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        on: <NewFeature>{NewFeature.discover, NewFeature.play},
      );

      await tap(tester, tile(DiscoverRowKind.games, 'hunt'));

      expect(path(container), '/challenges');
    });

    testWidgets('führt die Zeile für Neues zur Tour', (tester) async {
      final ProviderContainer container = await pumpApp(tester);

      await tap(tester, find.byType(DiscoverNewsLine));

      expect(path(container), '/map/tour/evening');
    });

    for (final (NewsKind, DiscoverTarget, String) news
        in <(NewsKind, DiscoverTarget, String)>[
          (NewsKind.yesterday, const BookTarget(), '/collection'),
          (NewsKind.medal, const BookTarget(), '/collection'),
        ]) {
      testWidgets('führt ${news.$1.name} ins Reisebuch', (tester) async {
        final ProviderContainer container = await pumpApp(
          tester,
          repository: _Fixed(
            content: DiscoverContent(
              news: <NewsItem>[
                NewsItem(kind: news.$1, title: 'x', target: news.$2),
              ],
            ),
          ),
        );

        await tap(tester, find.byType(DiscoverNewsLine));

        expect(path(container), news.$3);
      });
    }

    testWidgets('führt eine Geschichte zum Fakt', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        repository: _Fixed(
          topic: TopicDetail(
            id: 'x',
            title: 'Thema X',
            question: 'Frage?',
            stories: const <DiscoverItem>[
              DiscoverItem(id: 's', title: 'Eins', target: StoryTarget(7)),
            ],
          ),
        ),
        location: const DiscoverTopicRoute(id: 'x').location,
      );

      await tap(tester, find.text('Eins'));

      expect(path(container), '/map/story/7');

      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      expect(path(container), '/map/topic/x');
    });

    testWidgets('ohne Ziel ist eine Kachel nicht antippbar und kein Knopf', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      final SemanticsHandle semantics = tester.ensureSemantics();
      final Finder reading = tile(DiscoverRowKind.reading, 'read-gates');

      await tap(tester, reading);

      expect(path(container), '/map');
      expect(tester.getSemantics(reading), isNot(isSemantics(isButton: true)));
      expect(
        tester.getSemantics(tile(DiscoverRowKind.tours, 'river')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });

  group('eine Stadt, auf der Karte gewählt', () {
    final Finder sheet = find.byType(DiscoverSheet, skipOffstage: false);
    final Finder pill = find.byKey(DiscoverSheet.pillKey).hitTestable();
    final Finder cityPill = find.byType(MapCityPill);
    final Finder overview = find.byType(CityOverviewSheet);

    Future<ProviderContainer> pumpMap(
      WidgetTester tester, {
      Set<NewFeature> on = const <NewFeature>{NewFeature.discover},
    }) => pumpApp(
      tester,
      on: on,
      location: const MapRoute().location,
      // Nur Orte mit Geschichten stehen im Stadtblatt.
      facts: const <Fact>[
        Fact(
          id: FactId(1),
          content: FactText(title: 'Dom'),
          city: FactCity('Regensburg', id: CityId('r')),
          coordinates: FactCoordinates(latitude: 49.02, longitude: 12.1),
          isApproved: true,
        ),
      ],
    );

    void expectFlight(ProviderContainer container) {
      expect(path(container), '/map');
      final MapFlightRequest? flight = container.read(mapFlightRequestProvider);
      expect(flight, isA<MapFlightToPlace>());
      expect(flight!.position.latitude, 49.0);
    }

    Future<void> chooseCity(WidgetTester tester) => tap(
      tester,
      find.descendant(of: overview, matching: find.text('Regensburg')),
    );

    testWidgets('die Stadtkachel im vollen Blatt: klein und Flug', (
      tester,
    ) async {
      final ProviderContainer container = await pumpMap(tester);
      await tap(tester, find.byKey(DiscoverSheet.largerKey));

      await tap(tester, tile(DiscoverRowKind.cities, 'regensburg'));

      expectFlight(container);
      expect(pill, findsOneWidget);
    });

    testWidgets('die Wahl im Stadtblatt: klein und Flug', (tester) async {
      final ProviderContainer container = await pumpMap(tester);
      await tap(tester, find.byKey(DiscoverContentView.cityKey));

      await chooseCity(tester);

      expectFlight(container);
      expect(pill, findsOneWidget);
    });

    testWidgets('die Wahl an der Stadt-Pille: klein und Flug', (tester) async {
      final ProviderContainer container = await pumpMap(tester);
      await tap(tester, cityPill);

      await chooseCity(tester);

      expectFlight(container);
      expect(pill, findsOneWidget);
    });

    testWidgets('ohne Wahl bleibt das Blatt, wie es war', (tester) async {
      final ProviderContainer container = await pumpMap(tester);
      await tap(tester, cityPill);

      await tap(
        tester,
        find.descendant(
          of: overview,
          matching: find.bySemanticsLabel('Schließen'),
        ),
      );

      expect(overview, findsNothing);
      expect(container.read(mapFlightRequestProvider), isNull);
      expect(container.read(discoverSheetStageProvider), SheetStage.medium);
    });

    testWidgets('ohne den Schalter nur der Flug, kein Blatt', (tester) async {
      final ProviderContainer container = await pumpMap(
        tester,
        on: <NewFeature>{},
      );
      await tap(tester, cityPill);

      await chooseCity(tester);

      expectFlight(container);
      expect(sheet, findsNothing);
      // Niemand fragt auch nur nach der Stufe.
      expect(container.exists(discoverSheetStageProvider), isFalse);
    });
  });

  group('die Tür am Ende', () {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('steht nach den Städten und führt nach /daily, '
          '${language.code}', (tester) async {
        final ProviderContainer container = await pumpApp(
          tester,
          language: language,
        );
        final bool german = language == AppLanguage.de;

        expect(
          top(tester, 'discover-door'),
          greaterThan(
            tester
                .getBottomLeft(
                  find.byKey(DiscoverRow.rowKey(DiscoverRowKind.cities)),
                )
                .dy,
          ),
        );
        expect(
          find.text(german ? 'Weiterstöbern' : 'Keep exploring'),
          findsOneWidget,
        );
        expect(
          find.text(
            german
                ? 'Geschichten und Rätsel aus allen Städten'
                : 'Stories and puzzles from every city',
          ),
          findsOneWidget,
        );

        await tap(tester, find.byKey(DiscoverContentView.doorKey));

        expect(path(container), '/daily');
        expect(find.byType(DailyPage), findsOneWidget);
      });
    }
  });

  group('die Tourseite', () {
    testWidgets('zeigt die Abschnitte in ihrer Reihenfolge, ohne Knopf zum '
        'Starten', (tester) async {
      await pumpApp(
        tester,
        location: const DiscoverTourRoute(id: 'old-town').location,
      );

      final List<double> tops = <double>[
        for (final String key in <String>[
          'discover-hero',
          'discover-facts',
          'discover-ends',
          'discover-section-stops',
          'discover-section-next',
        ])
          top(tester, key),
      ];
      expect(tops, orderedEquals(<double>[...tops]..sort()));
      expect(find.text('Rund um die Altstadt'), findsOneWidget);
      expect(find.text('60 Min.'), findsOneWidget);
      expect(find.text('2,4 km'), findsOneWidget);
      expect(find.text('1. Marienplatz'), findsOneWidget);
      expect(find.text('Jede Geschichte geht am Ort auf.'), findsOneWidget);
      expect(find.textContaining('starten'), findsNothing);
    });

    testWidgets('lässt die Halte nicht antippen', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        location: const DiscoverTourRoute(id: 'old-town').location,
      );
      final SemanticsHandle semantics = tester.ensureSemantics();

      await tap(tester, find.text('1. Marienplatz'));

      expect(path(container), '/map/tour/old-town');
      expect(
        tester.getSemantics(find.text('1. Marienplatz')),
        isNot(isSemantics(isButton: true)),
      );
      semantics.dispose();
    });

    testWidgets('steht auf Englisch Englisch da', (tester) async {
      await pumpApp(
        tester,
        language: AppLanguage.en,
        location: const DiscoverTourRoute(id: 'old-town').location,
      );

      expect(find.text('Around the old town'), findsOneWidget);
      expect(find.text('2.4 km'), findsOneWidget);
      expect(find.text('Each story opens on the spot.'), findsOneWidget);
      expect(find.text('Duration'), findsOneWidget);
    });

    testWidgets('führt über „Weiter“ weiter und mit dem Knopf zurück', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      await tap(tester, tile(DiscoverRowKind.tours, 'old-town'));

      await tap(
        tester,
        find.descendant(
          of: find.byKey(const Key('discover-section-next')),
          matching: find.byKey(const Key('discover-entry-history')),
        ),
      );
      expect(path(container), '/map/topic/history');

      await tap(tester, find.text('‹ Zurück'));
      expect(path(container), '/map/tour/old-town');
      await tap(tester, find.text('‹ Zurück'));
      expect(path(container), '/map');
    });
  });

  group('Thema und Viertel', () {
    testWidgets('zeigen Touren vor Geschichten, die Anzahl stimmt', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: const DiscoverTopicRoute(id: 'beer').location,
      );

      expect(
        top(tester, 'discover-section-tours'),
        lessThan(top(tester, 'discover-section-stories')),
      );
      expect(
        top(tester, 'discover-section-stories'),
        lessThan(top(tester, 'discover-section-next')),
      );
      expect(find.text('Touren zum Thema'), findsOneWidget);
      expect(find.textContaining('Podcast'), findsNothing);
    });

    testWidgets('lassen leere Abschnitte weg', (tester) async {
      await pumpApp(
        tester,
        location: const DiscoverDistrictRoute(id: 'giesing').location,
      );

      expect(find.byKey(const Key('discover-section-tours')), findsNothing);
      expect(find.text('Touren im Viertel'), findsNothing);
      expect(find.byKey(const Key('discover-section-stories')), findsOneWidget);
    });

    testWidgets('Viertel heißen auf der Seite „Touren im Viertel“', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: const DiscoverDistrictRoute(id: 'haidhausen').location,
      );

      expect(find.byType(DiscoverTopicPage), findsOneWidget);
      expect(find.text('Touren im Viertel'), findsOneWidget);
    });
  });

  group('Zustände', () {
    for (final (String, String) route in <(String, String)>[
      ('Tour', '/map/tour/nix'),
      ('Thema', '/map/topic/nix'),
      ('Viertel', '/map/district/nix'),
    ]) {
      testWidgets('unbekannte Kennung: ${route.$1}', (tester) async {
        await pumpApp(tester, location: route.$2);

        expect(find.text('Diese Seite gibt es nicht mehr.'), findsOneWidget);
        expect(find.text('‹ Zurück'), findsOneWidget);
      });
    }

    testWidgets('Fehler, dann „Nochmal“', (tester) async {
      final _Flaky repository = _Flaky();
      await pumpApp(
        tester,
        repository: repository,
        location: const DiscoverTourRoute(id: 'river').location,
      );
      expect(find.text('Die Seite ließ sich nicht laden.'), findsOneWidget);

      await tap(tester, find.text('Noch einmal versuchen'));

      expect(find.text('Entlang der Isar'), findsOneWidget);
    });

    testWidgets('zeigt beim Laden ein Zeichen', (tester) async {
      final _Slow repository = _Slow();
      await pumpApp(tester, repository: repository);
      final Finder river = tile(DiscoverRowKind.tours, 'river');
      await tester.ensureVisible(river);
      await tester.pumpAndSettle();

      await tester.tap(river);
      // Der Kreis dreht sich endlos, also kein `pumpAndSettle`.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('‹ Zurück'), findsOneWidget);

      repository.tour.complete(null);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Diese Seite gibt es nicht mehr.'), findsOneWidget);
    });
  });

  group('zurück mit Wischen', () {
    testWidgets(
      'vom linken Rand auf iOS',
      (tester) async {
        final ProviderContainer container = await pumpApp(
          tester,
          size: const Size(390, 844),
        );
        await tap(tester, tile(DiscoverRowKind.themes, 'beer'));

        await tester.dragFrom(const Offset(5, 400), const Offset(350, 0));
        await tester.pumpAndSettle();

        expect(path(container), '/map');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'mit der Zurück-Geste auf Android',
      (tester) async {
        final ProviderContainer container = await pumpApp(tester);
        await tap(tester, tile(DiscoverRowKind.themes, 'beer'));

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(path(container), '/map');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });

  group('Zurück führt ins Blatt', () {
    final Finder surface = find.byKey(DiscoverSheet.surfaceKey);

    ScrollPosition list(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(DiscoverSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    for (final (String, DiscoverRowKind, String, Type) from
        in <(String, DiscoverRowKind, String, Type)>[
          ('Tour', DiscoverRowKind.tours, 'river', DiscoverTourPage),
          ('Thema', DiscoverRowKind.themes, 'water', DiscoverTopicPage),
          ('Viertel', DiscoverRowKind.districts, 'giesing', DiscoverTopicPage),
        ]) {
      testWidgets('${from.$1}: in dieselbe Höhe und Rollstelle', (
        tester,
      ) async {
        final ProviderContainer container = await pumpApp(
          tester,
          size: const Size(390, 844),
        );
        final Finder start = tile(from.$2, from.$3);
        await tester.scrollUntilVisible(
          start,
          150,
          scrollable: find
              .descendant(
                of: find.byType(DiscoverSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        final double scrolled = list(tester).pixels;
        final double top = tester.getTopLeft(surface).dy;
        expect(scrolled, greaterThan(50));

        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(find.byType(from.$4), findsOneWidget);
        expect(surface, findsNothing);

        await tap(tester, find.text('‹ Zurück'));

        expect(path(container), '/map');
        expect(container.read(discoverSheetStageProvider), SheetStage.full);
        expect(tester.getTopLeft(surface).dy, top);
        expect(list(tester).pixels, scrolled);
        expect(start.hitTestable(), findsOneWidget);
      });
    }

    testWidgets('aus „mittel“ bleibt es mittel', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        size: const Size(390, 844),
        mix: 2,
        location: '/map',
      );
      final double top = tester.getTopLeft(surface).dy;
      expect(top, greaterThan(300));

      await tester.tap(find.byKey(DiscoverStage.cardKey('tour')));
      await tester.pumpAndSettle();
      expect(find.byType(DiscoverTourPage), findsOneWidget);
      await tap(tester, find.text('‹ Zurück'));

      expect(container.read(discoverSheetStageProvider), SheetStage.medium);
      expect(tester.getTopLeft(surface).dy, top);
    });
  });

  group('ohne den Schalter', () {
    for (final String location in <String>[
      const DiscoverStoryRoute(factId: 7).location,
      const DiscoverTourRoute(id: 'river').location,
      const DiscoverTopicRoute(id: 'beer').location,
      const DiscoverDistrictRoute(id: 'giesing').location,
    ]) {
      testWidgets('führt $location auf die Karte', (tester) async {
        final ProviderContainer container = await pumpApp(
          tester,
          on: <NewFeature>{},
          location: location,
        );

        expect(path(container), '/map');
        expect(find.byType(DiscoverTourPage), findsNothing);
        expect(find.byType(DiscoverTopicPage), findsNothing);
        expect(find.byType(FactPage), findsNothing);
        expect(branch(tester), 0);
      });
    }
  });

  group('der Beispielinhalt', () {
    test('hinter jedem Ziel steht eine Seite, Zahlen stimmen', () async {
      for (final String language in <String>['de', 'en']) {
        const SampleDiscoverRepository repository = SampleDiscoverRepository();
        final DiscoverContent content = await repository.load(
          citySlug: null,
          languageCode: language,
        );
        final List<DiscoverTarget> open = <DiscoverTarget>[
          for (final StageCard card in content.stage) ?card.target,
          for (final NewsItem item in content.news) ?item.target,
          for (final DiscoverRowKind kind in DiscoverRowKind.values)
            for (final DiscoverItem item in content.itemsOf(kind)) ?item.target,
        ];
        final Map<DiscoverTarget, int> storyCounts = <DiscoverTarget, int>{};
        final Set<DiscoverTarget> seen = <DiscoverTarget>{};
        while (open.isNotEmpty) {
          final DiscoverTarget target = open.removeLast();
          if (!seen.add(target)) {
            continue;
          }
          final List<DiscoverItem> next;
          switch (target) {
            case TourTarget(:final String id):
              final TourDetail? tour = await repository.loadTour(
                id,
                languageCode: language,
              );
              expect(tour, isNotNull, reason: id);
              next = tour!.next;
            case ThemeTarget(:final String id):
              final TopicDetail? topic = await repository.loadTopic(
                id,
                languageCode: language,
              );
              expect(topic, isNotNull, reason: id);
              storyCounts[target] = topic!.stories.length;
              open.addAll(<DiscoverTarget>[
                for (final DiscoverItem item in topic.tours) ?item.target,
              ]);
              next = topic.next;
            case DistrictTarget(:final String id):
              final TopicDetail? district = await repository.loadDistrict(
                id,
                languageCode: language,
              );
              expect(district, isNotNull, reason: id);
              storyCounts[target] = district!.stories.length;
              open.addAll(<DiscoverTarget>[
                for (final DiscoverItem item in district.tours) ?item.target,
              ]);
              next = district.next;
            case StoryTarget() ||
                CityTarget() ||
                DailyTarget() ||
                PlayTarget() ||
                BookTarget():
              continue;
          }
          final List<DiscoverItem> shown = pickNext(
            next,
            self: target,
            hasGames: false,
          );
          expect(shown.length, inInclusiveRange(2, 3), reason: '$target');
          open.addAll(<DiscoverTarget>[
            for (final DiscoverItem item in shown) item.target!,
          ]);
        }
        for (final DiscoverRowKind kind in <DiscoverRowKind>[
          DiscoverRowKind.resume,
          DiscoverRowKind.themes,
          DiscoverRowKind.districts,
        ]) {
          for (final DiscoverItem item in content.itemsOf(kind)) {
            expect(item.storyCount, storyCounts[item.target], reason: item.id);
          }
        }
        for (final StageCard card in content.stage) {
          if (card.kind == StageKind.theme) {
            expect(card.storyCount, storyCounts[card.target]);
          }
        }
      }
    });
  });

  group('schmal und große Schrift', () {
    for (final AppLanguage language in AppLanguage.values) {
      for (final String? location in <String?>[
        null,
        const DiscoverTourRoute(id: 'gardens').location,
        const DiscoverTopicRoute(id: 'history').location,
        const DiscoverDistrictRoute(id: 'schwabing').location,
      ]) {
        testWidgets('320 Pixel, Schrift 2, ${language.code}, '
            '${location ?? 'Blatt'}', (tester) async {
          await pumpApp(
            tester,
            language: language,
            size: const Size(320, 640),
            textScale: 2,
            location: location,
          );

          for (int i = 0; i < 14; i++) {
            _expectWholeWords(tester);
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -400),
            );
            await tester.pumpAndSettle();
          }

          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

/// Kein Text der Seite ist schmaler gesetzt als sein längstes Wort.
void _expectWholeWords(WidgetTester tester) {
  for (final Element element
      in find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(RichText),
          )
          .evaluate()) {
    final RenderParagraph text = element.renderObject! as RenderParagraph;
    expect(
      text.getMinIntrinsicWidth(double.infinity).floorToDouble(),
      lessThanOrEqualTo(text.size.width),
      reason: text.text.toPlainText(),
    );
  }
}

final class _Cities implements CityRepository {
  const _Cities();

  @override
  Future<List<City>> fetchCities() async => const <City>[
    City(
      id: CityId('r'),
      slug: 'regensburg',
      name: 'Regensburg',
      center: CityPoint(latitude: 49, longitude: 12.1),
    ),
  ];
}

final class _Fixed implements DiscoverRepository {
  const _Fixed({this.content, this.topic});

  final DiscoverContent? content;
  final TopicDetail? topic;

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async => content ?? DiscoverContent();

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async => null;

  @override
  Future<TopicDetail?> loadTopic(
    String id, {
    required String languageCode,
  }) async => topic;

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => null;
}

/// Die Tour scheitert einmal.
final class _Flaky implements DiscoverRepository {
  final SampleDiscoverRepository _inner = const SampleDiscoverRepository();
  bool _hasFailed = false;

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) => _inner.load(citySlug: citySlug, languageCode: languageCode);

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async {
    if (!_hasFailed) {
      _hasFailed = true;
      throw StateError('weg');
    }
    return _inner.loadTour(id, languageCode: languageCode);
  }

  @override
  Future<TopicDetail?> loadTopic(String id, {required String languageCode}) =>
      _inner.loadTopic(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) => _inner.loadDistrict(id, languageCode: languageCode);
}

/// Die Tour lädt, bis der Test sie freigibt.
final class _Slow implements DiscoverRepository {
  final SampleDiscoverRepository _inner = const SampleDiscoverRepository();
  final Completer<TourDetail?> tour = Completer<TourDetail?>();

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) => _inner.load(citySlug: citySlug, languageCode: languageCode);

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(String id, {required String languageCode}) =>
      tour.future;

  @override
  Future<TopicDetail?> loadTopic(String id, {required String languageCode}) =>
      _inner.loadTopic(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) => _inner.loadDistrict(id, languageCode: languageCode);
}
