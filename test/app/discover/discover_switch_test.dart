import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/restored_pages.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/key_value_discover_mix_store.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_news_line.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';
import '../../support/fake_notifiers.dart';

/// Der Schalter `discover` (E20, E22): „Entdecken“ als Blatt auf der Karte, ohne
/// eigenen Reiter. Ab Werk aus, dann ist alles wie vorher.
void main() {
  setUpAll(loadAppFonts);

  late DateTime now;
  late InMemoryDiscoverMixStore store;

  setUp(() {
    now = DateTime(2026, 12, 27, 12);
    store = InMemoryDiscoverMixStore();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Set<NewFeature> on = const <NewFeature>{NewFeature.discover},
    DiscoverRepository repository = const SampleDiscoverRepository(),
    Size size = const Size(390, 2400),
    AppLanguage language = AppLanguage.de,
    double textScale = 1,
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
          discoverMixStoreProvider.overrideWithValue(store),
          discoverClockProvider.overrideWithValue(() => now),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(FactApp)));
  }

  Finder tabLabel(String text) => find.descendant(
    of: find.byType(FloatingTabBar),
    matching: find.text(text),
  );

  Future<void> openDiscover(WidgetTester tester) async {
    ProviderScope.containerOf(
      tester.element(find.byType(FactApp)),
    ).read(discoverSheetStageProvider.notifier).show(SheetStage.full);
    await tester.pumpAndSettle();
  }

  int branch(WidgetTester tester) => tester
      .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
      .currentIndex;

  List<double> columnsOf(WidgetTester tester, List<String> labels) => <double>[
    for (final String label in labels) tester.getCenter(tabLabel(label)).dx,
  ];

  group('ohne den Schalter', () {
    testWidgets('ist die Leiste wie vorher', (tester) async {
      await pumpApp(tester, on: <NewFeature>{});

      expect(tabLabel('Entdecken'), findsNothing);
      expect(find.text('Entdecken'), findsNothing);
      expect(find.byType(DiscoverSheet, skipOffstage: false), findsNothing);
      final List<double> columns = columnsOf(tester, <String>[
        'Karte',
        'Reisebuch',
        'Profil',
      ]);
      expect(columns, orderedEquals(<double>[...columns]..sort()));
      expect(branch(tester), 0);
    });

    testWidgets('führt /discover auf die Karte', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        on: <NewFeature>{},
      );
      final GoRouter router = container.read(appRouterProvider)
        ..go('/discover');
      await tester.pumpAndSettle();

      expect(
        router.routerDelegate.currentConfiguration.uri.toString(),
        const MapRoute().location,
      );
      expect(find.byType(DiscoverContentView), findsNothing);
      expect(store.read(), isNull);
    });
  });

  group('mit dem Schalter', () {
    for (final (AppLanguage, Set<NewFeature>, List<String>) bar
        in <(AppLanguage, Set<NewFeature>, List<String>)>[
          (
            AppLanguage.de,
            <NewFeature>{NewFeature.discover, NewFeature.play},
            <String>['Karte', 'Reisebuch', 'Spielen', 'Profil'],
          ),
          (
            AppLanguage.en,
            <NewFeature>{NewFeature.discover, NewFeature.play},
            <String>['Map', 'Travel book', 'Play', 'Profile'],
          ),
          (
            AppLanguage.de,
            <NewFeature>{NewFeature.discover},
            <String>['Karte', 'Reisebuch', 'Profil'],
          ),
        ]) {
      testWidgets('${bar.$3.length} Reiter, keiner heißt Entdecken: '
          '${bar.$1.code}', (tester) async {
        await pumpApp(tester, language: bar.$1, on: bar.$2);

        expect(<String>[
          for (final Element label
              in find
                  .descendant(
                    of: find.byType(FloatingTabBar),
                    matching: find.byType(Text),
                  )
                  .evaluate())
            (label.widget as Text).data!,
        ], bar.$3);
        final List<double> columns = columnsOf(tester, bar.$3);
        expect(columns, orderedEquals(<double>[...columns]..sort()));
        expect(branch(tester), 0);
        expect(
          tester.getCenter(find.byKey(FloatingTabBar.lensKey)).dx,
          moreOrLessEquals(columns.first, epsilon: 0.5),
        );
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      for (final double scale in <double>[1, 1.3, 2]) {
        testWidgets('passen mit „Spielen“ vier Reiter auf 320 Pixel, '
            '${language.code}, Schrift $scale', (tester) async {
          await pumpApp(
            tester,
            language: language,
            size: const Size(320, 640),
            textScale: scale,
            on: <NewFeature>{NewFeature.discover, NewFeature.play},
          );

          final Iterable<Element> labels = find
              .descendant(
                of: find.byType(FloatingTabBar),
                matching: find.byType(RichText),
              )
              .evaluate();
          expect(labels, hasLength(4));
          for (final Element element in labels) {
            final RenderParagraph text =
                element.renderObject! as RenderParagraph;
            expect(
              text.getMinIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(text.size.width),
              reason: text.text.toPlainText(),
            );
          }
        });
      }
    }

    testWidgets('zeigt die Seite Bühne und Reihen in ihrer Reihenfolge', (
      tester,
    ) async {
      await pumpApp(tester);
      await openDiscover(tester);

      expect(find.byType(DiscoverStage), findsOneWidget);
      expect(find.text('Stadt wählen'), findsOneWidget);
      final List<double> tops = <double>[
        for (final DiscoverRowKind kind in <DiscoverRowKind>[
          DiscoverRowKind.resume,
          DiscoverRowKind.themes,
          DiscoverRowKind.districts,
          DiscoverRowKind.tours,
          DiscoverRowKind.reading,
          DiscoverRowKind.cities,
        ])
          tester.getTopLeft(find.byKey(DiscoverRow.rowKey(kind))).dy,
      ];
      expect(tops, orderedEquals(<double>[...tops]..sort()));
      // Ohne „Spielen“ weder die Reihe noch die Rallye-Einladung.
      expect(
        find.byKey(DiscoverRow.rowKey(DiscoverRowKind.games)),
        findsNothing,
      );
      expect(find.text('EINLADUNG ZUR RALLYE'), findsNothing);
      expect(find.text('NEU FÜR DICH'), findsOneWidget);
    });

    testWidgets('mit „Spielen“ kommen Rätsel und die Einladung dazu', (
      tester,
    ) async {
      await pumpApp(
        tester,
        on: <NewFeature>{
          NewFeature.discover,
          NewFeature.play,
          NewFeature.rally,
        },
      );
      await openDiscover(tester);

      expect(
        find.byKey(DiscoverRow.rowKey(DiscoverRowKind.games)),
        findsOneWidget,
      );
      expect(find.byType(DiscoverNewsLine), findsOneWidget);
      expect(find.text('EINLADUNG ZUR RALLYE'), findsOneWidget);
    });

    testWidgets('hat die Bühne höchstens fünf Karten', (tester) async {
      await pumpApp(
        tester,
        repository: _FixedRepository(
          DiscoverContent(
            stage: <StageCard>[
              for (int i = 0; i < 9; i++)
                StageCard(
                  id: '$i',
                  kind: StageKind.values[i % StageKind.values.length],
                  title: 'Karte $i',
                ),
            ],
          ),
        ),
      );
      await openDiscover(tester);

      expect(find.bySemanticsLabel('Karte 1 von 5'), findsOneWidget);
      // Ohne Anlass gibt es keine Zeile.
      expect(find.byType(DiscoverNewsLine), findsNothing);
    });

    testWidgets('führt die Geschichte des Tages auf /daily', (tester) async {
      await pumpApp(tester);
      await openDiscover(tester);

      await tester.tap(find.byKey(DiscoverStage.cardKey('story')));
      await tester.pumpAndSettle();

      expect(find.byType(DailyPage), findsOneWidget);
    });

    testWidgets('führt auch die Ratefrage auf /daily, die Tour auf ihre '
        'Seite', (tester) async {
      // Mischung 2: die Tour steht vorn.
      store = InMemoryDiscoverMixStore(DiscoverMix(number: 2, seenAt: now));
      await pumpApp(tester);
      await openDiscover(tester);

      await tester.tap(find.byKey(DiscoverStage.cardKey('tour')));
      await tester.pumpAndSettle();
      expect(find.byType(DailyPage), findsNothing);
      expect(find.byType(DiscoverTourPage), findsOneWidget);

      store = InMemoryDiscoverMixStore();
      await tester.pumpWidget(const SizedBox.shrink());
      store = InMemoryDiscoverMixStore(DiscoverMix(number: 1, seenAt: now));
      await pumpApp(tester);
      await openDiscover(tester);
      await tester.tap(find.byKey(DiscoverStage.cardKey('quiz')));
      await tester.pumpAndSettle();
      expect(find.byType(DailyPage), findsOneWidget);
    });

    testWidgets('lässt sich ab sechs Touren nach Dauer wählen', (tester) async {
      await pumpApp(tester);
      await openDiscover(tester);
      expect(find.text('Rund um die Altstadt'), findsWidgets);
      expect(find.text('Ein langer Nachmittag'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Über 2 Std.'));
      await tester.pumpAndSettle();

      expect(find.text('Ein langer Nachmittag'), findsOneWidget);
      expect(find.text('Entlang der Isar'), findsNothing);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('stehen die Stufen ab 360 Pixel in einer Zeile, '
          '${language.code}', (tester) async {
        await pumpApp(tester, size: const Size(360, 2400), language: language);
        await openDiscover(tester);

        final Finder chips = find.byType(ChoiceChip);
        expect(chips, findsNWidgets(4));
        final Set<double> lines = <double>{
          for (int i = 0; i < 4; i++) tester.getCenter(chips.at(i)).dy,
        };
        expect(lines, hasLength(1));
        for (int i = 0; i < 4; i++) {
          expect(tester.getSize(chips.at(i)).height, greaterThanOrEqualTo(44));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('hat bei fünf Touren keine Wahl', (tester) async {
      await pumpApp(
        tester,
        repository: _FixedRepository(
          DiscoverContent(
            rows: <DiscoverRowKind, List<DiscoverItem>>{
              DiscoverRowKind.tours: <DiscoverItem>[
                for (int i = 0; i < 5; i++)
                  DiscoverItem(id: '$i', title: 'Tour $i', minutes: 40 * i),
              ],
            },
          ),
        ),
      );
      await openDiscover(tester);

      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('steht auf Englisch Englisch da', (tester) async {
      await pumpApp(tester, language: AppLanguage.en);
      await openDiscover(tester);

      expect(find.text('Choose a city'), findsOneWidget);
      expect(find.text('Topics'), findsOneWidget);
      expect(find.text('How Munich began'), findsWidgets);
    });

    testWidgets('öffnet der Stadtname die Stadtwahl', (tester) async {
      await pumpApp(tester);
      await openDiscover(tester);

      await tester.tap(find.byKey(DiscoverContentView.cityKey));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
    });

    Future<void> leaveAndReturn(WidgetTester tester, Duration away) async {
      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(away);
      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('mischt nach 30 Minuten im Hintergrund neu, vorher nicht', (
      tester,
    ) async {
      await pumpApp(tester);
      await openDiscover(tester);
      expect(store.read()!.number, 0);
      // Lange auf der Seite gewesen: die Pause beginnt erst beim Verlassen.
      now = now.add(const Duration(hours: 1));

      await leaveAndReturn(tester, const Duration(minutes: 5));
      expect(store.read()!.number, 0);
      expect(find.byKey(DiscoverStage.cardKey('story')), findsOneWidget);

      await leaveAndReturn(tester, const Duration(minutes: 30));
      expect(store.read()!.number, 1);
      // Vorn steht jetzt die nächste Art.
      expect(
        tester.getTopLeft(find.byKey(DiscoverStage.cardKey('quiz'))).dx,
        lessThan(30),
      );
    });

    testWidgets('zählt ein anderer Reiter als Pause', (tester) async {
      await pumpApp(tester);
      await openDiscover(tester);

      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();
      now = now.add(const Duration(minutes: 31));
      expect(store.read()!.number, 0);
      await tester.tap(tabLabel('Karte'));
      await tester.pumpAndSettle();

      expect(store.read()!.number, 1);
    });

    testWidgets('mischt die Vorlese-Aktion von Hand neu', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, size: const Size(390, 844));

      tester.semantics.customAction(
        find.semantics.byLabel('Stadt wählen'),
        const CustomSemanticsAction(label: 'Neu mischen'),
      );
      await tester.pumpAndSettle();

      expect(store.read()!.number, 1);
      semantics.dispose();
    });

    testWidgets('passt auf ein schmales Gerät mit großer Schrift', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        on: <NewFeature>{NewFeature.discover, NewFeature.play},
      );
      await openDiscover(tester);

      for (int i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -400));
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(DiscoverRow.rowKey(DiscoverRowKind.cities)),
        findsOneWidget,
      );
    });
  });

  test('nach dem Abräumen gehen Karte und Geschichte auf, sonst nichts', () {
    expect(isRestoredPage(const MapRoute().location), isTrue);
    // Wer mitten im Lesen war, liest weiter, wie bei `/map/fact/1`.
    expect(
      isRestoredPage(const DiscoverStoryRoute(factId: 1).location),
      isTrue,
    );
    for (final String location in <String>[
      const DiscoverTourRoute(id: 'river').location,
      const DiscoverTopicRoute(id: 'beer').location,
      const DiscoverDistrictRoute(id: 'giesing').location,
    ]) {
      expect(isRestoredPage(location), isFalse, reason: location);
    }
  });

  test('der Beispielinhalt kommt nur mit dem Schalter', () async {
    for (final bool isOn in <bool>[false, true]) {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          ...productionOverrides(
            preferences: InMemoryKeyValueStore(),
            passwordResetLinks: PasswordResetLinkInbox(),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (isOn) NewFeature.discover,
          }),
        ],
      );
      addTearDown(container.dispose);

      final DiscoverContent content = await container
          .read(discoverRepositoryProvider)
          .load(citySlug: null, languageCode: 'de');

      expect(content.isEmpty, !isOn);
      expect(
        container.read(discoverMixStoreProvider),
        isA<KeyValueDiscoverMixStore>(),
      );
    }
  });

  test('die Mischung übersteht den Gerätespeicher', () async {
    final InMemoryKeyValueStore preferences = InMemoryKeyValueStore();
    final KeyValueDiscoverMixStore mixStore = KeyValueDiscoverMixStore(
      preferences,
    );
    expect(mixStore.read(), isNull);

    await mixStore.write(DiscoverMix(number: 4, seenAt: now));
    expect(mixStore.read(), DiscoverMix(number: 4, seenAt: now));

    await preferences.writeString(
      KeyValueDiscoverMixStore.storageKey,
      'kaputt',
    );
    expect(mixStore.read(), isNull);
  });
}

final class _FixedRepository implements DiscoverRepository {
  const _FixedRepository(this.content);

  final DiscoverContent content;

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async => content;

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
  }) async => null;

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => null;
}
