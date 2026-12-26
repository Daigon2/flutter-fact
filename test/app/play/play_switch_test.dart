import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_resumed_toast.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/fact_puzzle_section.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';
import '../../support/fake_notifiers.dart';

/// Der Schalter `play` (P157, Entscheidung vom 26.12.2026): „Spielen“ kommt
/// erst in Version 2. Ohne ihn gibt es weder Reiter noch Einstieg noch Route.
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    required Set<NewFeature> on,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          newFeaturesProvider.overrideWithValue(on),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          factByIdProvider(id).overrideWith(
            (Ref ref) => const Fact(
              id: id,
              content: FactText(title: 'Der Markt', body: 'Ein Absatz.'),
            ),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(const <FactId>[id]),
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

  GoRouter routerOf(ProviderContainer container) =>
      container.read(appRouterProvider);

  Future<String> open(
    WidgetTester tester,
    ProviderContainer container,
    String location,
  ) async {
    routerOf(container).go(location);
    await tester.pumpAndSettle();
    return routerOf(
      container,
    ).routerDelegate.currentConfiguration.uri.toString();
  }

  int branch(WidgetTester tester) => tester
      .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
      .currentIndex;

  group('ohne den Schalter', () {
    testWidgets('fehlt der Reiter, die übrigen bleiben in ihrer Reihenfolge', (
      tester,
    ) async {
      await pumpApp(tester, on: <NewFeature>{});

      expect(tabLabel('Spielen'), findsNothing);
      final List<double> columns = <double>[
        for (final String label in <String>['Karte', 'Reisebuch', 'Profil'])
          tester.getCenter(tabLabel(label)).dx,
      ];
      expect(columns, orderedEquals(<double>[...columns]..sort()));
    });

    testWidgets(
      'führt jeder Reiter in seinen Zweig, die Linse liegt darunter',
      (tester) async {
        await pumpApp(tester, on: <NewFeature>{});

        for (final (String label, int index) in <(String, int)>[
          ('Profil', 3),
          ('Reisebuch', 1),
          ('Karte', 0),
        ]) {
          await tester.tap(tabLabel(label));
          await tester.pumpAndSettle();
          expect(branch(tester), index, reason: label);
          expect(
            tester.getCenter(find.byKey(FloatingTabBar.lensKey)).dx,
            moreOrLessEquals(
              tester.getCenter(tabLabel(label)).dx,
              epsilon: 0.5,
            ),
            reason: label,
          );
        }
      },
    );

    testWidgets('führt jede Adresse des Bereichs auf die Karte', (
      tester,
    ) async {
      // Die Teile darunter sind an: die Klammer geht vor.
      final ProviderContainer container = await pumpApp(
        tester,
        on: <NewFeature>{NewFeature.rally, NewFeature.picturePuzzles},
      );

      for (final String location in <String>[
        const ChallengesRoute().location,
        const FactPuzzleRoute(factId: 1, puzzleId: 'a').location,
        const HuntPuzzleRoute(stopIndex: 0).location,
        const HuntStoryRoute(factId: 1).location,
        const RallyNewRoute().location,
        const RallyJoinRoute().location,
        const RallyPlansRoute().location,
        const RallyPlannerRoute(id: RallyPlannerRoute.fresh).location,
        const RallyPlanRoute().location,
        const RallyMeetRoute(id: 'r').location,
        const RallyRoundRoute().location,
      ]) {
        expect(
          await open(tester, container, location),
          const MapRoute().location,
          reason: location,
        );
        expect(find.byType(ChallengesPage), findsNothing, reason: location);
      }
      expect(container.read(rallyIsOnProvider), isFalse);
    });

    testWidgets('hat die Karte keine Jagd und keinen Hinweis darauf', (
      tester,
    ) async {
      await pumpApp(tester, on: <NewFeature>{});

      expect(tester.widget<MapPage>(find.byType(MapPage)).huntOverlay, isNull);
      expect(find.byType(HuntResumedToast), findsNothing);
    });

    testWidgets('hat die Akte keine Rätsel', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        on: <NewFeature>{},
      );

      await open(tester, container, const FactRoute(factId: 1).location);

      expect(tester.widget<FactPage>(find.byType(FactPage)).puzzles, isNull);
    });
  });

  group('mit dem Schalter', () {
    testWidgets('stehen vier Reiter, und „Spielen“ öffnet die Jagd', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(
        tester,
        on: <NewFeature>{NewFeature.play},
      );

      for (final String label in <String>[
        'Karte',
        'Reisebuch',
        'Spielen',
        'Profil',
      ]) {
        expect(tabLabel(label), findsOneWidget, reason: label);
      }
      expect(
        tester.widget<MapPage>(find.byType(MapPage)).huntOverlay,
        isNotNull,
      );
      expect(find.byType(HuntResumedToast), findsOneWidget);

      await tester.tap(tabLabel('Spielen'));
      await tester.pumpAndSettle();
      expect(branch(tester), 2);
      expect(find.byType(ChallengesPage), findsOneWidget);

      await open(tester, container, const FactRoute(factId: 1).location);
      expect(
        tester.widget<FactPage>(find.byType(FactPage)).puzzles,
        isA<FactPuzzleSection>(),
      );
    });
  });

  // Ein gespeicherter Stand bringt sonst Pille, Hinweis und Sperren zurück,
  // obwohl niemand die Jagd erreichen kann.
  for (final bool isOn in <bool>[false, true]) {
    test('die gespeicherte Jagd wird ${isOn ? '' : 'nicht '}gelesen', () {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          ...productionOverrides(
            preferences: InMemoryKeyValueStore(),
            passwordResetLinks: PasswordResetLinkInbox(),
          ),
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (isOn) NewFeature.play,
          }),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(activeHuntStoreProvider),
        isOn
            ? isA<KeyValueActiveHuntStore>()
            : isNot(isA<KeyValueActiveHuntStore>()),
      );
    });
  }
}
