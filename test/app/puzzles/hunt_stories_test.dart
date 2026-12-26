import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/puzzles/hunt_puzzle_page.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/story_voice_guard.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pause_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_result_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_stop_list.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/puzzles/fake_puzzle_repository.dart';
import '../../support/fake_notifiers.dart';
import '../../support/fake_speech.dart';
import '../../support/test_clock.dart';

/// Die Geschichten der Orte während der Schnitzeljagd (E-520), in der echten
/// App mit ihrem Router.
void main() {
  late FakeSpeech speech;
  late TestClock clock;
  final AppStrings strings = AppStrings.of(AppLanguage.de);

  setUp(() {
    speech = FakeSpeech();
    clock = TestClock();
  });
  tearDown(() => speech.close());

  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    HuntRun run, {
    List<int> collected = const <int>[1, 2, 3],
    String? account,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // P157: hier geht es um „Spielen“.
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => _facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(<FactId>[
              for (final int id in collected) FactId(id),
            ]),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
          huntRunProvider.overrideWith(() => SeededHuntRunNotifier(run)),
          puzzleRepositoryProvider.overrideWithValue(
            FakePuzzleRepository()
              ..puzzles['de'] = <Puzzle>[
                for (int id = 1; id <= 3; id++)
                  Puzzle(
                    id: 'p$id',
                    versionId: 'v$id',
                    languageCode: 'de',
                    question: 'Welche Hausnummer?',
                    type: 'inschrift',
                  ),
              ],
          ),
          if (account != null)
            progressionAccountProvider.overrideWithValue(account),
          speechServiceProvider.overrideWithValue(speech),
          storyVoiceClockProvider.overrideWithValue(clock.call),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(FactApp)));
  }

  String path(ProviderContainer container) => container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  Future<void> push(
    WidgetTester tester,
    ProviderContainer container,
    String location,
  ) async {
    container.read(appRouterProvider).push<void>(location).ignore();
    await tester.pumpAndSettle();
  }

  Future<void> goTo(
    WidgetTester tester,
    ProviderContainer container,
    String location,
  ) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  final HuntRun fresh = HuntRun.start(_plan, startedAt: _start);
  final HuntRun afterFirst = fresh.solveStop(0, coins: 10, at: _start);

  testWidgets('aus dem Kartenreiter und aus „Spielen“ öffnet die Liste die '
      'Geschichte, und Zurück führt in die Liste', (tester) async {
    final ProviderContainer container = await pumpApp(tester, afterFirst);
    await goTo(tester, container, const ChallengesRoute().location);
    expect(find.byType(HuntPauseView), findsOneWidget);

    await tapOn(tester, HuntStopList.storyKey(0));
    expect(path(container), '/hunt-story/1');
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.text('Text 1'), findsOneWidget);
    // E-723: ohne `Material` darunter unterstreicht Flutter alles gelb.
    expect(
      DefaultTextStyle.of(tester.element(find.text('Text 1'))).style.decoration,
      isNot(TextDecoration.underline),
    );

    await tapOn(tester, FactPage.backButtonKey);
    expect(find.byType(FactPage), findsNothing);
    expect(find.byType(HuntPauseView), findsOneWidget);
    expect(container.read(huntRunProvider), same(afterFirst));
  });

  testWidgets('auch die Zurück-Taste des Geräts führt aus dem Ergebnis '
      'wieder ins Ergebnis', (tester) async {
    final HuntRun done = afterFirst
        .missStop(1, at: _start)
        .skipStop(2, at: _start);
    final ProviderContainer container = await pumpApp(tester, done);
    await goTo(tester, container, const ChallengesRoute().location);
    expect(find.byType(HuntResultView), findsOneWidget);

    await tapOn(tester, HuntStopList.storyKey(1));
    expect(path(container), '/hunt-story/2');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(FactPage), findsNothing);
    expect(find.byType(HuntResultView), findsOneWidget);
    expect(find.byKey(HuntStopList.storyKey(2)), findsNothing);
  });

  testWidgets('eine Station ohne erledigtes Rätsel hat keine Adresse', (
    tester,
  ) async {
    final ProviderContainer container = await pumpApp(
      tester,
      afterFirst.skipStop(1, at: _start),
    );
    for (final int factId in <int>[2, 3, 99]) {
      await goTo(tester, container, HuntStoryRoute(factId: factId).location);
      expect(path(container), '/map', reason: 'Fakt $factId');
      expect(find.byType(FactPage), findsNothing);
    }
  });

  group('der Tipp auf einen Ballon', () {
    Future<void> tapBalloon(WidgetTester tester, int factId) async {
      tester.widget<MapPage>(find.byType(MapPage)).onOpenFact!(factId);
      await tester.pumpAndSettle();
    }

    testWidgets('an der aktuellen Station öffnet das Rätsel statt der '
        'Geschichte', (tester) async {
      final ProviderContainer container = await pumpApp(tester, afterFirst);
      await tapBalloon(tester, 2);
      expect(path(container), '/hunt/1');
      expect(find.byType(FactPage), findsNothing);
    });

    testWidgets('an einer späteren sagt, warum nichts aufgeht', (tester) async {
      final ProviderContainer container = await pumpApp(tester, afterFirst);
      await tapBalloon(tester, 3);
      expect(path(container), '/map');
      expect(find.text(strings.text('hunt.story.afterPuzzle')), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('an einer erledigten öffnet die Geschichte wie immer', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester, afterFirst);
      await tapBalloon(tester, 1);
      expect(path(container), '/map/fact/1');
    });
  });

  group('das Vorlesen', () {
    Future<ProviderContainer> read(WidgetTester tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        afterFirst,
        account: 'anna',
      );
      container.read(puzzleProgressProvider('anna').notifier).complete(
        const <PuzzleProgress>[PuzzleProgress(puzzleId: 'p1', isSolved: true)],
      );
      await push(
        tester,
        container,
        const HuntPuzzleRoute(stopIndex: 0).location,
      );
      await tapOn(tester, HuntPuzzlePage.storyKey);
      expect(path(container), '/hunt-story/1');
      await container
          .read(factSpeechProvider.notifier)
          .read(_facts.first, whole: true);
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('wartet auf der Seite der Station und spricht auf der Karte '
        'weiter', (tester) async {
      final ProviderContainer container = await read(tester);
      expect(speech.commands, isEmpty);

      await tapOn(tester, FactPage.backButtonKey);
      expect(path(container), '/hunt/0');
      expect(speech.commands, <String>['pause']);
      speech.emit(SpeechState.paused);
      await tester.pumpAndSettle();

      await tapOn(tester, HuntPuzzlePage.nextKey);
      expect(path(container), '/map');
      expect(speech.commands, <String>['pause', 'resume']);
      expect(find.byKey(StoryPlayerBar.barKey), findsOneWidget);
    });

    testWidgets('endet am Rätsel der nächsten Station', (tester) async {
      final ProviderContainer container = await read(tester);
      await goTo(tester, container, const MapRoute().location);
      expect(speech.commands, isEmpty);

      await push(
        tester,
        container,
        const HuntPuzzleRoute(stopIndex: 1).location,
      );
      expect(speech.commands, <String>['stop']);
    });
  });
}

final DateTime _start = DateTime(2026, 12, 23, 12);

final List<Fact> _facts = <Fact>[
  for (int id = 1; id <= 3; id++)
    Fact(
      id: FactId(id),
      content: FactText(title: 'Fakt $id', body: 'Text $id'),
      coordinates: FactCoordinates(latitude: 48.13 + id / 500, longitude: 11.5),
      puzzles: <FactPuzzle>[FactPuzzle(id: 'p$id', question: 'Frage')],
    ),
];

final HuntPlan _plan = HuntPlan(
  stops: <HuntStop>[
    for (final Fact fact in _facts)
      HuntStop(fact: fact, puzzle: fact.puzzles.single),
  ],
  difficulty: PuzzleDifficulty.leicht,
  duration: HuntDuration.thirty,
);
