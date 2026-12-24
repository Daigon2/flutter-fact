import 'dart:async';

import 'package:fact_app/app/puzzles/hunt_puzzle_page.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/puzzles/fake_puzzle_repository.dart';
import '../../support/symbols.dart';

/// Eine Station der Schnitzeljagd: antworten, Fakt bekommen, weiter.
void main() {
  late FakePuzzleRepository repository;
  late _Collection collection;
  late ProviderContainer container;
  late DateTime now;
  late int closed;
  late int results;
  late List<int> stories;
  final AppStrings strings = AppStrings.of(AppLanguage.de);

  setUp(() {
    now = DateTime(2026, 12, 16, 12);
    closed = 0;
    results = 0;
    stories = <int>[];
    collection = _Collection();
    repository = FakePuzzleRepository()
      ..puzzles['de'] = const <Puzzle>[_puzzle1, _puzzle2];
  });

  ProviderContainer newContainer({double metersAway = 10}) {
    container = ProviderContainer(
      overrides: [
        puzzleRepositoryProvider.overrideWithValue(repository),
        progressRepositoryProvider.overrideWithValue(const _Progress()),
        puzzleClockProvider.overrideWithValue(() => now),
        huntClockProvider.overrideWithValue(() => now),
        progressionAccountProvider.overrideWithValue('anna'),
        collectionRepositoryProvider.overrideWithValue(collection),
        collectionSignedInProvider.overrideWithValue(true),
        collectClockProvider.overrideWithValue(() => now.toUtc()),
        userLocationProvider.overrideWith(() => _Location(metersAway, now)),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> pumpStop(WidgetTester tester, int index) async {
    tester.view
      ..physicalSize = const Size(390, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => HuntPuzzlePage(
            key: ValueKey<int>(index),
            stopIndex: index,
            onClose: () => closed++,
            onSignIn: () {},
            onShowResult: () => results++,
            onOpenStory: stories.add,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          key: ValueKey<int>(index),
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), text);
    await tester.pump();
    await tester.tap(find.byKey(PuzzleView.submitKey));
    for (int i = 0; i < 4; i++) {
      await tester.pump();
    }
  }

  HuntRun run() => container.read(huntRunProvider)!;

  testWidgets('richtig: der Server bucht Rätsel und Fakt, dann geht es weiter '
      'bis zum Ergebnis', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async => right();
    await pumpStop(tester, 0);
    await answer(tester, '16');

    expect(run().stops[0].status, HuntStopStatus.solved);
    expect(run().stops[0].coinsEarned, 20);
    expect(run().currentStopIndex, 1);
    expect(collection.factIds, <int>[1]);
    expect(find.textContaining('An dieser Station: +20 Coins'), findsOneWidget);
    await tester.tap(find.byKey(HuntPuzzlePage.nextKey));
    expect((closed, results), (1, 0));

    await pumpStop(tester, 1);
    await answer(tester, 'Percy');
    expect(run().isFinished, isTrue);
    expect(
      findTextWithSymbolAfter(strings.text('puzzle.seeResults')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(HuntPuzzlePage.nextKey));
    expect((closed, results), (1, 1));
  });

  testWidgets('die Coins stammen aus den Antworten des Servers', (
    tester,
  ) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async => right(coins: 3);
    collection.coins = 4;
    await pumpStop(tester, 0);
    await answer(tester, '16');

    expect(run().coinsEarned, 7);
  });

  testWidgets('E-631: wer weitergeht, bevor der Server das Sammeln bestätigt, '
      'sieht die Coins trotzdem', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    final ProviderSubscription<ProgressSnapshot?> shown = container.listen(
      knownProgressProvider,
      (_, _) {},
    );
    repository.onSubmit = (_) async => right();
    final Completer<void> server = collection.hold = Completer<void>();
    await pumpStop(tester, 0);
    await answer(tester, '16');
    final int before = shown.read()!.coinBalance;
    expect(before, isNot(100));

    await tester.tap(find.byKey(HuntPuzzlePage.nextKey));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(shown.read()!.coinBalance, before);
    server.complete();
    await tester.pump(const Duration(milliseconds: 1));

    expect(shown.read()!.coinBalance, 100);
    expect(run().stops[0].coinsEarned, 20);
  });

  testWidgets('falsch ohne Rest: verpasst, den Fakt gibt es trotzdem', (
    tester,
  ) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async =>
        wrong(left: 0, lockedUntil: now.add(const Duration(hours: 24)).toUtc());
    await pumpStop(tester, 0);
    await answer(tester, '17');

    expect(run().stops[0].status, HuntStopStatus.missed);
    expect(run().currentStopIndex, 1);
    expect(collection.factIds, <int>[1]);
    expect(run().coinsEarned, 10, reason: 'nur der Fakt');
  });

  testWidgets('falsch mit Rest ändert an der Jagd nichts', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async => wrong();
    await pumpStop(tester, 0);
    await answer(tester, '17');

    expect(run().stops[0].status, HuntStopStatus.pending);
    expect(collection.factIds, isEmpty);
    expect(find.byKey(HuntPuzzlePage.storyKey), findsNothing);
  });

  testWidgets('E-520: gelöst geht es zuerst weiter, darunter steht die '
      'Geschichte', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async => right();
    await pumpStop(tester, 0);
    expect(find.byKey(HuntPuzzlePage.storyKey), findsNothing);
    await answer(tester, '16');

    expect(
      tester.getTopLeft(find.byKey(HuntPuzzlePage.nextKey)).dy,
      lessThan(tester.getTopLeft(find.byKey(HuntPuzzlePage.storyKey)).dy),
    );
    await tester.tap(find.byKey(HuntPuzzlePage.storyKey));
    expect(stories, <int>[1]);
    expect((closed, results), (0, 0));
  });

  testWidgets('E-520: verpasst, von weitem und nicht gesammelt: keine '
      'Geschichte, das Rätsel kommt morgen wieder', (tester) async {
    newContainer(metersAway: 120);
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async =>
        wrong(left: 0, lockedUntil: now.add(const Duration(hours: 24)).toUtc());
    await pumpStop(tester, 0);
    await answer(tester, '17');

    expect(run().stops[0].status, HuntStopStatus.missed);
    expect(find.byKey(HuntPuzzlePage.nextKey), findsOneWidget);
    expect(find.byKey(HuntPuzzlePage.storyKey), findsNothing);
  });

  testWidgets('vor der Jagd an der Akte gelöst: die Coins zählen nicht noch '
      'einmal', (tester) async {
    newContainer();
    repository.onSubmit = (_) async => right();
    final PuzzleSessionNotifier notifier = container.read(
      puzzleSessionProvider((account: 'anna', puzzleId: 'p1')).notifier,
    )..setDraft('16');
    await notifier.submit(_puzzle1);
    now = now.add(const Duration(minutes: 5));
    await container.read(huntRunProvider.notifier).start(_plan);
    await container.read(collectedFactsProvider.notifier).collect(FactId(1));

    await pumpStop(tester, 0);
    await tester.pump(const Duration(milliseconds: 1));

    expect(run().stops[0].status, HuntStopStatus.solved);
    expect(run().coinsEarned, 0);
    expect(collection.factIds, isEmpty, reason: 'schon gesammelt');
    expect(find.textContaining('+10'), findsNothing);
  });

  testWidgets('erst unterwegs erfahren, dass es gelöst ist: Station erledigt, '
      'ohne Coins', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    await container.read(collectedFactsProvider.notifier).collect(FactId(1));
    container.read(puzzleProgressProvider('anna').notifier).complete(
      const <PuzzleProgress>[PuzzleProgress(puzzleId: 'p1', isSolved: true)],
    );
    await pumpStop(tester, 0);
    await tester.pump(const Duration(milliseconds: 1));

    expect(run().stops[0].status, HuntStopStatus.solved);
    expect(run().coinsEarned, 0);
  });

  testWidgets('zu weit weg: kein Sammeln, dafür der Grund', (tester) async {
    newContainer(metersAway: 120);
    await container.read(huntRunProvider.notifier).start(_plan);
    repository.onSubmit = (_) async => right();
    await pumpStop(tester, 0);
    await answer(tester, '16');

    expect(collection.factIds, isEmpty);
    expect(find.text(strings.text('tour.hint.walkCloser')), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(HuntPuzzlePage.collectKey))
          .onPressed,
      isNull,
    );
    expect(run().coinsEarned, 10);
  });

  testWidgets('überspringen fragt nach und schließt', (tester) async {
    newContainer();
    await container.read(huntRunProvider.notifier).start(_plan);
    await pumpStop(tester, 0);
    await tester.tap(find.byKey(PuzzleView.skipKey));
    await tester.pumpAndSettle();
    expect(run().stops[0].status, HuntStopStatus.pending);

    await tester.tap(find.byKey(HuntPuzzlePage.confirmSkipKey));
    await tester.pumpAndSettle();
    expect(run().stops[0].status, HuntStopStatus.skipped);
    expect(closed, 1);
  });

  testWidgets('ohne laufende Jagd steht das da, mit Weg zurück', (
    tester,
  ) async {
    newContainer();
    await pumpStop(tester, 0);
    await tester.tap(find.text(strings.text('common.close')));
    expect(closed, 1);
  });
}

