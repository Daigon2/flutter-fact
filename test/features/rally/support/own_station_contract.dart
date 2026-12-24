/// Der Vertrag eigener Stationen (R15, `nv1-rallye-faelle.md` 2.6): eigene
/// Fragen und Orte, Stationen ohne Frage, Nachrichten, Fragen ohne Ankunft und
/// das Melden. Läuft gegen die Attrappe und ab R19 gegen die lokale Datenbank.
library;

import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planned_game.dart';
import 'plans.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Meldet alle Tests an. [world] liefert je Aufruf eine frische Welt.
void ownStationContract(FutureOr<PlanWorld> Function() world) {
  late PlannedGame g;
  late RallyPlayer tom;

  setUp(() async {
    g = PlannedGame(await world());
    tom = await g.account('Tom');
  });

  Future<SavedPlan> saved(
    List<PlanStation> stations, {
    bool opensOnSite = true,
    SpeedBonus speed = SpeedBonus.low,
  }) async => (await g.world.plans(tom.person)).create(
    planOf(
      stations,
      city: g.world.city,
      opensOnSite: opensOnSite,
      speed: speed,
    ),
    newOperationId(),
  );

  /// Tom leitet, zwei Teams spielen. Das erste geht die Stationen der Reihe
  /// nach ab.
  Future<List<RallyPlayer>> out(
    List<PlanStation> stations, {
    bool opensOnSite = true,
    SpeedBonus speed = SpeedBonus.low,
  }) async => g.teamsOut(
    tom,
    await saved(stations, opensOnSite: opensOnSite, speed: speed),
  );

  /// Eine Station mit [question] und dahinter eine zweite, damit die Rallye
  /// nicht gleich vorbei ist.
  Future<RallyPlayer> facing(PlanQuestion question) async {
    final List<RallyPlayer> teams = await out(<PlanStation>[
      ownStation(metersOff(0, 200), question: question),
      ownStation(metersOff(0, 400)),
      ownStation(metersOff(0, 600)),
    ]);
    await teams.first.arrive(1);
    return teams.first;
  }

  Future<RoundReply> type(
    RallyPlayer player,
    String answer, {
    int station = 1,
    int attempt = 1,
    String? language,
  }) => player.act(
    AnswerStation(
      station,
      attempt: attempt,
      languageCode: language ?? player.languageCode,
      answer: answer,
    ),
  );

  /// [player] geht alles ab, was noch offen ist, und antwortet richtig. Ohne
  /// [arrives] von zu Hause aus.
  Future<void> walk(RallyPlayer player, {bool arrives = true}) async {
    for (final RoundStation at in (await player.look()).stations) {
      if (arrives || at.question == null) {
        await player.arrive(at.no, reported: !arrives);
      }
      if (at.question != null) {
        await type(player, 'ein Schild', station: at.no);
      }
    }
  }

  RoundStation station(RoundReply reply, [int no = 1]) => reply
      .snapshot!
      .stations
      .firstWhere((RoundStation station) => station.no == no);

  group('T110, eine getippte Antwort:', () {
    const OwnQuestion ring = OwnQuestion(
      question: 'Was hat Lena hier verloren?',
      solution: TextSolution(<String>['Ehering', 'Café Glück']),
      hint: 'Es glänzt.',
      explanation: 'Er lag im Gully.',
    );

    for (final (String typed, String why) in <(String, String)>[
      ('Ehering', 'genau so'),
      ('  ehering ', 'Leerzeichen und klein'),
      ('Den Ehering!', 'mit Artikel und Satzzeichen'),
      ('Ehrering', 'ein Buchstabe zu viel'),
      ('Eherinng', 'ein Tippfehler'),
      ('cafe glück', 'ohne Akzent'),
      ('Cafe Glueck', 'ü als ue'),
    ]) {
      test('„$typed“ gilt: $why', () async {
        final RallyPlayer player = await facing(ring);
        final RoundStation after = station(await type(player, typed));
        expect(after.state, StationState.right);
        expect(after.points, RoundRules.fullPoints);
        expect(after.explanation, 'Er lag im Gully.');
      });
    }

    test('falsch geht noch einmal, mit Hinweis für weniger Punkte', () async {
      final RallyPlayer player = await facing(ring);
      final RoundStation before = (await player.look()).currentStation!;
      expect(before.question!.isOwn, isTrue);
      expect(before.question!.hasHint, isTrue);
      expect(before.question!.hint, isNull);
      expect(before.explanation, isNull);
      expect(before.place, 'Am Löwen');
      expect(before.factId, isNull);

      expect(
        station(await type(player, 'Schlüssel')).state,
        StationState.secondTry,
      );
      final RoundStation hinted = station(await player.act(const TakeHint(1)));
      expect(hinted.question!.hint, 'Es glänzt.');
      final RoundStation after = station(
        await type(player, 'Ehering', attempt: 2),
      );
      expect(after.state, StationState.right);
      expect(after.points, 38);
    });

    test('leer oder nur Satzzeichen kostet keinen Versuch', () async {
      final RallyPlayer player = await facing(ring);
      await expectLater(type(player, ' … '), throwsA(isA<AnswerDoesNotFit>()));
      expect((await player.look()).currentStation!.state, StationState.open);
    });

    test('bei kurzen Wörtern und Jahreszahlen zählt jedes Zeichen', () async {
      final RallyPlayer player = await facing(
        const OwnQuestion(
          question: 'Wann, und wer war dabei?',
          solution: TextSolution(<String>['Tom', 'Sommer 1984']),
        ),
      );
      expect(station(await type(player, 'Tim')).state, StationState.secondTry);
      expect(
        station(await type(player, 'Sommer 1985', attempt: 2)).state,
        StationState.wrong,
      );
    });
  });

  group('T110, eine Zahl:', () {
    const OwnQuestion size = OwnQuestion(
      question: 'Wie groß war Lena mit drei?',
      solution: NumberSolution(
        PlanNumber.thousandths(1500),
        tolerance: PlanNumber.thousandths(100),
      ),
    );

    for (final (String typed, String language, bool isRight)
        in <(String, String, bool)>[
          ('1,5', 'de', true),
          ('1.5', 'de', true),
          ('1.5', 'en', true),
          ('1,4', 'de', true),
          ('1,6', 'de', true),
          ('1,39', 'de', false),
          ('1.500', 'de', false),
          ('zwei', 'de', false),
        ]) {
      test(
        '„$typed“ auf $language ist ${isRight ? 'richtig' : 'falsch'}',
        () async {
          final RallyPlayer player = await facing(size);
          expect(
            station(await type(player, typed, language: language)).state,
            isRight ? StationState.right : StationState.secondTry,
          );
        },
      );
    }

    test('ein Wort ist keine Zahl, ein Zahlwort schon', () async {
      final RallyPlayer player = await facing(
        const OwnQuestion(
          question: 'Wie viele Geschwister hat Lena?',
          solution: NumberSolution(PlanNumber.whole(3)),
        ),
      );
      await expectLater(
        type(player, 'viele'),
        throwsA(isA<AnswerDoesNotFit>()),
      );
      expect(station(await type(player, 'drei')).state, StationState.right);
    });
  });

  group('T110, eine Auswahl:', () {
    const List<String> things = <String>['Den Ring', 'Das Handy', 'Den Schuh'];
    const OwnQuestion choice = OwnQuestion(
      question: 'Was war es?',
      solution: ChoiceSolution(things, correct: 0),
    );

    test('Alle sehen dieselbe Reihenfolge, und keine Kennung verrät die '
        'richtige', () async {
      final Set<String> spots = <String>{};
      for (int i = 0; i < 12; i++) {
        final RallyPlayer player = await facing(choice);
        final List<RoundChoice> shown =
            (await player.look()).currentStation!.question!.choices;
        expect(shown.map((RoundChoice c) => c.label), unorderedEquals(things));
        final RoundChoice right = shown.firstWhere(
          (RoundChoice c) => c.label == things.first,
        );
        spots.add('${shown.indexOf(right)} ${right.id}');
        expect(station(await type(player, right.id)).state, StationState.right);
      }
      expect(spots.length, greaterThan(1), reason: 'gemischt');
    });

    test('Falsch ist falsch, eine fremde Kennung passt nicht', () async {
      final RallyPlayer player = await facing(choice);
      await expectLater(
        type(player, 'Den Ring'),
        throwsA(isA<AnswerDoesNotFit>()),
      );
      final RoundChoice wrong = (await player.look())
          .currentStation!
          .question!
          .choices
          .firstWhere((RoundChoice c) => c.label == things.last);
      expect(station(await type(player, wrong.id)).state, StationState.wrong);
    });
  });

  test('T110: Eine Schätzfrage geht auch an einem eigenen Ort', () async {
    final RallyPlayer player = await facing(estimateQuestion);
    expect((await player.look()).currentStation!.question!.isEstimate, isTrue);
    expect(station(await type(player, '850')).state, StationState.guessed);
  });

  test('T111: Eigene Texte bleiben in ihrer Sprache, der Ort und Fragen von '
      'FACT nicht', () async {
    final List<TestStation> route = await g.world.stations(2);
    final SavedPlan plan = await saved(<PlanStation>[
      PlanStation(place: FactPlace(route[0].factId), question: simpleQuestion),
      PlanStation(
        place: FactPlace(route[1].factId),
        question: FactQuestion(route[1].puzzleId),
      ),
    ]);
    final RoundSnapshot planned = await g.openPlan(
      tom,
      plan,
      const RoundSettings(title: 'Geburtstag', teamCount: 2),
    );
    final RallyPlayer kate = await g.account('Kate', languageCode: 'en');
    final RallyPlayer mia = await g.account('Mia');
    for (final (int i, RallyPlayer player) in <RallyPlayer>[
      kate,
      mia,
    ].indexed) {
      await player.join(planned);
      await player.act(ChooseTeam(i + 1));
    }
    await tom.start();
    final [RoundStation own, RoundStation fact] = (await kate.look()).stations;
    expect(own.place, startsWith('Square'));
    expect(own.question!.text, simpleQuestion.question);
    expect(own.writtenIn, 'de');
    expect(own.hasOwnTexts, isTrue);
    expect(fact.question!.text, startsWith('What'));
    expect(fact.writtenIn, isNull);
    expect(fact.hasOwnTexts, isFalse);
  });

  test('T112: Eine Station ohne Frage ist mit der Ankunft erledigt', () async {
    final List<RallyPlayer> teams = await out(<PlanStation>[
      ownStation(
        metersOff(0, 200),
        question: null,
        text: 'Hier haben sich Lena und Tom kennengelernt.',
      ),
      ownStation(metersOff(0, 400)),
    ]);
    final RallyPlayer one = teams.first;
    final RoundStation before = (await one.look()).currentStation!;
    expect(before.question, isNull);
    expect(before.text, startsWith('Hier haben sich'));
    await expectLater(type(one, 'egal'), throwsA(isA<RoundRequestRejected>()));
    await expectLater(
      one.act(const TakeHint(1)),
      throwsA(isA<HintNotAvailable>()),
    );
    final RoundReply reply = await one.arrive(1);
    expect(reply.outcome, isA<Applied>());
    final RoundStation after = station(reply);
    expect(after.state, StationState.visited);
    expect(after.points, 0);
    expect(after.text, startsWith('Hier haben sich'));
    expect(reply.snapshot!.currentStation!.no, 2);
    expect(
      reply.snapshot!.teams.first.done,
      1,
      reason: 'Sie zählt als geschafft',
    );
    expect((await one.arrive(1)).outcome, isA<Superseded>());
  });

  test('Zwei Stationen ohne Frage sind nicht „ausgelassen“: Der Tempo-Bonus '
      'bleibt', () async {
    final List<RallyPlayer> teams = await out(<PlanStation>[
      ownStation(metersOff(0, 100), question: null, text: 'Schaut euch um.'),
      ownStation(metersOff(0, 200), question: null, text: 'Und hier auch.'),
      ownStation(metersOff(0, 300)),
    ]);
    await g.pass(const Duration(minutes: 30));
    for (final RallyPlayer player in teams) {
      await walk(player);
    }
    await tom.act(const EndRound());
    final RoundSnapshot end = await teams.first.look();
    expect(
      end.ranking.map((RoundRank rank) => rank.speedRefused),
      everyElement(isNull),
    );
    expect(end.ranking.first.points.speed, 50);
  });

  group('T113:', () {
    test('Eine Schätzfrage von FACT kommt in keine Runde', () async {
      final TestStation puzzle = await g.world.estimateOfFact();
      final SavedPlan plan = await saved(<PlanStation>[
        PlanStation(
          place: FactPlace(puzzle.factId),
          question: FactQuestion(puzzle.puzzleId),
        ),
        ownStation(metersOff(0, 400)),
      ]);
      await expectLater(
        g.openPlan(
          tom,
          plan,
          const RoundSettings(title: 'Geburtstag', teamCount: 2),
        ),
        throwsA(
          isA<PlanHasErrors>().having(
            (PlanHasErrors e) => e.issues.map((PlanIssue i) => i.kind).toList(),
            'issues',
            <PlanIssueKind>[PlanIssueKind.puzzleNotForRounds],
          ),
        ),
      );
    });

    test('Eine halbe eigene Frage auch nicht', () async {
      final SavedPlan plan = await saved(<PlanStation>[
        ownStation(
          metersOff(0, 200),
          question: const OwnQuestion(
            question: 'Was war es?',
            solution: ChoiceSolution(<String>['Ring', 'Schuh']),
          ),
        ),
        ownStation(metersOff(0, 400)),
      ]);
      await expectLater(
        g.openPlan(
          tom,
          plan,
          const RoundSettings(title: 'Geburtstag', teamCount: 2),
        ),
        throwsA(isA<PlanHasErrors>()),
      );
    });
  });

  test('T114: Die Nachricht steht erst nach der Antwort im Stand, auch nach '
      'einer falschen oder ohne', () async {
    const String note = 'Weiter zum Biergarten, dort wartet Kuchen.';
    final List<RallyPlayer> teams = await out(<PlanStation>[
      ownStation(metersOff(0, 200), playerNote: note),
      ownStation(metersOff(0, 400), playerNote: note),
      ownStation(
        metersOff(0, 600),
        question: null,
        text: 'Da',
        playerNote: note,
      ),
      ownStation(metersOff(0, 800)),
    ]);
    final RallyPlayer one = teams.first;
    await one.arrive(1);
    expect(
      (await one.look()).stations.map((RoundStation s) => s.note),
      everyElement(isNull),
    );
    expect(station(await type(one, 'Kamel')).note, isNull);
    expect(station(await type(one, 'Kamel', attempt: 2)).note, note);
    expect(station(await one.skip(2), 2).note, note);
    expect(station(await one.arrive(3), 3).note, note);
    expect((await one.look()).stations.last.note, isNull);
  });

  group('„Fragen erst vor Ort öffnen“ ist aus:', () {
    test('Antworten und Hinweis gehen ohne Ankunft, der Reihe nach', () async {
      final List<RallyPlayer> teams = await out(<PlanStation>[
        ownStation(
          metersOff(0, 200),
          question: const OwnQuestion(
            question: 'Was hält der Löwe?',
            solution: TextSolution(<String>['ein Schild']),
            hint: 'Rund.',
          ),
        ),
        ownStation(metersOff(0, 400)),
      ], opensOnSite: false);
      final RallyPlayer one = teams.first;
      expect((await one.look()).planned!.opensOnSite, isFalse);
      expect(station(await one.act(const TakeHint(1))).question!.hint, 'Rund.');
      await expectLater(
        type(one, 'ein Schild', station: 2),
        throwsA(isA<NotTheCurrentStation>()),
      );
      expect(station(await type(one, 'ein Schild')).points, 75);
      expect(
        station(await type(one, 'ein Schild', station: 2), 2).state,
        StationState.right,
      );
    });

    test('Den Tempo-Bonus gibt es trotzdem: Niemand musste laufen', () async {
      final List<RallyPlayer> teams = await out(<PlanStation>[
        ownStation(metersOff(0, 200)),
        ownStation(metersOff(0, 1400)),
        ownStation(metersOff(0, 2600), question: null, text: 'Fast da.'),
      ], opensOnSite: false);
      await g.pass(const Duration(minutes: 1));
      for (final RallyPlayer player in teams) {
        await walk(player, arrives: false);
      }
      await tom.act(const EndRound());
      final RoundSnapshot end = await teams.first.look();
      expect(
        end.ranking.map((RoundRank rank) => rank.speedRefused),
        everyElement(isNull),
      );
      expect((end.reward! as RewardRefused).reason, RewardRefusal.placesOpen);
    });

    test('Sonst braucht es die Ankunft', () async {
      final List<RallyPlayer> teams = await out(<PlanStation>[
        ownStation(metersOff(0, 200)),
        ownStation(metersOff(0, 400)),
      ]);
      await expectLater(
        type(teams.first, 'ein Schild'),
        throwsA(isA<NotTheCurrentStation>()),
      );
    });
  });

  test('Eigene Fragen bringen Punkte, aber keine Coins (T142)', () async {
    final List<RallyPlayer> teams = await out(<PlanStation>[
      for (int i = 1; i <= 4; i++) ownStation(metersOff(0, i * 200)),
    ]);
    for (final RallyPlayer player in teams) {
      await walk(player);
    }
    await tom.act(const EndRound());
    final RoundSnapshot end = await teams.first.look();
    expect(end.ranking.first.points.answers, 400);
    expect((end.reward! as RewardRefused).reason, RewardRefusal.tooFewStations);
  });

  test('Nach dem Ende steht bei eigenen Fragen, was richtig war, bei denen von '
      'FACT nicht (E-440)', () async {
    final TestStation fact = (await g.world.stations(1)).single;
    final List<RallyPlayer> teams = await out(<PlanStation>[
      ownStation(metersOff(0, 200)),
      PlanStation(
        place: FactPlace(fact.factId),
        question: FactQuestion(fact.puzzleId),
      ),
      ownStation(metersOff(0, 600), question: null, text: 'Aussicht'),
    ]);
    expect((await teams.first.look()).planned!.summary, isEmpty);
    await tom.closeRally();
    final [StationSummary own, StationSummary puzzle, StationSummary none] =
        (await teams.first.look()).planned!.summary;
    expect(own.own, simpleQuestion);
    expect(puzzle.own, isNull);
    expect(none.own, isNull);
    expect(none.question, isEmpty);
  });

  test('Der Plan ändert sich, die Verabredung behält ihre Fragen', () async {
    final RallyPlans plans = await g.world.plans(tom.person);
    final SavedPlan plan = await saved(<PlanStation>[
      ownStation(metersOff(0, 200)),
      ownStation(metersOff(0, 400)),
    ]);
    final RoundSnapshot planned = await g.openPlan(
      tom,
      plan,
      const RoundSettings(title: 'Geburtstag', teamCount: 2),
    );
    expect(planned.planned!.plan, plan.id);
    await plans.save(
      plan.id,
      planOf(<PlanStation>[
        ownStation(metersOff(0, 200), question: estimateQuestion),
      ], city: g.world.city),
      newOperationId(),
      basedOn: plan.version,
    );
    final RallyPlayer mia = await g.joined('Mia', planned);
    final RallyPlayer ben = await g.joined('Ben', planned);
    await mia.act(const ChooseTeam(1));
    await ben.act(const ChooseTeam(2));
    expect((await mia.appointment()).planned!.plan, isNull);
    await tom.start();
    final RoundSnapshot seen = await mia.look();
    expect(seen.stations, hasLength(2));
    expect(seen.stations.first.question!.text, simpleQuestion.question);
  });

  group('Melden:', () {
    test('Ein Gast darf es auch, und der Wortlaut bleibt erhalten', () async {
      final RoundSnapshot planned = await g.openPlan(
        tom,
        await saved(<PlanStation>[
          ownStation(
            metersOff(0, 200),
            text: 'Vorsicht, Stufe.',
            playerNote: 'Danke.',
          ),
          ownStation(metersOff(0, 400)),
        ]),
        const RoundSettings(title: 'Geburtstag', teamCount: 2),
      );
      final RallyPlayer gast = await g.guest('Gast');
      await gast.join(planned);
      await gast.act(const ChooseTeam(1));
      final RallyPlayer mia = await g.joined('Mia', planned);
      await mia.act(const ChooseTeam(2));
      await expectLater(
        gast.act(const ReportStation(1, 'offensive')),
        throwsA(isA<NotStarted>()),
        reason: 'Vor dem Start hat sie noch niemand gesehen',
      );
      await tom.start();
      final RoundReply reply = await gast.act(
        const ReportStation(1, 'offensive'),
      );
      expect(reply.outcome, isA<Applied>());
      expect(await g.world.reportedTexts(), <String>[
        'Am Löwen\nVorsicht, Stufe.\nWas hält der Löwe?\nDanke.',
      ]);
    });

    test(
      'Nur, was die Leitung geschrieben hat, und nur mit einem Grund',
      () async {
        final TestStation fact = (await g.world.stations(1)).single;
        final List<RallyPlayer> teams = await out(<PlanStation>[
          PlanStation(
            place: FactPlace(fact.factId),
            question: FactQuestion(fact.puzzleId),
          ),
          ownStation(metersOff(0, 400)),
        ]);
        for (final RoundAction action in const <RoundAction>[
          ReportStation(1, 'offensive'),
          ReportStation(2, 'langweilig'),
          ReportStation(9, 'offensive'),
        ]) {
          await expectLater(
            teams.first.act(action),
            throwsA(isA<RoundRequestRejected>()),
            reason: '$action',
          );
        }
      },
    );

    test('Auch nach dem Ende, aber nicht endlos', () async {
      final List<RallyPlayer> teams = await out(<PlanStation>[
        ownStation(metersOff(0, 200)),
        ownStation(metersOff(0, 400)),
      ]);
      await tom.closeRally();
      for (int i = 0; i < RoundRules.maxReports; i++) {
        await teams.first.act(const ReportStation(1, 'spam'));
      }
      await expectLater(
        teams.first.act(const ReportStation(1, 'spam')),
        throwsA(isA<TooManyAttempts>()),
      );
    });
  });
}
