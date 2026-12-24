import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/in_memory_rally_world.dart';
import 'support/plans.dart';
import 'support/rally_plans_contract.dart';

/// Der Vertrag gegen die Attrappe. Denselben erfüllt ab R19 die Datenbank.
void main() {
  rallyPlansContract(InMemoryRallyWorld.new);

  group('Nur die Attrappe:', () {
    RallyPuzzle puzzle(
      String id, {
      PuzzleGrading grading = PuzzleGrading.text,
      bool isFindable = true,
      List<String> languages = const <String>['de', 'en'],
    }) => RallyPuzzle(
      puzzleId: id,
      versionId: '$id-1',
      factId: 7,
      cityId: testCity,
      point: testStart,
      grading: grading,
      isFindable: isFindable,
      texts: <String, RallyPuzzleText>{
        for (final String language in languages)
          language: RallyPuzzleText(
            place: 'Ort auf $language',
            question: 'Frage auf $language',
            explanation: '',
          ),
      },
    );

    test('sagt je Rätsel, ob es taugt, in der Sprache der Person', () async {
      final InMemoryRallyServer server = InMemoryRallyServer(
        puzzles: <RallyPuzzle>[
          puzzle('gut'),
          puzzle('schätzen', grading: PuzzleGrading.estimate),
          puzzle('foto', grading: PuzzleGrading.photo),
          puzzle('versteckt', isFindable: false),
          puzzle('nur-deutsch', languages: const <String>['de']),
        ],
      );
      final RallyPlans plans = server.phone(
        RallyPerson.account(),
        languageCode: 'en',
      );
      final StationFact fact = (await plans.create(
        planOf(const <PlanStation>[PlanStation(place: FactPlace(7))]),
        newOperationId(),
      )).facts.single;
      expect(fact.place, 'Ort auf en');
      expect(fact.puzzles.first.question, 'Frage auf en');
      expect(
        fact.puzzles.map((StationPuzzle p) => (p.id, p.fit)),
        <(String, PuzzleFit)>[
          ('gut', PuzzleFit.good),
          ('schätzen', PuzzleFit.notForRounds),
          ('foto', PuzzleFit.notForRounds),
          ('versteckt', PuzzleFit.notForRounds),
          ('nur-deutsch', PuzzleFit.missingLanguage),
        ],
      );
      expect(fact.choosable.single.id, 'gut');
    });

    test('T172: Antwort verloren, noch einmal gesendet, ein Plan', () async {
      final InMemoryRallyPhone phone = InMemoryRallyServer().phone(
        RallyPerson.account(),
      )..loseNextReply();
      final RallyPlan plan = planOf(const <PlanStation>[]);
      final String operation = newOperationId();
      await expectLater(
        phone.create(plan, operation),
        throwsA(isA<RallyOffline>()),
      );
      await phone.create(plan, operation);
      expect(await phone.list(), hasLength(1));
    });
  });
}