const Puzzle _puzzle1 = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Welche Hausnummer?',
  type: 'inschrift',
);

const Puzzle _puzzle2 = Puzzle(
  id: 'p2',
  versionId: 'v2',
  languageCode: 'de',
  question: 'Welcher Vorname?',
  type: 'inschrift',
);

const double _latitude = 51.5359;
const double _longitude = 9.957118;

final HuntPlan _plan = HuntPlan(
  stops: <HuntStop>[
    for (final (int id, String puzzleId) in <(int, String)>[
      (1, 'p1'),
      (2, 'p2'),
    ])
      HuntStop(
        fact: Fact(
          id: FactId(id),
          content: FactText(title: 'Fakt $id'),
          coordinates: FactCoordinates(
            latitude: _latitude,
            longitude: _longitude,
          ),
        ),
        puzzle: FactPuzzle(id: puzzleId, question: 'Frage'),
      ),
  ],
  difficulty: PuzzleDifficulty.leicht,
  duration: HuntDuration.thirty,
);

class _Location extends UserLocationNotifier {
  _Location(this.metersAway, this.at);

  final double metersAway;
  final DateTime at;

  @override
  UserLocationState build() => UserLocationState(
    fix: DevicePosition(
      latitude: _latitude + metersAway / 111195,
      longitude: _longitude,
      accuracyInMeters: 5,
      measuredAtUtc: at.toUtc(),
    ),
  );
}

class _Collection implements CollectionRepository {
  int coins = 10;
  final List<int> factIds = <int>[];

  /// Hält die Antwort auf, solange gesetzt.
  Completer<void>? hold;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    factIds.add(attempt.factId);
    await hold?.future;
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: attempt.measuredAtUtc,
      rewarded: true,
      alreadyClaimed: false,
      creditedCoins: coins,
      creditedXp: 0,
      creditedScore: 0,
      coinBalance: 100,
      xp: 0,
      score: 0,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 50, xp: 0, score: 0);
}
