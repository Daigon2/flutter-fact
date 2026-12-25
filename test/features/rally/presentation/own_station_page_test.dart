/// Eigene Fragen, Stationen ohne Frage und Nachrichten auf der Spielseite
/// (R15, T110 bis T114).
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/widgets/guess_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_answers.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/plans.dart';
import '../support/rally_game.dart';
import '../support/round_page_harness.dart';

final AppStrings de = AppStrings.of(AppLanguage.de);
final AppStrings en = AppStrings.of(AppLanguage.en);

void main() {
  setUpAll(loadAppFonts);

  late InMemoryRallyWorld world;
  late PlannedGame game;
  late RallyPlayer tom;

  setUp(() async {
    world = InMemoryRallyWorld();
    game = PlannedGame(world);
    tom = await game.account('Tom');
  });

  /// Zwei Teams spielen [stations], das erste der Reihe nach.
  Future<List<RallyPlayer>> out(
    List<PlanStation> stations, {
    bool opensOnSite = true,
  }) async {
    final RallyPlans plans = await world.plans(tom.person);
    final SavedPlan plan = await plans.create(
      planOf(stations, city: world.city, opensOnSite: opensOnSite),
      'plan',
    );
    return game.teamsOut(tom, plan);
  }

  final PlanStation last = ownStation(metersOff(0, 900));
  const String story = 'Hier haben sich Lena und Tom kennengelernt.';
  const String note = 'Weiter zum Biergarten, dort wartet Kuchen.';

  testWidgets('T112, T114: Ohne Frage bleibt der Text bis „Weiter“ stehen, die '
      'Nachricht kommt dazu', (WidgetTester tester) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(
        metersOff(0, 200),
        question: null,
        text: story,
        playerNote: note,
      ),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    expect(find.text(story), findsNothing, reason: 'erst dort');
    // E-958: Hier gibt es keine Frage, also verspricht auch niemand eine.
    expect(find.textContaining('Frage'), findsNothing);
    expect(find.textContaining('Sobald ihr weniger als 60 m'), findsOneWidget);
    await page.tap(RoundPageKeys.cannotReach);
    expect(find.textContaining('Dann öffnet die Station selbst'), findsOne);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await page.reportArrival();
    expect(find.text(story), findsOneWidget);
    expect(find.text(note), findsOneWidget);
    expect(find.text(de.text('rally.visit.body')), findsOneWidget);
    expect(find.byKey(testAnswerField), findsNothing);
    expect(find.textContaining('fact '), findsNothing, reason: 'eigener Ort');

    await page.tap(RoundPageKeys.next);
    expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
    expect(find.textContaining('Die Frage öffnet sich'), findsOneWidget);
    await page.tap(RoundPageKeys.score);
    expect(find.text(de.text('rally.score.visited')), findsOneWidget);
    await page.close();
  });

  testWidgets('Ohne Netz geht es ohne Frage weiter, und die Nachricht kommt '
      'nach', (WidgetTester tester) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(
        metersOff(0, 200),
        question: null,
        text: story,
        playerNote: note,
      ),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    one.fake.isOnline = false;
    await page.reportArrival();
    expect(find.text(story), findsOneWidget);
    expect(find.text(note), findsNothing);
    await page.tap(RoundPageKeys.next);
    expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);

    one.fake.isOnline = true;
    await page.phone.actions.sendWaiting();
    await tester.pumpAndSettle();
    expect(
      find.text(de.text('rally.late.note', params: <String, String>{'n': '1'})),
      findsOneWidget,
    );
    await page.tapOn(find.text(de.text('rally.late.read')));
    expect(find.text(note), findsOneWidget);
    await page.tap(RoundPageKeys.next);
    expect(find.text(de.text('rally.late.read')), findsNothing);
    await page.close();
  });

  testWidgets('Eine ausgelassene Station gibt ihre Nachricht trotzdem her', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200), playerNote: note),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    await page.tap(RoundPageKeys.cannotReach);
    await page.tap(RoundPageKeys.skip);
    await page.tap(RoundPageKeys.confirm);
    expect(find.text(note), findsNothing);
    await page.tapOn(find.text(de.text('rally.late.read')));
    expect(find.text(note), findsOneWidget);
    expect(find.text(de.text('rally.score.skipped')), findsOneWidget);
    await page.close();
  });

  testWidgets('T110: Falsch sagt, wann man es erfährt, nie die Lösung', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200), text: story, playerNote: note),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    await page.reportArrival();
    expect(find.text(story), findsOneWidget);
    expect(find.text(simpleQuestion.question), findsOneWidget);
    await page.send('Kamel');
    await page.send('Dromedar');
    expect(find.text(de.text('rally.play.r.wrong')), findsOneWidget);
    expect(find.text(de.text('rally.own.later')), findsOneWidget);
    expect(find.text(note), findsOneWidget);
    expect(find.textContaining('Schild'), findsNothing);
    expect(find.text(de.text('rally.answer.inFact')), findsNothing);
    await page.close();
  });

  testWidgets('T110: Eine Zahl hat ihr eigenes Feld, ein Wort geht nicht '
      'hinaus', (WidgetTester tester) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(
        metersOff(0, 200),
        question: const OwnQuestion(
          question: 'Wie alt wird Lena?',
          solution: NumberSolution(PlanNumber.whole(40)),
        ),
      ),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    await page.reportArrival();
    await tester.enterText(find.byKey(GuessField.inputKey), '40');
    await tester.pumpAndSettle();
    // Der Zusatz „nur ein Tipp“ gehört zur Schätzfrage.
    expect(find.text(de.text('rally.guess.rule')), findsNothing);
    await page.tap(RoundPageKeys.send);
    expect(find.text(de.text('rally.play.r.correct')), findsOneWidget);
    expect(find.text(de.text('rally.own.later')), findsNothing);
    await page.close();
  });

  testWidgets('Überall offen: gleich die Frage, mit dem Weg daneben', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200)),
      ownStation(metersOff(0, 500), question: null, text: story),
      last,
    ], opensOnSite: false)).first;
    final PagePhone page = await PagePhone.open(tester, one);
    expect(find.byKey(RoundPageKeys.cannotReach), findsNothing);
    expect(find.text(de.text('rally.play.q.arrived')), findsNothing);
    await page.tap(RoundPageKeys.maps);
    expect(page.openedMaps, hasLength(1));
    await page.send('ein Schild');
    await page.tap(RoundPageKeys.next);
    // Ohne Frage: lesen und weiter.
    expect(find.text(story), findsOneWidget);
    await page.tap(RoundPageKeys.next);
    expect(find.text(simpleQuestion.question), findsOneWidget);
    expect(
      (await one.look()).stations[1].state,
      StationState.visited,
      reason: '„Weiter“ meldet die Station',
    );
    await page.close();
  });

  testWidgets('T111: Wer Englisch liest, erfährt, warum da Deutsch steht', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200)),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(
      tester,
      one,
      language: AppLanguage.en,
    );
    await page.reportArrival();
    expect(find.text(en.text('rally.own.writtenInGerman')), findsOneWidget);
    await page.close();
  });

  testWidgets('Melden kann jedes Team, nur nicht, wer es geschrieben hat', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200)),
      last,
    ])).first;
    final PagePhone page = await PagePhone.open(tester, one);
    await page.reportArrival();
    await page.tap(OwnTextsFooter.reportKey);
    expect(page.reportedStations, <int>[1]);
    await page.close();
  });

  testWidgets('Nach dem Ende steht bei eigenen Fragen, was richtig war', (
    WidgetTester tester,
  ) async {
    final RallyPlayer one = (await out(<PlanStation>[
      ownStation(metersOff(0, 200)),
      ownStation(metersOff(0, 500), question: null, text: story),
      last,
    ])).first;
    await one.arrive(1);
    for (int attempt = 1; attempt <= 2; attempt++) {
      await one.act(
        AnswerStation(1, attempt: attempt, languageCode: 'de', answer: 'Kamel'),
      );
    }
    await one.arrive(2);
    await tom.closeRally();
    final PagePhone page = await PagePhone.open(tester, one);
    final String solution = de.text(
      'rally.own.solution',
      params: <String, String>{'answer': 'ein Schild'},
    );
    expect(find.text(solution), findsNWidgets(2));
    expect(find.text(de.text('rally.result.noQuestion')), findsOneWidget);
    expect(find.text(de.text('rally.result.noSolutions')), findsNothing);
    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget, reason: 'ohne Frage zählt nicht');

    await page.tap(RoundAnswers.rowKey(1));
    expect(find.text(solution), findsOneWidget);
    await page.tap(RoundPageKeys.next);
    await page.tap(RoundAnswers.rowKey(2));
    expect(find.text(story), findsOneWidget);
    await page.close();
  });

  for (final bool isDark in <bool>[false, true]) {
    testWidgets('Klein, mit großer Schrift, ${isDark ? 'dunkel' : 'hell'}', (
      WidgetTester tester,
    ) async {
      final String long = 'Donaudampfschifffahrtsgesellschaft ' * 14;
      final RallyPlayer one = (await out(<PlanStation>[
        ownStation(
          metersOff(0, 200),
          text: long.substring(0, 480),
          playerNote: long.substring(0, 290),
        ),
        ownStation(
          metersOff(0, 500),
          question: null,
          text: story,
          playerNote: note,
        ),
        last,
      ])).first;
      final PagePhone page = await PagePhone.open(
        tester,
        one,
        size: const Size(320, 568),
        textScale: 3,
        theme: isDark ? FactTheme.dark() : null,
      );
      await page.reportArrival();
      await expectMeetsGuidelines(tester);
      await page.send('ein Schild');
      await expectMeetsGuidelines(tester);
      await page.tap(RoundPageKeys.next);
      await page.reportArrival();
      await expectMeetsGuidelines(tester);
      await page.close();
    });
  }
}
