import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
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
