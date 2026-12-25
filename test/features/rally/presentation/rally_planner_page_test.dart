import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_overview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_station_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/planner_page.dart';
import '../support/planner_phone.dart';
import '../support/plans.dart';
import '../support/rally_page.dart';

void main() {
  testWidgets(
    'Fünf Fragen, dann steht der Vorschlag und lässt sich speichern',
    (WidgetTester tester) async {
      final PlannerPhone phone = await PlannerPhone.of(town(60));
      final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);

      expect(find.text('Was ist der Anlass?'), findsOneWidget);
      await screen.tap(OccasionQuestion.keyOf(PlanOccasion.company));
      expect(find.text('Wie viele kommen?'), findsOneWidget);
      expect(
        find.text(
          '3 Teams mit je 4 Leuten. Genau musst du es noch nicht wissen.',
        ),
        findsOneWidget,
      );
      await screen.next();
      expect(find.text('Wo trefft ihr euch?'), findsOneWidget);
      await screen.tap(
        PlaceQuestion.keyOf(const OwnPlace(planStart, name: 'Marienplatz')),
      );
      await screen.tap(WhenQuestion.dayKey(1));
      await screen.next();
      expect(find.text('Wie lange soll es dauern?'), findsOneWidget);
      expect(
        screen.sheet,
        isNotNull,
        reason: 'Die Karte weiß, wo sie frei ist.',
      );
      await screen.next();

      expect(screen.planner.step, PlannerStep.overview);
      expect(find.text('Teamrallye'), findsWidgets);
      expect(find.text('12, in 3 Teams'), findsOneWidget);
      expect(find.text('Marienplatz'), findsOneWidget);
      expect(find.textContaining('zu Fuß, rund'), findsOneWidget);

      await screen.next();
      expect(find.text('Deine Rallye steht'), findsOneWidget);
      expect((await phone.server.list()).single.plan, screen.draft.plan);

      await screen.next();
      expect(screen.invited, <PlanId>[screen.draft.base!.id]);
    },
  );

  testWidgets(
    'Zu zweit gibt es keine Teams, dafür den Weg zur schnellen Runde',
    (WidgetTester tester) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
      );
      await screen.tap(OccasionQuestion.keyOf(PlanOccasion.justSo));

      screen.app.read(rallyPlannerProvider.notifier).setPeople(3);
      await tester.pumpAndSettle();
      await screen.next();
      expect(screen.planner.step, PlannerStep.people, reason: 'Zu wenige.');

      await screen.tap(PeopleQuestion.quickKey);
      expect(screen.quickRounds, 1);

      screen.app.read(rallyPlannerProvider.notifier).setPeople(60);
      await tester.pumpAndSettle();
      expect(find.textContaining('Mehr als 60 Leute'), findsOneWidget);
    },
  );

  testWidgets('Woanders: suchen, sonst auf der Karte zeigen', (
    WidgetTester tester,
  ) async {
    final PlannerOnScreen screen = await PlannerOnScreen.open(
      tester,
      await PlannerPhone.of(town(60)),
    );
    await screen.tap(OccasionQuestion.keyOf(PlanOccasion.justSo));
    await screen.next();
    await screen.tap(PlaceQuestion.elsewhereKey);
    await screen.tap(PlannerOnScreen.pinRowKey);
    expect(find.textContaining('Hier gibt es genug Stationen'), findsOneWidget);

    FakeMap()
      ..picker = screen.picker!
      ..moveTo(metersOff(9000, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('zu wenige Stationen'), findsOneWidget);
    await screen.tap(PlannerOnScreen.pinHereKey);
    expect(find.text('Zu wenig los hier'), findsOneWidget);
    expect(screen.picker, isNull, reason: 'Die Fahne ist wieder weg.');

    await screen.tap(PlaceQuestion.elsewhereKey);
    await screen.tap(PlannerOnScreen.searchHitKey);
    expect(screen.planner.step, PlannerStep.when);
    expect(screen.draft.plan.start, foundPlace);
  });

  testWidgets('T108: Eine Stadt ohne Geschichten sagt es und zeigt den Weg '
      'woandershin', (WidgetTester tester) async {
    final PlannerPhone phone = await PlannerPhone.of(const <PlanFact>[])
      ..places = const <OwnPlace>[];
    final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
    await screen.tap(OccasionQuestion.keyOf(PlanOccasion.justSo));
    await screen.next();

    expect(find.text('Hier gibt es noch keine Stationen'), findsOneWidget);
    expect(find.byKey(PlaceQuestion.elsewhereKey), findsOneWidget);
    await screen.tap(PlaceQuestion.elsewhereKey);
    await screen.tap(PlannerOnScreen.searchHitKey);
    expect(
      find.textContaining('Rund um Sendlinger Straße 8 gibt es noch keine'),
      findsOneWidget,
    );
  });

  testWidgets('Ohne Netz beim ersten Start: Die Seite sagt, was fehlt', (
    WidgetTester tester,
  ) async {
    final PlannerPhone phone = await PlannerPhone.of(town(60))
      ..places = const <OwnPlace>[]
      ..facts = const AsyncError<PlanFacts>('weg', StackTrace.empty);
    final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
    await screen.tap(OccasionQuestion.keyOf(PlanOccasion.justSo));
    await screen.next();
    expect(find.textContaining('nicht zu erreichen'), findsOneWidget);

    await screen.tap(PlaceQuestion.elsewhereKey);
    await screen.tap(PlannerOnScreen.searchHitKey);
    await screen.next();
    expect(find.textContaining('nicht zu erreichen'), findsOneWidget);
    await screen.next();
    expect(screen.planner.step, PlannerStep.duration);
  });

  group('In der Übersicht', () {
    testWidgets('führt jede Zeile zu ihrer Frage und zurück', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
      );
      await screen.answerAll();
      for (final PlannerStep step in <PlannerStep>[
        PlannerStep.stations,
        PlannerStep.place,
        PlannerStep.when,
        PlannerStep.people,
        PlannerStep.duration,
        PlannerStep.occasion,
        PlannerStep.phones,
        PlannerStep.title,
      ]) {
        await screen.edit(step);
        expect(screen.planner.step, step);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(screen.planner.step, PlannerStep.overview);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(screen.closed, 1);
    });

    testWidgets('lässt sich die Rallye umbenennen und die Teams ändern', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
      );
      await screen.answerAll();
      await screen.edit(PlannerStep.title);
      await tester.enterText(find.byKey(RallyPlannerPage.titleKey), '   ');
      await tester.pumpAndSettle();
      await screen.next();
      expect(screen.planner.step, PlannerStep.title);
      await tester.enterText(
        find.byKey(RallyPlannerPage.titleKey),
        'Omas Achtzigster',
      );
      await tester.pumpAndSettle();
      await screen.next();
      expect(screen.draft.plan.title, 'Omas Achtzigster');

      await screen.edit(PlannerStep.people);
      await screen.tap(TeamsQuestion.countKey(4));
      await screen.next();
      expect(find.text('12, in 4 Teams'), findsOneWidget);
    });

    testWidgets('zählt sie die Teams auch auf Englisch richtig', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(80)),
        look: const PhoneLook(language: AppLanguage.en),
      );
      await screen.tap(OccasionQuestion.keyOf(PlanOccasion.birthday));
      expect(find.textContaining('3 teams of 4.'), findsOneWidget);
      await screen.next();
      await screen.tap(
        PlaceQuestion.keyOf(const OwnPlace(planStart, name: 'Marienplatz')),
      );
      await screen.next();
      await screen.next();
      expect(find.text('12, in 3 teams'), findsOneWidget);
    });

    testWidgets('führt ein Hinweis dorthin, wo er sich beheben lässt', (
      WidgetTester tester,
    ) async {
      final PlannerPhone phone = await PlannerPhone.of(town(60));
      final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
      await screen.answerAll();
      final int gone = screen.stations[2];
      await screen.next();
      phone.learn(<PlanFact>[
        for (final PlanFact fact in town(60))
          if (fact.station.factId != gone) fact,
      ]);
      screen.app.invalidate(planFactsProvider);
      screen.app.read(rallyPlannerProvider.notifier).show(PlannerStep.overview);
      await tester.pumpAndSettle();

      expect(
        find.text('Die Geschichte an Station 3 gibt es nicht mehr.'),
        findsOneWidget,
      );
      expect(
        find.text('Bevor du einlädst, muss das noch passen.'),
        findsOneWidget,
      );
      await screen.next();
      expect(screen.invited, isEmpty);

      await screen.tap(
        PlannerOverview.issueKey(
          const PlanIssue(PlanIssueKind.factGone, station: 3),
        ),
      );
      expect(find.textContaining('gibt es nicht mehr'), findsOneWidget);
      await screen.tap(StationView.swapKey);
      final StationChoices choices = tester.widget(find.byType(StationChoices));
      await screen.tap(
        StationChoices.keyOf(
          plannerSwaps(
            3,
            choices.plan,
            choices.facts,
            phone.facts.value,
          ).first.factId,
        ),
      );
      expect(screen.stations, isNot(contains(gone)));
      await tester.pump(planSaveDelay);
      await tester.pumpAndSettle();
      expect(
        (await phone.server.list()).single.plan,
        screen.draft.plan,
        reason: 'Der Tausch ging von selbst hinaus.',
      );
    });
  });

  group('Stationen', () {
    testWidgets('T107: Knöpfe und Vorlesehilfe sortieren gleich um', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
      );
      await screen.answerAll();
      await screen.edit(PlannerStep.stations);
      final List<int> before = screen.stations;

      // Unter dem Finger verrutscht nichts, sonst träfe der zweite schnelle
      // Tipp eine andere Station (P146).
      await tester.ensureVisible(
        find.byKey(StationsList.moveKey(2, isEarlier: true)),
      );
      await tester.pumpAndSettle();
      Color undoInk() => tester
          .renderObject<RenderParagraph>(
            find
                .descendant(
                  of: find.byKey(PlannerOverview.undoKey),
                  matching: find.byType(RichText),
                )
                .last,
          )
          .text
          .style!
          .color!;
      expect(undoInk().a, lessThan(0.6), reason: 'Noch gesperrt, also grau.');
      final double top = tester
          .getTopLeft(find.byKey(StationsList.rowKey(1)))
          .dy;
      await screen.tap(StationsList.moveKey(2, isEarlier: true));
      expect(tester.getTopLeft(find.byKey(StationsList.rowKey(1))).dy, top);
      expect(undoInk().a, 1);
      final List<int> after = <int>[before[1], before[0], ...before.skip(2)];
      expect(screen.stations, after);
      expect(
        find.descendant(
          of: find.byKey(StationsList.rowKey(1)),
          matching: find.text('Ort ${before[1]}'),
        ),
        findsOneWidget,
      );

      await screen.tap(PlannerOverview.undoKey);
      expect(screen.stations, before);

      final SemanticsNode row = tester.getSemantics(
        find
            .descendant(
              of: find.byKey(StationsList.rowKey(2)),
              matching: find.bySemanticsLabel(RegExp('^Station 2, ')),
            )
            .first,
      );
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: row.id,
          viewId: tester.view.viewId,
          arguments: CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Früher dran'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(screen.stations, after);
      handle.dispose();
    });

    testWidgets('J260: dazunehmen und tauschen zeigen Anreißer und Kategorie', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
      );
      await screen.answerAll();
      final int count = screen.stations.length;
      await screen.edit(PlannerStep.stations);
      await screen.tap(StationsList.addKey);
      expect(find.textContaining('von eurem Weg'), findsWidgets);

      await tapRound(tester, find.byType(StepChoice).first);
      expect(screen.stations, hasLength(count + 1));
      expect(screen.planner.step, PlannerStep.station);
      expect(find.text('Frage von FACT'), findsOneWidget);

      await screen.tap(StationView.removeKey);
      expect(screen.stations, hasLength(count));
      expect(screen.planner.step, PlannerStep.stations);
    });
  });

  group('Speichern', () {
    testWidgets('Als Gast: Es fragt nach dem Konto, nichts geht verloren', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60), isGuest: true),
      );
      await screen.answerAll();
      await screen.next();
      expect(find.text('Dafür brauchst du ein Konto'), findsOneWidget);
      await screen.tap(PlanStateNotice.signInKey);
      expect(screen.signIns, 1);
    });

    testWidgets('Ohne Netz steht da, dass alles auf dem Handy liegt', (
      WidgetTester tester,
    ) async {
      final PlannerPhone phone = await PlannerPhone.of(town(60));
      phone.net.isOffline = true;
      final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
      await screen.answerAll();
      await screen.next();
      expect(find.text('Kein Netz'), findsOneWidget);
      expect(screen.planner.step, PlannerStep.overview);
    });

    for (final (String name, Key answer, bool isMine) in <(String, Key, bool)>[
      ('Meine als Kopie', PlanStateNotice.keepKey, true),
      ('Die andere', PlanStateNotice.dropKey, false),
    ]) {
      testWidgets('Auf dem Tablet geändert: $name', (
        WidgetTester tester,
      ) async {
        final PlannerPhone phone = await PlannerPhone.of(town(60));
        final PlannerOnScreen screen = await PlannerOnScreen.open(
          tester,
          phone,
        );
        await screen.answerAll();
        await screen.next();
        final SavedPlan saved = (await phone.server.list()).single;
        await phone.server.save(
          saved.id,
          saved.plan.copyWith(title: 'Vom Tablet'),
          'tablet',
          basedOn: saved.version,
        );
        screen.app.read(rallyPlannerProvider.notifier).retitle('Vom Handy');
        await tester.pump(planSaveDelay);
        await tester.pumpAndSettle();
        expect(find.text('Woanders geändert'), findsOneWidget);

        await screen.tap(answer);
        await tester.pumpAndSettle();
        expect(
          <String>{
            for (final SavedPlan plan in await phone.server.list())
              plan.plan.title,
          },
          <String>{'Vom Tablet', if (isMine) 'Vom Handy (Kopie)'},
        );
        expect(
          screen.draft.plan.title,
          isMine ? 'Vom Handy (Kopie)' : 'Vom Tablet',
        );
        expect(find.text('Woanders geändert'), findsNothing);
      });
    }

    group('J338: ein anderer Treffpunkt', () {
      final Key isartor = PlaceQuestion.keyOf(
        OwnPlace(metersOff(600, 200), name: 'Isartor'),
      );
      const String question = 'Neuen Weg suchen?';

      Future<PlannerOnScreen> saved(WidgetTester tester) async {
        final PlannerOnScreen screen = await PlannerOnScreen.open(
          tester,
          await PlannerPhone.of(town(60)),
        );
        await screen.answerAll();
        await screen.next();
        screen.app
            .read(rallyPlannerProvider.notifier)
            .show(PlannerStep.overview);
        await tester.pumpAndSettle();
        await screen.edit(PlannerStep.place);
        return screen;
      }

      testWidgets('fragt beim gespeicherten Weg vorher', (
        WidgetTester tester,
      ) async {
        final PlannerOnScreen screen = await saved(tester);
        final RallyPlan before = screen.draft.plan;

        await screen.tap(isartor);
        expect(find.text(question), findsOneWidget);
        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();
        expect(screen.draft.plan, before);
        expect(screen.planner.step, PlannerStep.place);

        await screen.tap(isartor);
        await tester.tap(find.byKey(confirmRoundKey));
        await tester.pumpAndSettle();
        expect(screen.draft.plan.start.name, 'Isartor');
        expect(screen.draft.plan.stations, isNot(before.stations));
        expect(screen.planner.step, PlannerStep.overview);

        await screen.tap(PlannerOverview.undoKey);
        expect(screen.draft.plan, before);
      });

      testWidgets('auch nach der Suche und mit der Fahne', (
        WidgetTester tester,
      ) async {
        final PlannerOnScreen screen = await saved(tester);
        await screen.tap(PlaceQuestion.elsewhereKey);
        await screen.tap(PlannerOnScreen.searchHitKey);
        expect(find.text(question), findsOneWidget);
        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();

        await screen.tap(PlannerOnScreen.pinRowKey);
        FakeMap()
          ..picker = screen.picker!
          ..moveTo(metersOff(500, 300));
        await tester.pumpAndSettle();
        await screen.tap(PlannerOnScreen.pinHereKey);
        expect(find.text(question), findsOneWidget);
      });

      testWidgets('fragt nicht, wenn der Weg bleibt, wie er ist', (
        WidgetTester tester,
      ) async {
        final PlannerOnScreen screen = await saved(tester);
        final RallyPlan before = screen.draft.plan;
        await screen.tap(
          PlaceQuestion.keyOf(const OwnPlace(planStart, name: 'Marienplatz')),
        );
        expect(find.text(question), findsNothing);
        expect(screen.draft.plan, before);

        await screen.edit(PlannerStep.place);
        await screen.tap(
          PlaceQuestion.keyOf(OwnPlace(metersOff(9000, 0), name: 'Tierpark')),
        );
        expect(find.text(question), findsNothing);
        expect(find.text('Zu wenig los hier'), findsOneWidget);
      });

      testWidgets('fragt nicht, solange nichts gespeichert ist', (
        WidgetTester tester,
      ) async {
        final PlannerOnScreen screen = await PlannerOnScreen.open(
          tester,
          await PlannerPhone.of(town(60)),
        );
        await screen.answerAll();
        await screen.edit(PlannerStep.place);
        await screen.tap(isartor);
        expect(find.text(question), findsNothing);
        expect(screen.draft.plan.start.name, 'Isartor');
      });
    });

    testWidgets('Kopieren und löschen', (WidgetTester tester) async {
      final PlannerPhone phone = await PlannerPhone.of(town(60));
      final PlannerOnScreen screen = await PlannerOnScreen.open(tester, phone);
      await screen.answerAll();
      await screen.next();
      screen.app.read(rallyPlannerProvider.notifier).show(PlannerStep.overview);
      await tester.pumpAndSettle();
      await screen.tap(PlannerOverview.copyKey);
      expect(screen.draft.plan.title, 'Geburtstagsrallye (Kopie)');
      expect(await phone.server.list(), hasLength(2));

      await screen.tap(PlannerOverview.deleteKey);
      await tester.tap(find.byKey(confirmRoundKey));
      await tester.pumpAndSettle();
      expect(
        (await phone.server.list()).single.plan.title,
        'Geburtstagsrallye',
      );
      expect(screen.closed, 1);
    });
  });

  testWidgets('Ein gelöschter Plan sagt es, statt leer zu bleiben', (
    WidgetTester tester,
  ) async {
    await PlannerOnScreen.open(
      tester,
      await PlannerPhone.of(town(60)),
      planKey: '00000000-0000-4000-8000-000000000001',
    );
    expect(find.text('Diese Rallye gibt es nicht mehr'), findsOneWidget);
  });

  for (final PhoneLook look in <PhoneLook>[
    const PhoneLook(size: Size(320, 568), textScale: 3),
    PhoneLook.worst,
  ]) {
    testWidgets('T84 mit ${look.language.code}: Jede Frage bleibt lesbar', (
      WidgetTester tester,
    ) async {
      final PlannerOnScreen screen = await PlannerOnScreen.open(
        tester,
        await PlannerPhone.of(town(60)),
        look: look,
      );
      await expectReadable(tester);
      await screen.tap(OccasionQuestion.keyOf(PlanOccasion.bachelorParty));
      await expectReadable(tester);
      await screen.next();
      await expectReadable(tester);
      await screen.tap(
        PlaceQuestion.keyOf(const OwnPlace(planStart, name: 'Marienplatz')),
      );
      await screen.tap(WhenQuestion.dayKey(1));
      await screen.next();
      await expectReadable(tester);
      await screen.next();
      await expectReadable(tester);
      final RallyPlannerNotifier planner = screen.app.read(
        rallyPlannerProvider.notifier,
      );
      for (final PlannerStep step in <PlannerStep>[
        PlannerStep.people,
        PlannerStep.title,
        PlannerStep.phones,
        PlannerStep.stations,
        PlannerStep.add,
        PlannerStep.done,
      ]) {
        planner.edit(step);
        await expectReadable(tester);
      }
      planner.showStation(2);
      await expectReadable(tester);
      planner.show(PlannerStep.swap);
      await expectReadable(tester);
    });
  }
}
