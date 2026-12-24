// Das Eigene an einer Station: Ablauf im Planer (R15).
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/planner_phone.dart';
import '../support/plans.dart';

const ChoiceSolution _colours = ChoiceSolution(<String>[
  'Rot',
  'Blau',
], correct: 0);

void main() {
  late PlannerPhone phone;
  ProviderContainer? running;

  ProviderContainer app() {
    if (running case final ProviderContainer container) {
      return container;
    }
    final ProviderContainer container = phone.start();
    addTearDown(container.dispose);
    return running = container;
  }

  void quit() {
    running?.dispose();
    running = null;
  }

  RallyPlannerNotifier planner() => app().read(rallyPlannerProvider.notifier);
  RallyPlanner state() => app().read(rallyPlannerProvider);
  DraftEntry entry() => app().read(planDraftProvider(state().key))!;
  RallyPlan plan() => entry().draft.plan;
  PlanStation at(int no) => plan().stations[no - 1];

  /// Ein Ort, der noch keine Station ist.
  StationFact spare() => phone.facts.value!.all
      .map((PlanFact fact) => fact.station)
      .firstWhere(
        (StationFact fact) => !plan().stations.any(
          (PlanStation s) => s.place == FactPlace(fact.factId),
        ),
      );

  Future<void> answerAll() async {
    await planner().open();
    planner()
      ..chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf)
      ..setPeople(20)
      ..next()
      ..choosePlace(phone.places.first)
      ..chooseAppointment(
        RoundAppointment(DateTime(2027, 5, 15), minuteOfDay: 14 * 60),
      )
      ..next()
      ..next();
  }

  void askColour(int no) => planner()
    ..showStation(no)
    ..write(PlannerStep.own)
    ..writeQuestion('Welche Farbe hat die Tür?', kind: AnswerKind.choice)
    ..toSolution()
    ..writeSolution(_colours)
    ..showStation(no);

  setUp(() async {
    running = null;
    phone = await PlannerPhone.of(town(150));
  });

  testWidgets('Frage, Art, Lösung: Ein Vorschlag bringt die Art gleich mit', (
    _,
  ) async {
    await answerAll();
    planner()
      ..showStation(2)
      ..write(PlannerStep.own)
      ..writeQuestion('Wo haben sie sich kennengelernt?')
      ..toSolution();
    expect(state().step, PlannerStep.answer);
    planner().chooseKind(AnswerKind.text);
    expect(state().step, PlannerStep.solution);
    planner().writeSolution(const TextSolution(<String>['Hamburg']));
    expect(
      at(2).question,
      const OwnQuestion(
        question: 'Wo haben sie sich kennengelernt?',
        solution: TextSolution(<String>['Hamburg']),
      ),
    );

    planner()
      ..showStation(3)
      ..write(PlannerStep.own)
      ..writeQuestion('Wie viele Stufen?', kind: AnswerKind.estimate)
      ..toSolution();
    expect(state().step, PlannerStep.solution);
  });

  testWidgets('Zurück geht den Weg, den man kam', (_) async {
    await answerAll();
    askColour(2);
    planner()
      ..write(PlannerStep.own)
      ..toSolution();
    final List<PlannerStep> seen = <PlannerStep>[state().step];
    while (state().step != PlannerStep.overview) {
      planner().back();
      seen.add(state().step);
    }
    expect(seen, <PlannerStep>[
      PlannerStep.solution,
      PlannerStep.answer,
      PlannerStep.own,
      PlannerStep.station,
      PlannerStep.stations,
      PlannerStep.overview,
    ]);
  });

  testWidgets('Ein ganzer Satz ist ein Schritt zurück, kein Buchstabe', (
    _,
  ) async {
    await answerAll();
    final RallyPlan before = plan();
    planner()
      ..showStation(2)
      ..write(PlannerStep.note);
    for (final String text in <String>['W', 'We', 'Weiter zum Brunnen']) {
      planner().writeNote(text);
    }
    expect(at(2).playerNote, 'Weiter zum Brunnen');
    planner()
      ..showStation(2)
      ..undo();
    expect(plan(), before);
    expect(state().step, PlannerStep.station, reason: 'Man bleibt, wo man ist');
    expect(state().canUndo, isFalse);
  });

  testWidgets('Eine leer geräumte Frage ist wieder die von FACT', (_) async {
    await answerAll();
    final PlanStation fact = at(2);
    askColour(2);
    planner()
      ..write(PlannerStep.own)
      ..writeQuestion('');
    // Die Antworten stehen noch da, vielleicht schreibt gleich jemand weiter.
    expect((at(2).question! as OwnQuestion).solution, _colours);
    planner().takeFactQuestion();
    expect(at(2), fact);

    planner()
      ..write(PlannerStep.own)
      ..writeQuestion('W')
      ..writeQuestion('');
    expect(at(2), fact, reason: 'Nur kurz getippt, nichts verloren');
  });

  testWidgets('Ohne Frage: Der Text bleibt, wenn der Ort wechselt', (_) async {
    await answerAll();
    planner()
      ..showStation(2)
      ..dropQuestion()
      ..writeWords('Hier haben wir uns verlaufen.');
    expect(state().step, PlannerStep.words);
    expect(at(2).question, isNull);
    planner().swapStation(2, spare());
    expect(at(2).question, isNull);
    expect(at(2).text, 'Hier haben wir uns verlaufen.');
    planner().takeFactQuestion();
    expect(at(2).question, isA<FactQuestion>());
    expect(at(2).text, 'Hier haben wir uns verlaufen.');
  });

  testWidgets('Getauscht wird der Ort, die eigene Frage kommt mit (T110)', (
    _,
  ) async {
    await answerAll();
    askColour(2);
    final PlanQuestion? mine = at(2).question;
    planner().swapStation(2, spare());
    expect(at(2).question, mine);
  });

  testWidgets('Dauer, Anlass und Treffpunkt lassen Eigenes in Ruhe', (_) async {
    await answerAll();
    askColour(5);
    final PlanQuestion? mine = at(5).question;
    int mines() =>
        plan().stations.where((PlanStation s) => s.question == mine).length;
    planner()
      ..edit(PlannerStep.duration)
      ..setDuration(PlanDuration.values.first)
      ..setDuration(PlanDuration.values.last)
      ..setDuration(PlanDuration.values.first)
      ..next();
    expect(mines(), 1);
    planner()
      ..edit(PlannerStep.occasion)
      ..chooseOccasion(PlanOccasion.kids, titleOf: plainTitleOf);
    expect(mines(), 1);
    planner()
      ..edit(PlannerStep.place)
      ..choosePlace(phone.places.first);
    expect(mines(), 1);
  });

  testWidgets('Ein eigener Ort: neu dazu, benannt, umbenannt', (_) async {
    await answerAll();
    final int count = plan().stations.length;
    planner()
      ..edit(PlannerStep.stations)
      ..show(PlannerStep.spot)
      ..chooseSpot(OwnPlace(metersOff(60, 0), name: 'Lindenstraße 4'));
    expect(state().step, PlannerStep.spotName);
    expect(plan().stations, hasLength(count + 1));
    final int no = state().station!;
    expect((at(no).place as OwnPlace).name, 'Lindenstraße 4');
    planner().renameSpot('Oma  Erna');
    expect((at(no).place as OwnPlace).name, 'Oma Erna');
    expect(planner().hasFactQuestion, isFalse);
    planner()
      ..showStation(no)
      ..undo();
    expect(plan().stations, hasLength(count), reason: 'Ort und Name, ein Zug');
  });

  testWidgets('Die Schätzfrage kommt ans Ende, nicht auf Eigenes', (_) async {
    await answerAll();
    final int last = plan().stations.length;
    askColour(last);
    planner().writeEstimate();
    expect(state().station, last - 1);
    expect(state().step, PlannerStep.own);
    planner()
      ..writeQuestion('Wie viele Tassen Kaffee?')
      ..toSolution();
    expect(state().step, PlannerStep.solution);
    expect(
      (at(last - 1).question! as OwnQuestion).solution,
      isA<EstimateSolution>(),
    );
  });

  testWidgets('T111: Mitten im Satz beendet, danach steht er noch da', (
    WidgetTester tester,
  ) async {
    await answerAll();
    planner()
      ..showStation(2)
      ..write(PlannerStep.own)
      ..writeQuestion('Wie hieß der Hu');
    final String key = state().key;
    await tester.pump(planSaveDelay);
    quit();
    await tester.pump(planSaveDelay);
    await planner().open(key);
    expect(state().step, PlannerStep.overview);
    expect((at(2).question! as OwnQuestion).question, 'Wie hieß der Hu');
  });

  testWidgets('Auf zwei Geräten geändert: Die eigene Frage geht nicht unter', (
    WidgetTester tester,
  ) async {
    await answerAll();
    await planner().save();
    final SavedPlan before = (await phone.server.list()).single;
    await phone.server.save(
      before.id,
      before.plan.copyWith(title: 'Vom Tablet'),
      newOperationId(),
      basedOn: before.version,
    );
    askColour(2);
    await tester.pump(planSaveDelay);
    await tester.pump();
    expect(entry().state, DraftState.conflict);
    expect(at(2).question, isA<OwnQuestion>());
    expect((await phone.server.list()).single.plan.title, 'Vom Tablet');
  });

  testWidgets('Zu viele Zeichen kürzt schon der Ortsname', (_) async {
    await answerAll();
    planner()
      ..showStation(1)
      ..chooseSpot(OwnPlace(planStart, name: 'ä' * 80));
    expect(
      (at(1).place as OwnPlace).name.runes,
      hasLength(PlanRules.maxPlaceName),
    );
  });
}
