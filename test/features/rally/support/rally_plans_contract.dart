/// Der Vertrag der Rallyepläne (Stufe 2, `nv1-rallye-faelle.md` 2.11). Läuft
/// gegen die Attrappe und ab R19 gegen die lokale Datenbank.
library;

import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_replacements.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planned_game.dart';
import 'plans.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void rallyPlansContract(FutureOr<PlanWorld> Function() world) {
  late PlanWorld w;
  late Person anna;
  late RallyPlans plans;

  setUp(() async {
    w = await world();
    anna = Person.account('Anna');
    plans = await w.plans(anna);
  });

  RallyPlan planWith(List<PlanStation> stations, {String title = 'Samstag'}) =>
      planOf(stations, title: title, city: w.city);

  RallyPlan titled(String title) =>
      planWith(<PlanStation>[ownStation(metersOff(0, 200))], title: title);

  Future<RallyPlan> withFacts(int count) async => planWith(<PlanStation>[
    for (final TestStation station in await w.stations(count))
      PlanStation(
        place: FactPlace(station.factId),
        question: FactQuestion(station.puzzleId),
      ),
  ]);

  Future<SavedPlan> create(RallyPlan plan) =>
      plans.create(plan, newOperationId());

  List<PlanIssue> errorsOf(SavedPlan saved) => <PlanIssue>[
    for (final PlanIssue issue in RallyPlanCheck(
      saved.plan,
      saved.factOf,
    ).issues)
      if (issue.kind.level == PlanIssueLevel.error) issue,
  ];

  test('was gespeichert ist, steht auf dem zweiten Gerät, samt eigener '
      'Lösungen', () async {
    final RallyPlan plan = planOf(
      <PlanStation>[
        ownStation(
          metersOff(0, 200),
          question: const OwnQuestion(
            question: 'Wie viele Fenster?',
            hint: 'Zähl die Reihen.',
            explanation: 'Zwölf Reihen.',
            solution: NumberSolution(
              PlanNumber.whole(128),
              tolerance: PlanNumber.thousandths(2500),
            ),
          ),
          text: 'Schaut hoch.',
          playerNote: 'Weiter zum Fluss.',
        ),
        ownStation(
          metersOff(0, 400),
          question: const OwnQuestion(
            question: 'Welche Farbe?',
            solution: ChoiceSolution(<String>['rot', 'blau'], correct: 1),
          ),
        ),
        ownStation(metersOff(0, 600), question: estimateQuestion),
        ownStation(metersOff(0, 800), question: null, text: 'Pause.'),
      ],
      finish: metersOff(300, 0),
      audience: RallyAudience.kids,
      teams: 3,
      limit: const Duration(minutes: 120),
      city: w.city,
    );
    final SavedPlan saved = await create(plan);
    expect(saved.version, 1);
    expect(saved.plan, plan);

    final RallyPlans second = await w.plans(anna);
    expect((await second.read(saved.id)).plan, plan);
    expect((await second.list()).single.plan, plan);
  });

  test('zuletzt gespeicherte zuerst', () async {
    final SavedPlan first = await create(titled('Eins'));
    await create(titled('Zwei'));
    await plans.save(
      first.id,
      titled('Eins neu'),
      newOperationId(),
      basedOn: first.version,
    );
    expect((await plans.list()).map((SavedPlan p) => p.plan.title), <String>[
      'Eins neu',
      'Zwei',
    ]);
  });

  test('T101: ein archivierter Fakt ist rot und bekommt Ersatz', () async {
    final List<TestStation> stations = await w.stations(3);
    final SavedPlan saved = await create(
      planWith(<PlanStation>[
        for (final TestStation station in stations)
          PlanStation(
            place: FactPlace(station.factId),
            question: FactQuestion(station.puzzleId),
          ),
      ]),
    );
    expect(errorsOf(saved), isEmpty);
    expect(saved.facts, hasLength(3));

    await w.archiveFactOf(stations[1]);
    final SavedPlan opened = await plans.read(saved.id);
    expect(errorsOf(opened), const <PlanIssue>[
      PlanIssue(PlanIssueKind.factGone, station: 2),
    ]);
    expect(opened.plan, saved.plan, reason: 'der Plan selbst bleibt');

    // Kandidaten kennt in der App die Karte. Hier ein zweiter Plan.
    final List<StationFact> others = (await create(
      planWith(<PlanStation>[
        for (final TestStation station in await w.stations(4, legMeters: 190))
          PlanStation(place: FactPlace(station.factId)),
      ]),
    )).facts;
    final List<StationFact> offered = replacementsFor(
      2,
      plan: opened.plan,
      facts: opened.factOf,
      candidates: others,
    );
    // Alt lag bei 300 m. Neue stehen bei 190, 380, 570 und 760 m.
    expect(offered, <StationFact>[others[1], others[0], others[2]]);

    // Der rote Plan lässt sich weiter speichern.
    await plans.save(
      opened.id,
      planWith(opened.plan.stations, title: 'Neuer Titel'),
      newOperationId(),
      basedOn: opened.version,
    );
  });

  test('T101: ein geändertes Rätsel zeigt die neue Fassung, ohne '
      'Meldung', () async {
    final TestStation station = (await w.stations(1)).single;
    final SavedPlan saved = await create(
      planWith(<PlanStation>[
        PlanStation(
          place: FactPlace(station.factId),
          question: FactQuestion(station.puzzleId),
        ),
      ]),
    );
    await w.revisePuzzleOf(station, question: 'Neu gefragt?');
    final SavedPlan opened = await plans.read(saved.id);
    expect(
      opened.factOf(station.factId)!.puzzle(station.puzzleId)!.question,
      'Neu gefragt?',
    );
    expect(opened.factOf(station.factId)!.puzzles, hasLength(1));
    expect(errorsOf(opened), isEmpty);
    expect(opened.version, saved.version);
  });

  test('T102: zwei Geräte speichern, keine Änderung geht verloren', () async {
    final SavedPlan start = await create(titled('Start'));
    final RallyPlans second = await w.plans(anna);
    final SavedPlan theirs = await second.save(
      start.id,
      titled('Vom Tablet'),
      newOperationId(),
      basedOn: start.version,
    );
    expect(theirs.version, greaterThan(start.version));

    await expectLater(
      plans.save(
        start.id,
        titled('Vom Handy'),
        newOperationId(),
        basedOn: start.version,
      ),
      throwsA(isA<PlanConflict>()),
    );
    expect((await plans.read(start.id)).plan.title, 'Vom Tablet');

    // Die beiden Wege aus der Rückfrage: die eigene als Kopie …
    await create(titled('Vom Handy'));
    // … oder auf der anderen weiter.
    await plans.save(
      start.id,
      titled('Beides'),
      newOperationId(),
      basedOn: theirs.version,
    );
    expect((await second.list()).map((SavedPlan p) => p.plan.title), <String>[
      'Beides',
      'Vom Handy',
    ]);
  });

  test('T102: beide zugleich, genau eines gewinnt', () async {
    final SavedPlan start = await create(titled('Start'));
    final RallyPlans second = await w.plans(anna);
    Future<bool> tries(RallyPlans device, String title) async {
      try {
        await device.save(
          start.id,
          titled(title),
          newOperationId(),
          basedOn: start.version,
        );
        return true;
      } on PlanConflict {
        return false;
      }
    }

    final List<bool> won = await Future.wait(<Future<bool>>[
      tries(plans, 'Handy'),
      tries(second, 'Tablet'),
    ]);
    expect(won.where((bool each) => each), hasLength(1));
    expect(
      (await plans.read(start.id)).plan.title,
      won.first ? 'Handy' : 'Tablet',
    );
  });

  test('T103: 50 Pläne, der 51. geht nicht, ein gelöschter macht '
      'Platz', () async {
    for (int i = 1; i <= PlanRules.maxPlans; i++) {
      await create(titled('Plan $i'));
    }
    final List<SavedPlan> all = await plans.list();
    expect(all, hasLength(PlanRules.maxPlans));
    await expectLater(create(titled('Noch einer')), throwsA(isA<PlanLimit>()));
    // Duplizieren ist Anlegen mit demselben Inhalt.
    await expectLater(create(all.first.plan), throwsA(isA<PlanLimit>()));
    await plans.save(
      all.first.id,
      titled('Ändern geht'),
      newOperationId(),
      basedOn: all.first.version,
    );
    await plans.delete(all.last.id, newOperationId());
    await create(all.first.plan);
    expect(await plans.list(), hasLength(PlanRules.maxPlans));

    // Die Grenze gilt je Konto.
    final RallyPlans ben = await w.plans(Person.account('Ben'));
    await ben.create(titled('Bens'), newOperationId());
  });

  test('T104: ein fremder Plan ist nicht da', () async {
    final SavedPlan annas = await create(titled('Geheim'));
    final RallyPlans ben = await w.plans(Person.account('Ben'));
    expect(await ben.list(), isEmpty);
    await expectLater(ben.read(annas.id), throwsA(isA<PlanNotFound>()));
    await expectLater(
      ben.save(
        annas.id,
        titled('Gekapert'),
        newOperationId(),
        basedOn: annas.version,
      ),
      throwsA(isA<PlanNotFound>()),
    );
    await expectLater(
      // Mit falscher Fassung dieselbe Antwort: Sie verriete sonst den Plan.
      ben.save(annas.id, titled('Gekapert'), newOperationId(), basedOn: 99),
      throwsA(isA<PlanNotFound>()),
    );
    await expectLater(
      ben.delete(annas.id, newOperationId()),
      throwsA(isA<PlanNotFound>()),
    );
    expect((await plans.read(annas.id)).plan.title, 'Geheim');
  });

  test('T104: einen gelöschten Plan gibt es nicht mehr', () async {
    final SavedPlan saved = await create(titled('Weg damit'));
    final String operation = newOperationId();
    await plans.delete(saved.id, operation);
    await plans.delete(saved.id, operation);
    expect(await plans.list(), isEmpty);
    await expectLater(plans.read(saved.id), throwsA(isA<PlanNotFound>()));
    await expectLater(
      plans.delete(saved.id, newOperationId()),
      throwsA(isA<PlanNotFound>()),
    );
  });

  group('T172: dieselbe Kennung noch einmal:', () {
    test('anlegen macht keine zweite Kopie', () async {
      final String operation = newOperationId();
      final SavedPlan first = await plans.create(titled('Eins'), operation);
      final SavedPlan again = await plans.create(titled('Eins'), operation);
      expect(again.id, first.id);
      expect(again.version, first.version);
      expect(await plans.list(), hasLength(1));
    });

    test('speichern zählt einmal', () async {
      final SavedPlan start = await create(titled('Start'));
      final String operation = newOperationId();
      Future<SavedPlan> save() => plans.save(
        start.id,
        titled('Neu'),
        operation,
        basedOn: start.version,
      );
      final SavedPlan first = await save();
      expect((await save()).version, first.version);
    });

    test('hat danach ein anderes Gerät gespeichert, fragt die App', () async {
      final SavedPlan start = await create(titled('Start'));
      final String operation = newOperationId();
      Future<SavedPlan> saveOnPhone() => plans.save(
        start.id,
        titled('Handy'),
        operation,
        basedOn: start.version,
      );
      final SavedPlan lost = await saveOnPhone();
      await (await w.plans(anna)).save(
        start.id,
        titled('Tablet'),
        newOperationId(),
        basedOn: lost.version,
      );
      await expectLater(saveOnPhone(), throwsA(isA<PlanConflict>()));
      expect((await plans.read(start.id)).plan.title, 'Tablet');
    });

    test('mit anderem Inhalt ist es ein Programmfehler', () async {
      final String operation = newOperationId();
      await plans.create(titled('Eins'), operation);
      await expectLater(
        plans.create(titled('Zwei'), operation),
        throwsA(isA<OperationConflict>()),
      );
      expect((await plans.list()).single.plan.title, 'Eins');
    });
  });

  test('T174: unfertig lässt sich speichern', () async {
    final SavedPlan empty = await create(
      planWith(const <PlanStation>[], title: ''),
    );
    expect(errorsOf(empty).map((PlanIssue i) => i.kind), <PlanIssueKind>[
      PlanIssueKind.titleMissing,
      PlanIssueKind.noStations,
    ]);
    final RallyPlan half = planWith(<PlanStation>[
      ownStation(
        metersOff(0, 100),
        question: const OwnQuestion(
          question: '',
          solution: ChoiceSolution(<String>['']),
        ),
        name: '',
      ),
    ]);
    final SavedPlan saved = await plans.save(
      empty.id,
      half,
      newOperationId(),
      basedOn: empty.version,
    );
    expect(saved.plan, half);
  });

  test('T174: was über eine Grenze geht, nimmt der Server nicht', () async {
    final RallyPlan facts = await withFacts(1);
    final RallyPlan otherCity = planOf(
      facts.stations,
      city: const CityId('anderswo'),
    );
    final List<TestStation> two = await w.stations(2);
    final Map<String, RallyPlan> refused = <String, RallyPlan>{
      '61 Zeichen': titled('a' * 61),
      '31 Stationen': planWith(<PlanStation>[
        for (int i = 1; i <= 31; i++) ownStation(metersOff(0, i * 50)),
      ]),
      'ein Team': planOf(facts.stations, teams: 1, city: w.city),
      'neun Teams': planOf(facts.stations, teams: 9, city: w.city),
      '20 Minuten': planOf(
        facts.stations,
        limit: const Duration(minutes: 20),
        city: w.city,
      ),
      'Fakt einer anderen Stadt': otherCity,
      'Rätsel eines anderen Fakts': planWith(<PlanStation>[
        PlanStation(
          place: FactPlace(two.first.factId),
          question: FactQuestion(two.last.puzzleId),
        ),
      ]),
      'Rätsel an einem eigenen Ort': planWith(<PlanStation>[
        ownStation(metersOff(0, 50), question: FactQuestion(two.last.puzzleId)),
      ]),
    };
    for (final MapEntry<String, RallyPlan>(:String key, :RallyPlan value)
        in refused.entries) {
      await expectLater(
        create(value),
        throwsA(isA<RoundRequestRejected>()),
        reason: key,
      );
    }
    expect(await plans.list(), isEmpty);
  });

  test('T175: auf dem anderen Gerät gelöscht, hier noch in Arbeit', () async {
    final SavedPlan saved = await create(titled('Start'));
    await (await w.plans(anna)).delete(saved.id, newOperationId());
    await expectLater(
      plans.save(
        saved.id,
        titled('Weitergeschrieben'),
        newOperationId(),
        basedOn: saved.version,
      ),
      throwsA(isA<PlanNotFound>()),
    );
    // Der Inhalt liegt noch auf dem Gerät und geht als neuer Plan hinaus.
    await create(titled('Weitergeschrieben'));
    expect((await plans.list()).single.plan.title, 'Weitergeschrieben');
  });

  group('T143, „Tour speichern“:', () {
    late RallyGame g;

    setUp(() => g = RallyGame(w));

    Future<SavedPlan> save(RallyPlayer player, [String? operation]) async =>
        (await w.plans(player.person)).createFromRound(
          g.round,
          operation ?? newOperationId(),
          title: 'Runde am Samstag',
          languageCode: 'de',
        );

    test(
      'Wer mitgespielt hat, bekommt die Stationen als eigenen Plan',
      () async {
        final List<RallyPlayer> all = await g.running(2, teams: 2);
        await all.last.playAll();
        await all.first.playAll();
        expect((await all.first.look()).state, RoundState.finished);

        final String operation = newOperationId();
        final SavedPlan saved = await save(all.last, operation);
        expect(saved.plan.title, 'Runde am Samstag');
        expect(saved.plan.languageCode, 'de');
        expect(saved.plan.cityId, w.city);
        expect(saved.plan.start.point, w.start);
        expect(saved.plan.settings.teamCount, 2);
        expect(saved.plan.stations, <PlanStation>[
          for (final TestStation station in g.stations)
            PlanStation(
              place: FactPlace(station.factId),
              question: FactQuestion(station.puzzleId),
            ),
        ]);
        expect(errorsOf(saved), isEmpty);
        expect((await save(all.last, operation)).id, saved.id);
        expect(
          await (await w.plans(all.last.person)).list(),
          hasLength(1),
          reason: 'Noch einmal gesendet ist keine zweite Kopie',
        );
        expect(await (await w.plans(all.first.person)).list(), isEmpty);
      },
    );

    test(
      'Auch wer früher ging, aber keine Fremden, kein Gast und nicht vor dem '
      'Ende',
      () async {
        final List<RallyPlayer> all = await g.running(2, stationCount: 4);
        await expectLater(save(all.first), throwsA(isA<AlreadyRunning>()));
        await all.last.leave();
        await all.first.act(const EndRound());
        await save(all.last);

        final RallyPlayer stranger = await g.account('Fremd');
        await expectLater(save(stranger), throwsA(isA<RoundNotFound>()));
        if (w.whyNot(RallyAbility.guests) == null) {
          await expectLater(
            save(await g.guest('Gast')),
            throwsA(isA<AccountRequired>()),
          );
        }
      },
    );

    test('Bei 50 Plänen ist Schluss (T103)', () async {
      final List<RallyPlayer> all = await g.running(2);
      await all.first.act(const EndRound());
      final RallyPlans own = await w.plans(all.first.person);
      for (int i = 0; i < PlanRules.maxPlans; i++) {
        await own.create(titled('Plan $i'), newOperationId());
      }
      await expectLater(save(all.first), throwsA(isA<PlanLimit>()));
    });

    test('Eine geplante Rallye gehört ihrer Leitung', () async {
      final PlannedGame planned = PlannedGame(w);
      final RallyPlayer tom = await planned.account('Tom');
      final List<RallyPlayer> teams = await planned.teamsOut(
        tom,
        await planned.plan(tom),
      );
      await tom.closeRally();
      g.round = planned.round;
      await expectLater(
        save(teams.first),
        throwsA(isA<RoundRequestRejected>()),
      );
    });
  });

  test('T178: ein Gast bekommt überall dieselbe Antwort', () async {
    if (w.whyNot(RallyAbility.guests) case final String reason) {
      markTestSkipped(reason);
      return;
    }
    final SavedPlan annas = await create(titled('Geheim'));
    final RallyPlans guest = await w.plans(Person.guest('Gast'));
    final Matcher needsAccount = throwsA(isA<AccountRequired>());
    await expectLater(guest.list(), needsAccount);
    await expectLater(guest.read(annas.id), needsAccount);
    await expectLater(
      guest.create(titled('Meiner'), newOperationId()),
      needsAccount,
    );
    await expectLater(
      guest.save(annas.id, titled('x'), newOperationId(), basedOn: 1),
      needsAccount,
    );
    await expectLater(guest.delete(annas.id, newOperationId()), needsAccount);
  });
}
