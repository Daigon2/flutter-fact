// Der Ablauf des Planers (R14).
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/planner_phone.dart';
import '../support/plans.dart';

void main() {
  late PlannerPhone phone;
  ProviderContainer? running;

  // Erst im Test selbst gestartet, sonst liefe sie an dessen Uhr vorbei.
  ProviderContainer app() {
    if (running case final ProviderContainer container) {
      return container;
    }
    final ProviderContainer container = phone.start();
    addTearDown(container.dispose);
    return running = container;
  }

  /// Beendet die App, das Handy bleibt.
  void quit() {
    running?.dispose();
    running = null;
  }

  RallyPlannerNotifier planner() => app().read(rallyPlannerProvider.notifier);
  RallyPlanner state() => app().read(rallyPlannerProvider);
  DraftEntry entry() => app().read(planDraftProvider(state().key))!;
  RallyPlan plan() => entry().draft.plan;
  List<int> ids() => <int>[
    for (final PlanStation station in plan().stations)
      (station.place as FactPlace).factId,
  ];

  /// Beantwortet alle Fragen bis zur Übersicht.
  Future<void> answerAll({
    PlanOccasion occasion = PlanOccasion.birthday,
    int people = 20,
  }) async {
    await planner().open();
    planner()
      ..chooseOccasion(occasion, titleOf: plainTitleOf)
      ..setPeople(people)
      ..next()
      ..choosePlace(phone.places.first)
      ..chooseAppointment(
        RoundAppointment(DateTime(2027, 5, 15), minuteOfDay: 14 * 60),
      )
      ..next()
      ..next();
  }

  setUp(() async {
    running = null;
    phone = await PlannerPhone.of(town(150));
  });

  testWidgets('Frage für Frage zur fertigen Rallye', (_) async {
    await planner().open();
    expect(state().step, PlannerStep.occasion);
    planner().chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf);
    expect(state().step, PlannerStep.people);
    planner().next();
    expect(plan().settings.people, plannerPeople);
    expect(plan().settings.teamCount, 3);
    planner().choosePlace(phone.places.first);
    expect(state().step, PlannerStep.when);
    planner().next();
    expect(state().step, PlannerStep.duration);
    expect(plan().stations, hasLength(8));
    planner().setDuration(PlanDuration.twoHours);
    expect(plan().stations, hasLength(10));
    planner().next();

    expect(state().step, PlannerStep.overview);
    expect(plan().title, 'Titel birthday');
    expect(plan().start.name, 'Marienplatz');
    // Ein Handy je Team ist die Vorgabe (J241).
    expect(plan().settings.naming, RoundNaming.teams);
    expect(
      RallyPlanCheck(
        plan(),
        factsFor(entry().draft, phone.facts.value),
      ).isPlayable,
      isTrue,
    );
  });

  testWidgets('Der Anlass bestimmt Tempo und Stationen', (_) async {
    await answerAll(occasion: PlanOccasion.kids);
    expect(plan().audience, RallyAudience.kids);
    expect(plan().stations, hasLength(6));
    planner()
      ..edit(PlannerStep.occasion)
      ..chooseOccasion(PlanOccasion.company, titleOf: plainTitleOf);
    expect(state().step, PlannerStep.overview);
    expect(plan().stations, hasLength(8));
    // Der Vorschlag für den Namen wechselt mit, solange ihn niemand anfasst.
    expect(plan().title, 'Titel company');
    planner()
      ..retitle('  Sommerfest ')
      ..edit(PlannerStep.occasion)
      ..chooseOccasion(PlanOccasion.justSo, titleOf: plainTitleOf);
    expect(plan().title, 'Sommerfest');
  });

  testWidgets('zurück führt Frage für Frage zurück, die Antworten bleiben', (
    _,
  ) async {
    await planner().open();
    planner()
      ..chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf)
      ..setPeople(28)
      ..next()
      ..show(PlannerStep.search)
      ..show(PlannerStep.pin);
    expect(planner().back(), isTrue);
    expect(state().step, PlannerStep.search);
    expect(planner().back(), isTrue);
    expect(planner().back(), isTrue);
    expect(state().step, PlannerStep.people);
    expect(plan().settings.people, 28);
    planner().back();
    expect(planner().back(), isFalse);
  });

  group('zu wenig los', () {
    testWidgets('Der Treffpunkt bleibt offen, ein anderer geht', (_) async {
      await planner().open();
      planner()
        ..chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf)
        ..next()
        ..choosePlace(phone.places.last);
      expect(state().step, PlannerStep.place);
      expect(state().refused!.place.name, 'Tierpark');
      expect(state().refused!.stations, 0);
      expect(entry().draft.hasStart, isFalse);
      planner().choosePlace(phone.places.first);
      expect(state().step, PlannerStep.when);
      expect(state().refused, isNull);
    });

    testWidgets('In einer Stadt ohne Fakten auch (T108)', (_) async {
      phone = await PlannerPhone.of(const <PlanFact>[]);
      await planner().open();
      planner()
        ..chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf)
        ..next()
        ..choosePlace(phone.places.first);
      expect(state().refused!.stations, 0);
    });
  });

  testWidgets('Eine andere Stadt: Der Plan gehört dorthin, wo getroffen wird', (
    _,
  ) async {
    phone = await PlannerPhone.of(<PlanFact>[
      ...town(60),
      ...town(60, first: 500, east: 60000, city: const CityId('augsburg')),
    ]);
    await planner().open();
    planner()
      ..chooseOccasion(PlanOccasion.birthday, titleOf: plainTitleOf)
      ..next()
      ..choosePlace(OwnPlace(metersOff(60000, 0), name: 'Rathausplatz'))
      ..next()
      ..next();
    expect(plan().cityId, const CityId('augsburg'));
    expect(ids(), everyElement(greaterThanOrEqualTo(500)));
  });

  testWidgets('T107: umsortieren, entfernen, dazunehmen, tauschen, und alles '
      'wieder zurück', (_) async {
    await answerAll();
    final List<int> before = ids();
    planner().moveStation(1, isEarlier: true);
    expect(ids(), before);
    expect(state().canUndo, isFalse);

    planner()
      ..edit(PlannerStep.stations)
      ..showStation(3)
      ..moveStation(3, isEarlier: true);
    expect(ids(), <int>[before[0], before[2], before[1], ...before.skip(3)]);
    expect(state().station, 2);
    planner().removeStation(2);
    expect(ids(), isNot(contains(before[2])));
    expect(state().step, PlannerStep.stations);

    final StationFact fact = phone.facts.value!.all
        .map((PlanFact f) => f.station)
        .firstWhere((StationFact f) => !before.contains(f.factId));
    planner().addStation(fact);
    expect(ids(), hasLength(before.length));
    expect(ids()[state().station! - 1], fact.factId);

    final StationFact other = phone.facts.value!.all
        .map((PlanFact f) => f.station)
        .lastWhere((StationFact f) => !ids().contains(f.factId));
    planner().swapStation(1, other);
    expect(ids().first, other.factId);

    while (state().canUndo) {
      planner().undo();
    }
    expect(ids(), before);
  });

  testWidgets('Am Regler aus der Übersicht: ein Zurück für alles', (_) async {
    await answerAll();
    final List<int> before = ids();
    planner()
      ..edit(PlannerStep.duration)
      ..setDuration(PlanDuration.twoHours)
      ..setDuration(PlanDuration.threeHours)
      ..next();
    expect(plan().stations, hasLength(14));
    planner().undo();
    expect(ids(), before);
    expect(plan().duration, PlanDuration.ninety);
    expect(state().canUndo, isFalse);
  });

  testWidgets('App zwischendurch zu: Es geht bei derselben Frage weiter', (
    WidgetTester tester,
  ) async {
    await planner().open();
    planner()
      ..chooseOccasion(PlanOccasion.kids, titleOf: plainTitleOf)
      ..setPeople(24)
      ..next();
    final String key = state().key;
    await tester.pump();
    quit();

    await planner().open(key);
    expect(state().step, PlannerStep.place);
    expect(plan().settings.people, 24);
  });

  testWidgets('Speichern, danach geht jede Änderung von selbst hinaus', (
    WidgetTester tester,
  ) async {
    await answerAll();
    await planner().save();
    expect(state().step, PlannerStep.done);
    planner()
      ..edit(PlannerStep.stations)
      ..removeStation(1);
    await tester.pump(planSaveDelay);
    await tester.pump();
    final SavedPlan saved = (await phone.server.list()).single;
    expect(saved.plan, plan());
    expect(saved.version, 2);
    expect(saved.plan.occasion, PlanOccasion.birthday);
    expect(saved.plan.settings.people, 20);
    expect(saved.plan.settings.appointment!.minuteOfDay, 14 * 60);
  });

  testWidgets('Hier geplant, gespeichert, wieder geöffnet: Es bleibt einer', (
    WidgetTester tester,
  ) async {
    await answerAll();
    await planner().save();
    final String id = (await phone.server.list()).single.id.value;
    planner().retitle('Noch schnell anders');

    await planner().open(id);
    expect(plan().title, 'Noch schnell anders');
    expect(app().read(planDraftsProvider), hasLength(1));

    await tester.pump(planSaveDelay);
    await tester.pump();
    await planner().open(id);
    expect(plan().title, 'Noch schnell anders');
    expect(app().read(planDraftsProvider), hasLength(1));
    expect(await phone.server.list(), hasLength(1));
  });

  testWidgets('Ohne Netz: planen geht, gespeichert wird später', (
    WidgetTester tester,
  ) async {
    phone.net.isOffline = true;
    await answerAll();
    await planner().save();
    expect(state().step, PlannerStep.overview);
    expect(entry().state, DraftState.waiting);
    phone.net.isOffline = false;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(await phone.server.list(), hasLength(1));
  });

  testWidgets(
    'Ein gespeicherter Plan ohne Netz, und einer, den es nicht gibt',
    (_) async {
      await answerAll();
      await planner().save();
      final String id = (await phone.server.list()).single.id.value;
      quit();
      phone.net.isOffline = true;
      await planner().open(id);
      expect(state().failure, isA<RallyOffline>());
      phone.net.isOffline = false;
      await planner().open(id);
      expect(state().step, PlannerStep.overview);
      await planner().open('gibt-es-nicht');
      expect(state().failure, isA<PlanNotFound>());
    },
  );

  testWidgets('Eine Geschichte verschwindet nach dem Speichern: Die Station '
      'wird rot, der Ersatz passt', (WidgetTester tester) async {
    await answerAll();
    await planner().save();
    final String id = (await phone.server.list()).single.id.value;
    final int gone = ids()[2];
    quit();
    phone.facts = AsyncData<PlanFacts>(
      PlanFacts(<PlanFact>[
        for (final PlanFact fact in phone.facts.value!.all)
          if (fact.station.factId != gone) fact,
      ]),
    );
    await planner().open(id);
    List<PlanIssue> errors() => <PlanIssue>[
      for (final PlanIssue issue in RallyPlanCheck(
        plan(),
        factsFor(entry().draft, phone.facts.value),
      ).issues)
        if (issue.kind.level == PlanIssueLevel.error) issue,
    ];
    expect(errors(), <PlanIssue>[
      const PlanIssue(PlanIssueKind.factGone, station: 3),
    ]);
    planner().swapStation(
      3,
      phone.facts.value!.all
          .map((PlanFact f) => f.station)
          .firstWhere((StationFact f) => !ids().contains(f.factId)),
    );
    expect(errors(), isEmpty);
    await tester.pump(planSaveDelay);
  });
}
