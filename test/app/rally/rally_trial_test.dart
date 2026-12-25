import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/rally/rally_trial_strip.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import 'rally_app.dart';

/// Der Probebetrieb spielt eine Runde bis zum Ende, mit den Antworten, die im
/// Streifen stehen.
void main() {
  testWidgets('ein Mensch gegen eine gespielte Person, bis zum Ergebnis', (
    tester,
  ) async {
    final InMemoryRallyWorld world = InMemoryRallyWorld();
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    final RallyRounds phone = trial.phoneOf('anna', languageCode: 'de');
    Future<RoundSnapshot> look() async => (await phone.current())!;
    final RoundSnapshot round = await phone.open(
      RoundRequest(
        cityId: testCity,
        puzzleVersionIds: const <String>['v25', 'v26', 'v27'],
        startPoint: testStart,
        duration: RoundDuration.sixty,
        teamCount: 2,
        name: 'Anna',
      ),
      newOperationId(),
    );
    Future<void> act(RoundAction action) async =>
        phone.act(round.id, action, newOperationId());
    expect(await trial.addMate(round.code!), isTrue);
    await act(const StartRound());

    for (final int no in <int>[1, 2, 3]) {
      await act(ReportArrival(no, ArrivalKind.located));
      await act(
        AnswerStation(
          no,
          attempt: 1,
          languageCode: 'de',
          answer: trialAnswerOf((await look()).stations[no - 1].question!),
        ),
      );
    }
    expect(
      (await look()).stations.map((RoundStation each) => each.state),
      everyElement(StationState.right),
    );
    expect((await look()).state, RoundState.running);

    // Mia braucht für Weg und Antwort je einen Takt.
    for (int i = 0; i < 8; i++) {
      await tester.pump(trial.pace);
    }
    expect((await look()).state, RoundState.finished);
    trial.dispose();
  });

  testWidgets('Die Gespielten lösen auch, was man selbst geschrieben hat', (
    tester,
  ) async {
    final InMemoryRallyWorld world = InMemoryRallyWorld();
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    final RallyPlans plans = trial.plansOf(
      'anna',
      languageCode: 'de',
      words: trialWordsIn(AppStrings.of(AppLanguage.de)),
    );
    final RallyPlan example = (await plans.list()).single.plan;
    const List<OwnSolution> solutions = <OwnSolution>[
      ChoiceSolution(<String>['Rot', 'Blau', 'Gelb'], correct: 0),
      TextSolution(<String>['Der Löwe', 'Löwe']),
      NumberSolution(PlanNumber.thousandths(1500)),
      EstimateSolution(PlanNumber.whole(40)),
      EstimateSolution(PlanNumber.thousandths(2500)),
    ];
    final SavedPlan saved = await plans.create(
      example.copyWith(
        stations: <PlanStation>[
          for (final (int i, OwnSolution solution) in solutions.indexed)
            PlanStation(
              place: OwnPlace(testStart, name: 'Ort $i'),
              question: OwnQuestion(question: 'Frage $i', solution: solution),
            ),
          const PlanStation(
            place: OwnPlace(testStart, name: 'Pause'),
            text: 'Kurz sitzen.',
          ),
        ],
      ),
      newOperationId(),
    );
    final RallyRounds phone = trial.phoneOf('anna', languageCode: 'de');
    final RoundSnapshot round = await phone.openPlanned(
      PlannedRoundRequest(
        plan: saved.id,
        planVersion: saved.version,
        settings: const RoundSettings(title: 'Fest', teamCount: 2),
        guests: const <String>[],
        name: 'Anna',
      ),
      newOperationId(),
    );
    for (int i = 0; i < 2; i++) {
      expect(await trial.addMate(round.code!), isTrue);
      await tester.pump(trial.pace);
    }
    await phone.act(round.id, const StartRound(), newOperationId());
    for (int i = 0; i < 14; i++) {
      await tester.pump(trial.pace);
    }
    for (int i = 0; i < 6; i++) {
      final RoundSnapshot now = (await phone.appointments()).single;
      expect(now.state, RoundState.revealing);
      if (now.planned!.reveal!.isComplete) {
        break;
      }
      await phone.act(
        round.id,
        RevealNext(now.planned!.reveal!.step),
        newOperationId(),
      );
    }
    await phone.act(round.id, const EndRound(), newOperationId());
    final List<StationSummary> summary =
        (await phone.current())!.planned!.summary;
    // Die dritte lassen sie aus, das gehört zum Spiel.
    expect(
      <int>[for (final StationSummary each in summary.take(3)) each.right],
      <int>[2, 2, 0],
    );
    expect(
      summary[3].estimate!.guesses.map((TeamGuess each) => each.value),
      <PlanNumber>[const PlanNumber.whole(31), const PlanNumber.whole(43)],
    );
    trial.dispose();
  });

  testWidgets('Der Streifen nimmt der Seite keine Höhe, wenn die Tastatur '
      'kommt, und lässt keine Lücke darüber (P146)', (tester) async {
    final RallyTrial trial = RallyTrial(server: InMemoryRallyWorld().server);
    addTearDown(trial.dispose);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 900)
      ..padding = const FakeViewPadding(bottom: 24)
      ..viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    double keyboard = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rallyTrialProvider.overrideWithValue(trial)],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: RallyTrialStrip(
            child: Builder(
              key: const Key('page'),
              builder: (BuildContext context) {
                keyboard = MediaQuery.viewInsetsOf(context).bottom;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final Rect page = tester.getRect(find.byKey(const Key('page')));
    expect(page.bottom, lessThan(900));

    tester.view
      ..padding = FakeViewPadding.zero
      ..viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('page'))), page);
    expect(page.bottom - keyboard, 600);
  });

  test('mehr als drei Gespielte gibt es nicht', () async {
    final InMemoryRallyWorld world = InMemoryRallyWorld();
    final RallyTrial trial = RallyTrial(server: world.server)
      ..learn(rallyFacts);
    addTearDown(trial.dispose);
    final RoundSnapshot round = await trial
        .phoneOf('anna', languageCode: 'de')
        .open(
          RoundRequest(
            cityId: testCity,
            puzzleVersionIds: const <String>['v25', 'v26', 'v27'],
            startPoint: testStart,
            duration: RoundDuration.sixty,
            teamCount: 1,
            name: 'Anna',
          ),
          newOperationId(),
        );
    expect(
      <bool>[for (int i = 0; i < 4; i++) await trial.addMate(round.code!)],
      <bool>[true, true, true, false],
    );
  });
}
