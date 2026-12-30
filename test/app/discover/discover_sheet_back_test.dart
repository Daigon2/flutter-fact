import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';

/// Zurück und der Reiter „Karte“ am Blatt „Entdecken“ (P173, S6).
void main() {
  setUpAll(loadAppFonts);

  final Finder surface = find.byKey(DiscoverSheet.surfaceKey);
  final Finder grip = find.byKey(DiscoverSheet.gripKey);
  final Finder city = find.byKey(DiscoverContentView.cityKey);

  final NotifierProvider<_Flag, bool> flag = NotifierProvider<_Flag, bool>(
    _Flag.new,
  );

  late ProviderContainer container;
  final List<String> platformCalls = <String>[];

  setUp(() {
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

  Future<void> pumpApp(
    WidgetTester tester, {
    bool isOn = true,
    AppLanguage language = AppLanguage.de,
    List<Override> more = const <Override>[],
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final DateTime now = DateTime(2026, 12, 30, 12);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: <Override>[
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
          ...more,
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(tester.element(find.byType(FactApp)));
  }

  SheetStage stage() => container.read(discoverSheetStageProvider);

  int branch(WidgetTester tester) => tester
      .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
      .currentIndex;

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

  Future<void> show(WidgetTester tester, SheetStage wanted) async {
    container.read(discoverSheetStageProvider.notifier).show(wanted);
    await tester.pumpAndSettle();
  }

  Future<void> scrollDown(WidgetTester tester) async {
    await tester.drag(city, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scrolled(tester), greaterThan(100));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Finder tab(String label) => find.descendant(
    of: find.byType(FloatingTabBar),
    matching: find.text(label),
  );

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(tab(label));
    await tester.pumpAndSettle();
  }

  group('Zurück, Android', () {
    for (final SheetStage before in <SheetStage>[
      SheetStage.small,
      SheetStage.medium,
    ]) {
      testWidgets('aus voll bleibt in der App und führt auf ${before.name}', (
        tester,
      ) async {
        await pumpApp(tester);
        await show(tester, before);
        final double top = sheetTop(tester);
        await show(tester, SheetStage.full);

        await back(tester);

        expect(leftTheApp(), isFalse);
        expect(branch(tester), ShellTab.map.index);
        expect(stage(), before);
        expect(sheetTop(tester), moreOrLessEquals(top));

        await back(tester);
        expect(leftTheApp(), isTrue);
        expect(stage(), before);
      });
    }

    testWidgets('aus einem anderen Reiter: erst die Karte mit vollem Blatt, '
        'dann die Höhe davor', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      await openTab(tester, 'Profil');

      await back(tester);
      expect(branch(tester), ShellTab.map.index);
      expect(stage(), SheetStage.full);

      await back(tester);
      expect(stage(), SheetStage.medium);
      expect(leftTheApp(), isFalse);
    });

    testWidgets('ist das Blatt ausgeblendet, greift es nicht', (tester) async {
      await pumpApp(
        tester,
        more: <Override>[
          huntRunningProvider.overrideWith((ref) => ref.watch(flag)),
        ],
      );
      await show(tester, SheetStage.full);
      container.read(flag.notifier).set(true);
      await tester.pumpAndSettle();
      expect(surface, findsNothing);

      await back(tester);

      expect(leftTheApp(), isTrue);
      expect(stage(), SheetStage.full);
    });

    testWidgets('ein Dialog über dem Blatt geht zuerst zu', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(MapPage)),
          builder: (_) => const Text('DIALOG'),
        ),
      );
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.text('DIALOG'), findsNothing);
      expect(stage(), SheetStage.full);

      await back(tester);
      expect(stage(), SheetStage.medium);
      expect(leftTheApp(), isFalse);
    });

    for (final (String, Finder) from in <(String, Finder)>[
      ('am Griff', grip),
      ('am Inhalt', city),
    ]) {
      testWidgets('während des Ziehens ${from.$1} ruht es danach auf einer '
          'Stufe', (tester) async {
        await pumpApp(tester);
        final double medium = sheetTop(tester);
        await show(tester, SheetStage.full);
        final TestGesture finger = await tester.startGesture(
          tester.getCenter(from.$2),
        );
        for (int i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 100));
        await finger.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
        await finger.up();
        await tester.pumpAndSettle();

        expect(leftTheApp(), isFalse);
        expect(stage(), SheetStage.medium);
        expect(sheetTop(tester), moreOrLessEquals(medium));
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Esc führt aus voll auf die Höhe davor, sonst tut es nichts', (
    tester,
  ) async {
    await pumpApp(tester);
    await show(tester, SheetStage.full);

    for (int i = 0; i < 2; i++) {
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isTrue);
      await tester.pumpAndSettle();
      expect(stage(), SheetStage.medium);
      expect(leftTheApp(), isFalse);
    }
  });

  group('Wischen vom linken Rand', () {
    const TargetPlatformVariant ios = TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
    });

    Future<void> swipe(WidgetTester tester, double y) async {
      await tester.flingFrom(Offset(5, y), const Offset(200, 0), 1000);
      await tester.pumpAndSettle();
    }

    testWidgets('schließt auf iOS das volle Blatt', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);

      await swipe(tester, 700);

      expect(stage(), SheetStage.medium);
      expect(leftTheApp(), isFalse);
    }, variant: ios);

    testWidgets('gilt auch über der Bühne', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);

      await swipe(tester, tester.getCenter(find.byType(DiscoverStage)).dy);

      expect(stage(), SheetStage.medium);
    }, variant: ios);

    testWidgets('senkrecht rollt am Rand weiter der Inhalt', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);

      await tester.dragFrom(const Offset(5, 500), const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(scrolled(tester), greaterThan(100));
      expect(stage(), SheetStage.full);
    }, variant: ios);

    testWidgets('unterhalb von voll und ausgeblendet passiert nichts', (
      tester,
    ) async {
      await pumpApp(
        tester,
        more: <Override>[
          huntRunningProvider.overrideWith((ref) => ref.watch(flag)),
        ],
      );
      for (final SheetStage wanted in <SheetStage>[
        SheetStage.small,
        SheetStage.medium,
      ]) {
        await show(tester, wanted);
        await swipe(tester, 700);
        expect(stage(), wanted);
      }

      await show(tester, SheetStage.full);
      container.read(flag.notifier).set(true);
      await tester.pumpAndSettle();
      await swipe(tester, 400);
      expect(stage(), SheetStage.full);
    }, variant: ios);

    testWidgets('Android hat dafür die Geste des Systems', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);

      await swipe(tester, 700);

      expect(stage(), SheetStage.full);
    });
  });

  group('ein Tipp auf den Reiter „Karte“', () {
    for (final SheetStage before in SheetStage.values) {
      testWidgets('zeigt es halb offen, aus ${before.name}', (tester) async {
        await pumpApp(tester);
        final double medium = sheetTop(tester);
        await show(tester, SheetStage.full);
        await scrollDown(tester);
        await show(tester, before);
        expect(scrolled(tester), greaterThan(100));

        await openTab(tester, 'Karte');

        expect(stage(), SheetStage.medium);
        expect(sheetTop(tester), moreOrLessEquals(medium));
        expect(scrolled(tester), 0);
        expect(find.byType(DiscoverStage).hitTestable(), findsOneWidget);
      });
    }

    testWidgets('auch aus einem anderen Reiter', (tester) async {
      await pumpApp(tester);
      final double medium = sheetTop(tester);
      await show(tester, SheetStage.full);
      await scrollDown(tester);
      await openTab(tester, 'Profil');

      await openTab(tester, 'Karte');

      expect(stage(), SheetStage.medium);
      expect(sheetTop(tester), moreOrLessEquals(medium));
      expect(scrolled(tester), 0);
    });

    testWidgets('gilt auch, solange es noch nach oben schwingt', (
      tester,
    ) async {
      await pumpApp(tester);
      final double medium = sheetTop(tester);
      await tester.fling(city, const Offset(0, -120), 900);
      await tester.pump(const Duration(milliseconds: 60));
      expect(sheetTop(tester), lessThan(medium));

      await openTab(tester, 'Karte');

      expect(stage(), SheetStage.medium);
      expect(sheetTop(tester), moreOrLessEquals(medium));
    });

    testWidgets('ohne Bewegung ist es sofort da', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await pumpApp(tester);
      final double medium = sheetTop(tester);
      await show(tester, SheetStage.full);
      await scrollDown(tester);

      await tester.tap(tab('Karte'));
      await tester.pump();
      await tester.pump();

      expect(sheetTop(tester), moreOrLessEquals(medium));
      expect(scrolled(tester), 0);
      await tester.pumpAndSettle();
    });

    testWidgets('während einer Tour bleibt es klein', (tester) async {
      await pumpApp(
        tester,
        more: <Override>[
          tourUnderwayProvider.overrideWith((ref) => ref.watch(flag)),
        ],
      );
      container.read(flag.notifier).set(true);
      await tester.pumpAndSettle();

      await openTab(tester, 'Karte');
      expect(stage(), SheetStage.small);
      await openTab(tester, 'Profil');
      await openTab(tester, 'Karte');
      expect(stage(), SheetStage.small);
      expect(surface, findsNothing);
    });

    testWidgets('geht auch mit der Tastatur', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.small);

      Focus.of(tester.element(tab('Karte'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(stage(), SheetStage.medium);
    });

    for (final (AppLanguage, String, String) text
        in <(AppLanguage, String, String)>[
          (AppLanguage.de, 'Karte', 'Zeigt Entdecken halb geöffnet'),
          (AppLanguage.en, 'Map', 'Shows Discover half open'),
        ]) {
      testWidgets('sagt dem Vorleser, was er tut: ${text.$1.code}', (
        tester,
      ) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await pumpApp(
          tester,
          language: text.$1,
          more: <Override>[
            huntRunningProvider.overrideWith((ref) => ref.watch(flag)),
          ],
        );
        String hint() => tester.getSemantics(tab(text.$2)).hint;
        await show(tester, SheetStage.full);
        expect(hint(), text.$3);

        // Ohne Blatt zeigt er auch keines.
        container.read(flag.notifier).set(true);
        await tester.pumpAndSettle();
        expect(hint(), isEmpty);
        semantics.dispose();
      });
    }
  });

  for (final SheetStage wanted in SheetStage.values) {
    testWidgets('aus dem Hintergrund zurück bleibt ${wanted.name}', (
      tester,
    ) async {
      await pumpApp(tester);
      await show(tester, wanted);
      final double top = sheetTop(tester);

      for (final AppLifecycleState state in <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(stage(), wanted);
      expect(sheetTop(tester), moreOrLessEquals(top));
    });
  }

  group('ohne den Schalter', () {
    testWidgets('verlässt Zurück auf der Karte die App', (tester) async {
      await pumpApp(tester, isOn: false);

      await back(tester);

      expect(leftTheApp(), isTrue);
      expect(container.exists(discoverSheetStageProvider), isFalse);
    });

    testWidgets('fragt der Reiter „Karte“ nicht nach dem Blatt', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, isOn: false);

      await openTab(tester, 'Karte');
      await openTab(tester, 'Profil');
      await openTab(tester, 'Karte');

      expect(find.byType(DiscoverSheet, skipOffstage: false), findsNothing);
      expect(container.exists(discoverSheetStageProvider), isFalse);
      expect(tester.getSemantics(tab('Karte')).hint, isEmpty);
      semantics.dispose();
    });

    testWidgets(
      'gehört der linke Rand auf iOS der Karte',
      (tester) async {
        await pumpApp(tester, isOn: false);

        await tester.flingFrom(
          const Offset(5, 500),
          const Offset(200, 0),
          1000,
        );
        await tester.pumpAndSettle();

        expect(branch(tester), ShellTab.map.index);
        expect(leftTheApp(), isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

class _Flag extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}
