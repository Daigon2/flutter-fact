import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/discover/discover_sheet_on_map.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_page.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import '../../support/fake_location.dart';
import '../../support/recording_map_host.dart';

/// Das Blatt „Entdecken“ über der Karte (P173, S3).
void main() {
  setUpAll(loadAppFonts);

  const double top = 47;
  const double bar = 83;

  late DateTime now;
  late InMemoryDiscoverMixStore store;
  late DiscoverRepository repository;
  late ProviderContainer container;

  /// Was auf der Ersatz-Kartenfläche ankam.
  late List<Offset> onMap;

  /// Jede gemeldete Stufe.
  late List<SheetStage> reported;

  setUp(() {
    now = DateTime(2026, 12, 29, 12);
    store = InMemoryDiscoverMixStore();
    repository = const SampleDiscoverRepository();
    onMap = <Offset>[];
    reported = <SheetStage>[];
  });

  List<Override> overrides(AppLanguage language) => <Override>[
    newFeaturesProvider.overrideWithValue(<NewFeature>{NewFeature.discover}),
    discoverRepositoryProvider.overrideWith((ref) => repository),
    discoverMixStoreProvider.overrideWithValue(store),
    discoverClockProvider.overrideWithValue(() => now),
    languagePreferenceStoreProvider.overrideWithValue(
      InMemoryLanguagePreferenceStore(language),
    ),
    allFactsProvider.overrideWith((ref) async => const <Fact>[]),
    collectedFactsStoreProvider.overrideWithValue(
      InMemoryCollectedFactsStore(),
    ),
  ];

  void setView(WidgetTester tester, Size size, {double textScale = 1}) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: top)
      ..viewPadding = const FakeViewPadding(top: top);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  /// Die echte Kartenseite mit einer Ersatzfläche, die Finger zählt.
  Future<void> pumpMap(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    AppLanguage language = AppLanguage.de,
    bool settles = true,
  }) async {
    setView(tester, size, textScale: textScale);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: <Override>[
          ...overrides(language),
          mapHostProvider.overrideWithValue(RecordingMapHost()),
          locationServiceProvider.overrideWithValue(
            StreamingFakeLocationService(),
          ),
          locationPermissionServiceProvider.overrideWithValue(
            FakeLocationPermissionService(),
          ),
          citiesProvider.overrideWith((ref) async => const <City>[]),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            extendBody: true,
            bottomNavigationBar: const SizedBox(height: bar),
            body: MapPage(
              mapSurface: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (PointerDownEvent event) =>
                    onMap.add(event.position),
              ),
              discoverSheet: const DiscoverSheetOnMap(),
            ),
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.byType(MapPage)))
      ..listen(
        discoverSheetStageProvider,
        (_, SheetStage next) => reported.add(next),
      );
    if (settles) {
      await tester.pumpAndSettle();
    }
  }

  final Finder surface = find.byKey(DiscoverSheet.surfaceKey);
  final Finder larger = find.byKey(DiscoverSheet.largerKey);
  final Finder smaller = find.byKey(DiscoverSheet.smallerKey);
  final Finder grip = find.byKey(DiscoverSheet.gripKey);
  final Finder pill = find.byKey(DiscoverSheet.pillKey);
  final Finder toMap = find.byKey(DiscoverSheet.toMapKey);

  double sheetTop(WidgetTester tester) => tester.getTopLeft(surface).dy;
  SheetStage stage() => container.read(discoverSheetStageProvider);

  double scrolled(WidgetTester tester, {Finder? inside}) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: inside ?? find.byType(DiscoverSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  Future<void> tap(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, SheetStage wanted) async {
    container.read(discoverSheetStageProvider.notifier).show(wanted);
    await tester.pumpAndSettle();
  }

  const double smallTop = 844 - bar - 60;
  const double mediumTop = 844 * 0.56;

  group('die drei Raststufen', () {
    testWidgets('startet mittel', (tester) async {
      await pumpMap(tester);

      expect(sheetTop(tester), moreOrLessEquals(mediumTop));
      expect(find.byType(DiscoverStage).hitTestable(), findsOneWidget);
      expect(reported, isEmpty);
    });

    testWidgets('jeder Knopf führt in die richtige', (tester) async {
      await pumpMap(tester);

      await tap(tester, larger);
      expect(sheetTop(tester), moreOrLessEquals(top));
      expect(stage(), SheetStage.full);

      await tap(tester, toMap);
      expect(sheetTop(tester), moreOrLessEquals(mediumTop));
      expect(stage(), SheetStage.medium);

      await tap(tester, smaller);
      expect(sheetTop(tester), moreOrLessEquals(smallTop));
      expect(stage(), SheetStage.small);

      await tap(tester, pill);
      expect(sheetTop(tester), moreOrLessEquals(mediumTop));
      expect(stage(), SheetStage.medium);
      expect(reported, <SheetStage>[
        SheetStage.full,
        SheetStage.medium,
        SheetStage.small,
        SheetStage.medium,
      ]);
    });

    testWidgets('der Griff wirkt wie größer, aus voll wie kleiner', (
      tester,
    ) async {
      await pumpMap(tester);

      await tap(tester, grip);
      expect(stage(), SheetStage.full);
      await tap(tester, grip);
      expect(stage(), SheetStage.medium);
    });

    testWidgets('fährt und springt nicht', (tester) async {
      await pumpMap(tester);

      await tester.tap(larger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(sheetTop(tester), inExclusiveRange(top, mediumTop));
      await tester.pumpAndSettle();
    });

    testWidgets('ohne Bewegung springt es', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await pumpMap(tester);

      await tester.tap(larger);
      await tester.pump();
      await tester.pump();

      expect(sheetTop(tester), moreOrLessEquals(top));
    });
  });

  group('Ziehen', () {
    for (final (String, Finder) from in <(String, Finder)>[
      ('am Griff', grip),
      ('am Inhalt', find.byKey(DiscoverContentView.cityKey)),
    ]) {
      testWidgets('${from.$1} rastet es ein und meldet erst dann', (
        tester,
      ) async {
        await pumpMap(tester);

        final TestGesture finger = await tester.startGesture(
          tester.getCenter(from.$2),
        );
        for (int i = 0; i < 20; i++) {
          await finger.moveBy(const Offset(0, -20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(reported, isEmpty);
        // Von oben durch „mittel“ hindurch bis kurz vor „klein“.
        for (int i = 0; i < 31; i++) {
          await finger.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(seconds: 1));
        expect(reported, isEmpty);
        await finger.up();
        await tester.pumpAndSettle();

        expect(sheetTop(tester), moreOrLessEquals(smallTop));
        expect(reported, <SheetStage>[SheetStage.small]);
      });
    }

    testWidgets('mitten in der Fahrt gegriffen, gilt der Finger', (
      tester,
    ) async {
      await pumpMap(tester);

      await tester.tap(larger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final TestGesture finger = await tester.startGesture(
        tester.getCenter(grip),
      );
      for (int i = 0; i < 40; i++) {
        await finger.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(sheetTop(tester), moreOrLessEquals(smallTop));
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();

      expect(stage(), SheetStage.small);
      expect(sheetTop(tester), moreOrLessEquals(smallTop));
    });

    testWidgets('an der Pille geht es auf', (tester) async {
      await pumpMap(tester);
      await show(tester, SheetStage.small);

      await tester.drag(pill, const Offset(0, -220));
      await tester.pumpAndSettle();

      expect(stage(), SheetStage.medium);
      expect(sheetTop(tester), moreOrLessEquals(mediumTop));
    });

    testWidgets('ein Tipp mitten im Einrasten verliert die Stufe nicht', (
      tester,
    ) async {
      await pumpMap(tester);

      await tester.fling(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -120),
        900,
      );
      await tester.pump(const Duration(milliseconds: 60));
      final TestGesture finger = await tester.startGesture(
        Offset(12, sheetTop(tester) + 200),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await finger.up();
      await tester.pumpAndSettle();

      final double wanted = switch (stage()) {
        SheetStage.small => smallTop,
        SheetStage.medium => mediumTop,
        SheetStage.full => top,
      };
      expect(sheetTop(tester), moreOrLessEquals(wanted));
    });

    testWidgets('am Griff geht es auch zu, wenn die Seite gerollt ist', (
      tester,
    ) async {
      await pumpMap(tester);
      await show(tester, SheetStage.full);
      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      final double before = scrolled(tester);
      expect(before, greaterThan(100));
      expect(stage(), SheetStage.full);

      await tester.drag(grip, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(stage(), SheetStage.medium);
      expect(scrolled(tester), before);
    });
  });

  group('Finger', () {
    testWidgets('auf dem Blatt erreichen die Karte nicht, daneben schon', (
      tester,
    ) async {
      await pumpMap(tester);

      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -60),
      );
      await tester.pumpAndSettle();
      await tester.drag(grip, const Offset(0, 40));
      await tester.pumpAndSettle();
      // Zwischen Griff und Knopf, ganz am Rand.
      await tester.tapAt(Offset(2, sheetTop(tester) + 30));
      await tester.pumpAndSettle();
      expect(onMap, isEmpty);

      final Offset beside = Offset(195, sheetTop(tester) - 20);
      await tester.tapAt(beside);
      expect(onMap, <Offset>[beside]);
    });

    testWidgets('neben der Pille gehören der Karte', (tester) async {
      await pumpMap(tester);
      await show(tester, SheetStage.small);
      // Danach ist der Kartennachweis links nur noch das kleine „i“.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      final Rect rect = tester.getRect(pill);
      expect(rect.bottom, lessThanOrEqualTo(844 - bar));

      final List<Offset> beside = <Offset>[
        Offset(rect.left - 6, rect.center.dy),
        Offset(rect.right + 6, rect.center.dy),
        Offset(rect.center.dx, rect.bottom + 5),
        Offset(rect.center.dx, rect.top - 5),
      ];
      for (final Offset point in beside) {
        await tester.tapAt(point);
      }
      expect(onMap, beside);

      await tap(tester, pill);
      expect(onMap, beside);
      expect(stage(), SheetStage.medium);
    });
  });

  group('kleine Bildschirme', () {
    for (final Size size in const <Size>[
      Size(320, 667),
      Size(320, 568),
      Size(667, 320),
      Size(844, 390),
      Size(1024, 1366),
    ]) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('${size.width.round()} mal ${size.height.round()}, '
            'Schrift 2, ${language.code}', (tester) async {
          await pumpMap(tester, size: size, textScale: 2, language: language);
          for (final SheetStage wanted in SheetStage.values.reversed) {
            await show(tester, wanted);
            expect(tester.takeException(), isNull, reason: wanted.name);
          }
          // Von klein nach ganz oben und zurück, nur mit Knöpfen.
          await tap(tester, pill);
          while (larger.evaluate().isNotEmpty) {
            expect(tester.getSize(larger).shortestSide, 48);
            expect(tester.getSize(smaller).shortestSide, 48);
            await tap(tester, larger);
          }
          expect(sheetTop(tester), moreOrLessEquals(top));
          expect(tester.getSize(grip).shortestSide, greaterThanOrEqualTo(48));
          expect(tester.getSize(toMap).shortestSide, greaterThanOrEqualTo(48));
          await tap(tester, toMap);
          if (smaller.evaluate().isNotEmpty) {
            await tap(tester, smaller);
          }
          expect(stage(), SheetStage.small);
          expect(tester.getSize(pill).shortestSide, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('nach dem Drehen steht dieselbe Stufe', (tester) async {
      await pumpMap(tester);
      await tap(tester, larger);
      await tap(tester, toMap);

      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      expect(sheetTop(tester), moreOrLessEquals(390 - 331));
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(sheetTop(tester), moreOrLessEquals(mediumTop));
      expect(stage(), SheetStage.medium);
      expect(tester.takeException(), isNull);
    });
  });

  for (final SheetStage wanted in SheetStage.values) {
    testWidgets('Nachladen ändert die Höhe nicht: ${wanted.name}', (
      tester,
    ) async {
      final _Slow slow = _Slow();
      repository = slow;
      await pumpMap(tester);
      await show(tester, wanted);
      final double before = sheetTop(tester);
      expect(find.byType(DiscoverStage), findsNothing);

      slow.gate.complete();
      await tester.pump();
      await tester.pump();
      expect(sheetTop(tester), before);
      await tester.pumpAndSettle();

      expect(find.byType(DiscoverStage), findsOneWidget);
      expect(sheetTop(tester), before);
      expect(stage(), wanted);
    });
  }

  group('Vorleser', () {
    for (final SheetStage wanted in SheetStage.values) {
      testWidgets('Tippflächen, Namen und Kontrast: ${wanted.name}', (
        tester,
      ) async {
        await pumpMap(tester);
        await show(tester, wanted);

        await expectMeetsGuidelines(tester);
      });
    }

    testWidgets('erreichen jede Stufe per Knopf', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpMap(tester);

      Future<void> press(String label) async {
        final SemanticsFinder button = find.semantics.byLabel(label);
        expect(button, findsOne, reason: label);
        tester.semantics.tap(button);
        await tester.pumpAndSettle();
      }

      await press('Entdecken größer machen');
      expect(stage(), SheetStage.full);
      await press('Zurück zur Karte');
      expect(stage(), SheetStage.medium);
      await press('Entdecken kleiner machen');
      expect(stage(), SheetStage.small);
      // Vom Inhalt ist nichts mehr da, auch nicht für die Ohren.
      expect(find.semantics.byLabel('Stadt wählen'), findsNothing);
      await press('Entdecken');
      expect(stage(), SheetStage.medium);
      expect(find.semantics.byLabel('Stadt wählen'), findsOne);
      semantics.dispose();
    });

    testWidgets('hören bei voll nichts von der Karte darunter', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpMap(tester);
      final SemanticsFinder city = find.semantics.byLabel('Unterwegs');
      expect(city, findsOne);

      await tap(tester, larger);

      expect(city, findsNothing);
      semantics.dispose();
    });
  });

  group('in der App', () {
    Future<void> pumpApp(WidgetTester tester) async {
      setView(tester, const Size(390, 844));
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: <Override>[
            ...overrides(AppLanguage.de),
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
      container = ProviderScope.containerOf(
        tester.element(find.byType(FactApp)),
      );
    }

    Future<void> openTab(WidgetTester tester, String label) => tap(
      tester,
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text(label),
      ),
    );

    // Ein Tipp auf den Reiter stellt mittel ein (S6), Zurück nicht.
    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('Stufe und Rollposition bleiben nach einem Reiterwechsel', (
      tester,
    ) async {
      await pumpApp(tester);
      await tap(tester, larger);
      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      final double before = scrolled(tester);
      expect(before, greaterThan(100));

      await openTab(tester, 'Profil');
      expect(surface, findsNothing);
      await back(tester);

      expect(stage(), SheetStage.full);
      expect(sheetTop(tester), moreOrLessEquals(top));
      expect(scrolled(tester), before);
    });

    testWidgets('verdeckt gestellt, steht es beim Wiedersehen richtig', (
      tester,
    ) async {
      await pumpApp(tester);
      await openTab(tester, 'Profil');
      await show(tester, SheetStage.small);
      await back(tester);

      expect(pill.hitTestable(), findsOneWidget);
      expect(stage(), SheetStage.small);
      final double barTop = tester.getTopLeft(find.byType(FloatingTabBar)).dy;
      expect(sheetTop(tester), moreOrLessEquals(barTop - 60));
    });

    testWidgets('eine Tour aus dem Blatt führt zurück ins Blatt', (
      tester,
    ) async {
      await pumpApp(tester);
      await tap(tester, larger);
      final Finder river = find.descendant(
        of: find.byKey(DiscoverRow.rowKey(DiscoverRowKind.tours)),
        matching: find.byKey(DiscoverRow.tileKey('river')),
      );
      await tester.dragUntilVisible(
        river,
        find.byType(ListView).first,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
      await tap(tester, river);
      expect(find.byType(DiscoverTourPage), findsOneWidget);

      await tap(tester, find.text('‹ Zurück'));

      expect(find.byType(MapPage), findsOneWidget);
      expect(stage(), SheetStage.full);
      expect(sheetTop(tester), moreOrLessEquals(top));
    });

    group('Neumischen', () {
      testWidgets('vom Blatt in den Reiter ist keine Pause', (tester) async {
        await pumpApp(tester);
        expect(store.read(), DiscoverMix(number: 0, seenAt: now));
        // Lange auf dem Blatt gewesen.
        now = now.add(const Duration(hours: 1));

        await openTab(tester, 'Entdecken');
        expect(find.byType(DiscoverPage), findsOneWidget);
        expect(store.read()!.number, 0);
        now = now.add(const Duration(hours: 1));
        await openTab(tester, 'Karte');

        expect(store.read()!.number, 0);
      });

      testWidgets('nach einer Pause mischt genau ein Besuch', (tester) async {
        await pumpApp(tester);
        // Beide stehen im Baum.
        await openTab(tester, 'Entdecken');
        await openTab(tester, 'Profil');
        now = now.add(const Duration(minutes: 31));

        await openTab(tester, 'Karte');
        expect(store.read()!.number, 1);
        await openTab(tester, 'Entdecken');
        expect(store.read()!.number, 1);
      });

      testWidgets('klein zählt als nicht zu sehen', (tester) async {
        await pumpApp(tester);
        await tap(tester, smaller);
        now = now.add(const Duration(minutes: 31));

        await tap(tester, pill);

        expect(store.read()!.number, 1);
      });

      testWidgets('auch der erste Aufbau des Blatts zählt', (tester) async {
        tester.platformDispatcher.defaultRouteNameTestValue = '/discover';
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        await pumpApp(tester);
        expect(find.byType(MapPage, skipOffstage: false), findsNothing);
        await openTab(tester, 'Profil');
        now = now.add(const Duration(minutes: 31));

        await openTab(tester, 'Karte');

        expect(store.read()!.number, 1);
      });
    });
  });
}

/// Antwortet erst, wenn der Test es sagt.
class _Slow implements DiscoverRepository {
  final Completer<void> gate = Completer<void>();

  static const DiscoverRepository _sample = SampleDiscoverRepository();

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async {
    await gate.future;
    return _sample.load(citySlug: citySlug, languageCode: languageCode);
  }

  @override
  Future<List<DiscoverItem>> loadStoryNext({required String languageCode}) =>
      _sample.loadStoryNext(languageCode: languageCode);

  @override
  Future<TourDetail?> loadTour(String id, {required String languageCode}) =>
      _sample.loadTour(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadTopic(String id, {required String languageCode}) =>
      _sample.loadTopic(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) => _sample.loadDistrict(id, languageCode: languageCode);
}
