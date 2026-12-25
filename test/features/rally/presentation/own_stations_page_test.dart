// Das Eigene an einer Station, so wie man es im Planer tippt (R15).
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/guess_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_field.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_overview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_preview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_station_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_writing.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/planner_page.dart';
import '../support/planner_phone.dart';
import '../support/rally_page.dart';

late WidgetTester _tester;

extension on PlannerOnScreen {
  RallyPlannerNotifier get notifier => app.read(rallyPlannerProvider.notifier);

  PlanStation at(int no) => draft.plan.stations[no - 1];

  bool get canGoOn =>
      _tester
          .widget<PrimaryButton>(find.byKey(RallyPlannerPage.nextKey))
          .onPressed !=
      null;
}

/// Schreibt in das Feld [key].
Future<void> write(Key key, String text) async {
  await _tester.ensureVisible(find.byKey(key));
  await _tester.enterText(find.byKey(key), text);
  await _tester.pumpAndSettle();
}

/// Eine Verabredung nach [plan].
RoundSnapshot arranged(PlanId id, RallyPlan plan) => RoundSnapshot(
  id: const RoundId('verabredet'),
  version: 1,
  serverNow: DateTime.utc(2027),
  state: RoundState.open,
  cityId: plan.cityId,
  startPoint: plan.start.point,
  limit: null,
  teamCount: 2,
  stationCount: plan.stations.length,
  createdAt: DateTime.utc(2027),
  members: const <RoundMember>[],
  stations: const <RoundStation>[],
  planned: PlannedRound(
    plan: id,
    settings: RoundSettings(title: plan.title, teamCount: 2),
    place: plan.start.name,
    cityOffset: Duration.zero,
  ),
);

/// Der Planer mit einer fertigen Rallye, offen bei Station [no].
Future<PlannerOnScreen> openAt(
  WidgetTester tester,
  int no, {
  PhoneLook look = const PhoneLook(),
  PlanOccasion occasion = PlanOccasion.birthday,
}) async {
  _tester = tester;
  final PlannerOnScreen screen = await PlannerOnScreen.open(
    tester,
    await PlannerPhone.of(town(60)),
    look: look,
  );
  await screen.answerAll(occasion: occasion);
  screen.notifier
    ..edit(PlannerStep.stations)
    ..showStation(no);
  await tester.pumpAndSettle();
  return screen;
}

void main() {
  testWidgets('T109: Vom Vorschlag zur eigenen Auswahlfrage', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.ownKey);
    expect(find.text('Was willst du wissen?'), findsOneWidget);
    expect(screen.canGoOn, isFalse);
    // Zum Geburtstag passt, was zum Geburtstag passt.
    await screen.tap(OwnQuestionStep.ideaKey(2));
    expect(
      find.text('Was hat das Geburtstagskind genau hier verloren?'),
      findsOneWidget,
      reason: 'Es steht im Feld, die Vorschläge sind weg.',
    );
    await screen.next();
    expect(find.text('Was ist richtig?'), findsOneWidget);
    expect(screen.canGoOn, isFalse);
    await write(SolutionStep.fieldKey(0), 'Den Hausschlüssel');
    expect(screen.canGoOn, isFalse, reason: 'Eine allein ist keine Auswahl.');
    await write(SolutionStep.fieldKey(1), 'den  hausschlüssel');
    expect(screen.canGoOn, isFalse);
    // Direkt am Feld. Ganz unten läge der Satz hinter der Tastatur (P146).
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.byKey(SolutionStep.fieldKey(1)),
          matching: find.byType(PlannerField),
        ),
        matching: find.textContaining('dieselbe Antwort zweimal'),
      ),
      findsOneWidget,
    );
    await write(SolutionStep.fieldKey(1), 'Einen Schuh');
    await screen.next();

    expect(find.text('Deine Frage'), findsOneWidget);
    expect(find.textContaining('Den Hausschlüssel'), findsOneWidget);
    expect(
      screen.at(2).question,
      const OwnQuestion(
        question: 'Was hat das Geburtstagskind genau hier verloren?',
        solution: ChoiceSolution(<String>[
          'Den Hausschlüssel',
          'Einen Schuh',
        ], correct: 0),
      ),
    );
    await screen.tap(StationView.undoKey);
    expect(find.text('Frage von FACT'), findsOneWidget);
  });

  testWidgets('Jeder Anlass hat eigene Anfänge, die Art steht dabei', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(
      tester,
      1,
      occasion: PlanOccasion.company,
    );
    await screen.tap(StationView.ownKey);
    expect(find.textContaining('Tassen Kaffee'), findsOneWidget);
    expect(find.textContaining('Geburtstagskind'), findsNothing);
  });

  testWidgets('Zahl: Komma, Punkt und Unlesbares', (WidgetTester tester) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.ownKey);
    await write(OwnQuestionStep.fieldKey, 'Wie hoch ist die Mauer in Metern?');
    await screen.next();
    expect(find.text('Wie antworten die Teams?'), findsOneWidget);
    await screen.tap(AnswerKindStep.keyOf(AnswerKind.number));
    await write(SolutionStep.fieldKey(0), '1,5,2');
    expect(screen.canGoOn, isFalse);
    expect(find.textContaining('Bitte nur eine Zahl'), findsOneWidget);
    await write(SolutionStep.fieldKey(0), '1,');
    expect(find.textContaining('Bitte nur eine Zahl'), findsNothing);
    await write(SolutionStep.fieldKey(0), '1,5');
    await write(SolutionStep.fieldKey(1), '0,1');
    await screen.next();
    expect(
      (screen.at(2).question! as OwnQuestion).solution,
      const NumberSolution(
        PlanNumber.thousandths(1500),
        tolerance: PlanNumber.thousandths(100),
      ),
    );
    // Beim Ändern steht alles wieder da.
    await screen.tap(StationView.ownKey);
    await screen.next();
    expect(find.text('1,5'), findsOneWidget);
    expect(find.text('0,1'), findsOneWidget);
  });

  testWidgets('Wort: weitere Schreibweisen, leere fallen weg', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.ownKey);
    await write(OwnQuestionStep.fieldKey, 'Wie hieß der Hund?');
    await screen.next();
    await screen.tap(AnswerKindStep.keyOf(AnswerKind.text));
    await write(SolutionStep.fieldKey(0), ' Rémy ');
    await screen.tap(SolutionStep.moreKey);
    await screen.tap(SolutionStep.moreKey);
    await write(SolutionStep.fieldKey(2), 'Remy der Erste');
    await screen.next();
    expect(
      (screen.at(2).question! as OwnQuestion).solution,
      const TextSolution(<String>['Rémy', 'Remy der Erste']),
    );
  });

  testWidgets('Die Art wechselt, während die Lösung offen ist', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.ownKey);
    await write(OwnQuestionStep.fieldKey, 'Wie viele Stufen sind es?');
    await screen.next();
    await screen.tap(AnswerKindStep.keyOf(AnswerKind.text));
    await write(SolutionStep.fieldKey(0), 'viele');
    screen.notifier.chooseKind(AnswerKind.number);
    await tester.pumpAndSettle();
    await write(SolutionStep.fieldKey(0), '14');
    await write(SolutionStep.fieldKey(1), '1');
    expect(screen.canGoOn, isTrue);
    expect(find.textContaining('Noch '), findsNothing, reason: 'kein Zähler');
  });

  testWidgets('Sehr langer Text wird beim Einfügen gekürzt, nicht verworfen', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.noteKey);
    await write(OneTextStep.fieldKey, 'ä' * (PlanRules.maxPlayerNote + 40));
    expect(screen.at(2).playerNote.runes, hasLength(PlanRules.maxPlayerNote));
    expect(find.text('Noch 0 Zeichen'), findsOneWidget);
  });

  testWidgets('Ohne Frage, mit Text und Nachricht, und so sehen es die Teams', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.wordsKey);
    await write(OneTextStep.fieldKey, 'Hier wartet ein Foto auf euch.');
    await screen.next();
    expect(find.text('Nur ein Text'), findsOneWidget);
    await screen.tap(StationView.noteKey);
    await write(OneTextStep.fieldKey, 'Danach links halten.');
    await screen.next();
    await screen.tap(StationView.previewKey);
    expect(find.byType(VisitCard), findsOneWidget);
    expect(find.text('Hier wartet ein Foto auf euch.'), findsOneWidget);
    expect(find.text('Danach links halten.'), findsOneWidget);
    await screen.next();
    await screen.tap(StationView.factKey);
    expect(find.text('Frage von FACT'), findsOneWidget);
    expect(screen.at(2).playerNote, 'Danach links halten.');
  });

  testWidgets('Die Vorschau verrät keine Lösung, in keiner Art', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    Future<void> look(OwnSolution solution) async {
      screen.notifier
        ..showStation(2)
        ..write(PlannerStep.own)
        ..writeQuestion('Und jetzt?')
        ..writeSolution(solution)
        ..writeTip(hint: 'Denk an gestern', explanation: 'So war das nämlich')
        ..write(PlannerStep.preview);
      await tester.pumpAndSettle();
      expect(find.text('Und jetzt?'), findsOneWidget);
      expect(find.textContaining('Richtig'), findsNothing);
      expect(find.textContaining('So war das nämlich'), findsNothing);
      expect(find.textContaining('Denk an gestern'), findsNothing);
    }

    await look(
      const ChoiceSolution(<String>['Zebra', 'Affe', 'Maus'], correct: 0),
    );
    final Finder choices = find.descendant(
      of: find.byType(StationPreview),
      matching: find.byWidgetPredicate(
        (Widget each) =>
            each is Text &&
            const <String>['Affe', 'Maus', 'Zebra'].contains(each.data),
      ),
    );
    expect(
      tester.widgetList<Text>(choices).map((Text text) => text.data),
      <String>['Affe', 'Maus', 'Zebra'],
      reason: 'Die richtige steht nicht verräterisch vorn.',
    );
    await look(const TextSolution(<String>['Geheimwort']));
    expect(find.textContaining('Geheimwort'), findsNothing);
    await look(const NumberSolution(PlanNumber.thousandths(47110)));
    expect(find.byType(GuessField), findsOneWidget);
    expect(find.textContaining('47'), findsNothing);
    await look(const EstimateSolution(PlanNumber.thousandths(47110)));
    expect(find.textContaining('47'), findsNothing);
  });

  testWidgets('Bei FACT sagt die Vorschau nicht, wie geantwortet wird', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    await screen.tap(StationView.previewKey);
    expect(find.textContaining('Hier antworten die Teams'), findsOneWidget);
    expect(find.textContaining('Was hält die Figur'), findsOneWidget);
  });

  testWidgets('Ein eigener Ort auf der Karte', (WidgetTester tester) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    screen.notifier.back();
    await tester.pumpAndSettle();
    final int count = screen.draft.plan.stations.length;
    await screen.tap(StationsList.addKey);
    await screen.tap(StationChoices.spotKey);
    expect(find.text('Hier ist die Station'), findsOneWidget);
    await screen.tap(PlannerOnScreen.pinHereKey);
    await write(OneTextStep.fieldKey, 'Omas Garten');
    await screen.next();
    expect(screen.draft.plan.stations, hasLength(count + 1));
    expect(find.text('Omas Garten'), findsOneWidget);
    expect(find.text('Keine Frage'), findsOneWidget);
    expect(find.byKey(StationView.factKey), findsNothing);
    expect(find.byKey(StationView.renameKey), findsOneWidget);
  });

  testWidgets('Die Übersicht zählt Eigenes und fragt nach der Schätzfrage', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    screen.notifier
      ..back()
      ..back();
    await tester.pumpAndSettle();
    expect(find.textContaining('alle von FACT'), findsOneWidget);
    await screen.tap(
      PlannerOverview.issueKey(const PlanIssue(PlanIssueKind.noEstimate)),
    );
    expect(find.text('Was willst du wissen?'), findsOneWidget);
    await screen.tap(OwnQuestionStep.ideaKey(0));
    await screen.next();
    expect(find.text('Echter Wert'), findsOneWidget);
    await write(SolutionStep.fieldKey(0), '1240');
    await screen.next();
    expect(find.text('Deine Schätzfrage'), findsOneWidget);
    screen.notifier
      ..back()
      ..back();
    await tester.pumpAndSettle();
    expect(find.textContaining('eine von dir'), findsOneWidget);
    expect(
      find.byKey(
        PlannerOverview.issueKey(const PlanIssue(PlanIssueKind.noEstimate)),
      ),
      findsNothing,
    );
  });

  testWidgets('Was fehlt, sagt die Übersicht und führt genau dorthin', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await openAt(tester, 2);
    screen.notifier
      ..write(PlannerStep.own)
      ..writeQuestion('Und?', kind: AnswerKind.text)
      ..show(PlannerStep.overview);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('fehlt noch die richtige Antwort'),
      findsWidgets,
    );
    await screen.tap(
      PlannerOverview.issueKey(
        const PlanIssue(PlanIssueKind.answerMissing, station: 2),
      ),
    );
    expect(find.byKey(SolutionStep.fieldKey(0)), findsOneWidget);
  });

  testWidgets('T113: Schon verabredet, dann sagt es die Übersicht', (
    WidgetTester tester,
  ) async {
    final PlannerPhone phone = await PlannerPhone.of(town(60));
    final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
    await screen.answerAll();
    await screen.next();
    final PlanId id = (await phone.server.list()).single.id;
    screen.notifier.show(PlannerStep.overview);
    await tester.pumpAndSettle();
    expect(find.text('Schon verabredet'), findsNothing);
    phone.appointments = <RoundSnapshot>[arranged(id, screen.draft.plan)];
    screen.app.invalidate(appointmentsProvider);
    await tester.pumpAndSettle();
    expect(find.text('Schon verabredet'), findsOneWidget);
  });

  testWidgets('Mit offener Tastatur bleibt jedes Feld erreichbar, auch klein '
      'mit großer Schrift', (WidgetTester tester) async {
    final PlannerOnScreen screen = await openAt(
      tester,
      2,
      look: const PhoneLook(size: Size(320, 568), textScale: 3),
    );
    screen.notifier
      ..write(PlannerStep.own)
      ..writeQuestion('Was lag hier?', kind: AnswerKind.choice)
      ..toSolution();
    await tester.pumpAndSettle();
    const double keyboard = 240;
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard * 3);
    await tester.pumpAndSettle();
    for (final int i in <int>[0, 1]) {
      await write(SolutionStep.fieldKey(i), 'Antwort $i');
      await tester.ensureVisible(find.byKey(SolutionStep.fieldKey(i)));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(SolutionStep.fieldKey(i))).bottom,
        lessThanOrEqualTo(568 - keyboard),
        reason: 'Feld $i',
      );
      expect(tester.takeException(), isNull);
    }
    await tester.ensureVisible(find.byKey(RallyPlannerPage.nextKey));
    await screen.next();
    expect(screen.at(2).question, isA<OwnQuestion>());
    expect(find.text('Deine Frage'), findsOneWidget);
  });

  testWidgets('Mit Vorlesen: Felder haben Namen, die Vorschau keine Knöpfe', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final PlannerOnScreen screen = await openAt(tester, 2);
    screen.notifier
      ..write(PlannerStep.own)
      ..writeQuestion('Was lag hier?', kind: AnswerKind.choice)
      ..toSolution();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(SolutionStep.fieldKey(0))),
      isSemantics(label: 'Richtige Antwort', isTextField: true),
    );
    await write(SolutionStep.fieldKey(0), 'Ein Schlüssel');
    await write(SolutionStep.fieldKey(1), 'Ein Schuh');
    screen.notifier.show(PlannerStep.preview);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Ein Schlüssel')),
      isSemantics(hasTapAction: false),
    );
    handle.dispose();
  });

  for (final PhoneLook look in <PhoneLook>[
    const PhoneLook(size: Size(320, 568), textScale: 3),
    const PhoneLook(isDark: true),
    PhoneLook.worst,
  ]) {
    testWidgets('Jeder Schritt bleibt lesbar: '
        '${look.language.code}, ${look.textScale}, dunkel ${look.isDark}', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await openAt(tester, 2, look: look);
      await expectReadable(tester);
      screen.notifier.write(PlannerStep.own);
      await expectReadable(tester);
      for (final AnswerKind kind in AnswerKind.values) {
        screen.notifier
          ..write(PlannerStep.own)
          ..writeQuestion('Wie viele Stufen führen hinauf?', kind: kind)
          ..show(PlannerStep.answer);
        await expectReadable(tester);
        screen.notifier.toSolution();
        await expectReadable(tester);
        screen.notifier.show(PlannerStep.preview);
        await expectReadable(tester);
      }
      for (final PlannerStep step in <PlannerStep>[
        PlannerStep.tip,
        PlannerStep.words,
        PlannerStep.note,
        PlannerStep.spot,
        PlannerStep.station,
      ]) {
        screen.notifier.write(step);
        await expectReadable(tester);
      }
    });
  }
}
