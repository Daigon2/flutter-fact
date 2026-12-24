import 'dart:async';

import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/quick_start.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_world.dart';
import '../support/setup_phone.dart';

void main() {
  late RallyGame game;
  late RallyPlayer host;
  late List<TestStation> stations;
  late SetupPhone phone;
  late ProviderContainer container;

  QuickStart now() => container.read(quickStartProvider);
  QuickStartNotifier notifier() => container.read(quickStartProvider.notifier);

  void start() {
    container = ProviderContainer(overrides: phone.overrides);
    addTearDown(container.dispose);
    container
      ..listen(quickStartProvider, (_, _) {})
      ..listen(currentRoundProvider, (_, _) {});
  }

  setUp(() async {
    game = RallyGame(InMemoryRallyWorld());
    host = await game.account('Lea');
    stations = await game.world.stations(9);
    phone = SetupPhone.of(host)..buildFrom(stations);
  });

  List<String> versions(int from, int to) => <String>[
    for (int i = from; i <= to; i++) stations[i - 1].versionId,
  ];

  test('Fakten und Standort da: die Route steht', () {
    start();
    expect(now().route!.puzzleVersionIds, versions(1, 3));
    expect(phone.wishes.single.start, testStart);
    expect(now().duration, RoundDuration.sixty);
    expect(now().teamCount, 1);
  });

  group('E-471 der eigene Standort bleibt auf dem Handy:', () {
    const RoundPoint home = RoundPoint(48.137154, 11.576124);

    Future<RoundRequest> requestFrom({RoundPoint? chosen}) async {
      final _Requests rounds = _Requests(host.phone);
      phone
        ..rounds = rounds
        ..position = const PositionKnown(home, accuracyMeters: 8);
      start();
      if (chosen != null) {
        notifier().chooseStart(chosen);
      }
      notifier().rename('Lea');
      expect(await notifier().open(), isTrue);
      return rounds.requests.single;
    }

    test('verlangt wird nur die Gegend, gerechnet wird genau', () async {
      final RoundRequest request = await requestFrom();
      expect(phone.wishes.first.start, home);
      expect(request.startPoint, home.coarse);
      expect(request.startPoint, isNot(home));
      expect(
        container.read(currentRoundProvider).snapshot!.startPoint,
        home.coarse,
      );
    });

    test('ein auf der Karte gewählter Punkt bleibt, wie er ist', () async {
      const RoundPoint fountain = RoundPoint(48.141234, 11.565678);
      expect((await requestFrom(chosen: fountain)).startPoint, fountain);
    });
  });

  test('sie erscheint, sobald beides da ist', () async {
    final AsyncValue<RoundRoutePlanner> loaded = phone.planner;
    phone
      ..planner = const AsyncLoading()
      ..position = const PositionSearching();
    start();
    expect(now().route, isNull);

    phone.position = const PositionKnown(testStart, accuracyMeters: 20);
    phone.refresh(container);
    await pumpEventQueue();
    expect(now().route, isNull);

    phone.planner = loaded;
    phone.refresh(container);
    await pumpEventQueue();
    expect(now().route, isNotNull);
  });

  test('springt der Standort, bleibt die Route stehen', () async {
    start();
    phone.position = const PositionKnown(
      RoundPoint(48.14, 11.6),
      accuracyMeters: 9,
    );
    phone.refresh(container);
    await pumpEventQueue();
    expect(phone.wishes, hasLength(1));

    // Erst wer die Seite später neu öffnet, bekommt eine von dort.
    notifier().reopen();
    expect(now().route!.start, const RoundPoint(48.14, 11.6));
  });

  for (final (String why, RoundPosition position) in <(String, RoundPosition)>[
    ('verweigert', const PositionMissing(canAsk: false)),
    ('nie gefragt', const PositionMissing(canAsk: true)),
    ('ungenau', const PositionKnown(testStart, accuracyMeters: 100)),
  ]) {
    test('T58: $why, dann wählt man den Startpunkt', () {
      phone.position = position;
      start();
      expect(now().route, isNull);
      expect(phone.wishes, isEmpty);

      const RoundPoint chosen = RoundPoint(48.2, 11.6);
      notifier().chooseStart(chosen);
      expect(now().route!.start, chosen);
      expect(now().hasChosenStart, isTrue);
    });
  }

  test('andere Dauer oder andere Teams: neue Route', () {
    start();
    notifier()
      ..chooseDuration(RoundDuration.ninety)
      ..chooseTeams(2);
    expect(phone.wishes.last.duration, RoundDuration.ninety);
    expect(phone.wishes.last.teamCount, 2);
  });

  test('T55: Andere Route, bis nichts mehr geht, dann von vorn', () {
    start();
    notifier().another();
    expect(now().route!.puzzleVersionIds, versions(4, 6));
    notifier().another();
    expect(now().route!.puzzleVersionIds, versions(7, 9));
    notifier().another();
    expect(now().route!.puzzleVersionIds, versions(1, 3));
    expect(now().hasNoOther, isFalse);
  });

  test('gibt es nur eine Route, sagt sie das', () {
    phone.buildFrom(stations.take(4).toList());
    start();
    notifier().another();
    expect(now().route!.puzzleVersionIds, versions(1, 3));
    expect(now().hasNoOther, isTrue);
  });

  test('anlegen: die Runde ist da und das Formular wieder leer', () async {
    start();
    notifier()
      ..chooseTeams(2)
      ..rename(' Lea ');
    expect(await notifier().open(), isTrue);
    final RoundSnapshot round = container.read(currentRoundProvider).snapshot!;
    expect(round.state, RoundState.open);
    expect(round.teamCount, 2);
    expect(round.me.name, 'Lea');
    expect(now().teamCount, 1);
    expect(now().sending, SendingPhase.idle);
  });

  test('ohne Namen geht nichts raus', () async {
    start();
    expect(await notifier().open(), isFalse);
    expect(now().nameProblem, RoundNameProblem.empty);
    notifier().rename('Lea');
    expect(now().nameProblem, isNull);
    expect(await host.phone.current(), isNull);
  });

  test('ein verbotener Name bleibt am Feld stehen', () async {
    start();
    notifier().rename('Lea');
    await pumpEventQueue();
    host.fake.failNext(const NameNotAllowed());
    expect(await notifier().open(), isFalse);
    expect(now().failure, isA<NameNotAllowed>());
    expect(now().name, 'Lea');
    notifier().rename('Leo');
    expect(now().failure, isNull);
  });

  group('T59 der Server nimmt eine Station nicht', () {
    test('einmal: die App baut ohne sie neu und legt an', () async {
      start();
      notifier().rename('Lea');
      await game.world.archiveFactOf(stations.first);
      expect(await notifier().open(), isTrue);
      expect(phone.wishes.last.refused, <String>{stations.first.versionId});
    });

    test('viermal: freundliche Absage', () async {
      final _Refusing rounds = _Refusing();
      phone
        ..rounds = rounds
        ..buildFrom(await game.world.stations(12));
      start();
      notifier().rename('Lea');
      expect(await notifier().open(), isFalse);
      expect(rounds.requests, hasLength(4));
      expect(now().failure, isA<StationsNotEligible>());
      // Jede Anfrage hatte andere Stationen, also eigene Kennungen.
      expect(rounds.operations.toSet(), hasLength(4));
    });

    test('danach reicht es nicht mehr: zu dünn', () async {
      phone.buildFrom(stations.take(3).toList());
      start();
      notifier().rename('Lea');
      await game.world.archiveFactOf(stations.first);
      expect(await notifier().open(), isFalse);
      expect(now().route, isNull);
      expect(now().isTooThin, isTrue);
    });
  });

  test(
    'T60: das Formular überlebt die Anmeldung, nicht die Abmeldung',
    () async {
      phone.account = null;
      start();
      notifier()
        ..chooseDuration(RoundDuration.ninety)
        ..chooseTeams(2)
        ..rename('Lea');
      phone.account = 'neu';
      phone.refresh(container);
      await pumpEventQueue();
      expect(now().duration, RoundDuration.ninety);
      expect(now().teamCount, 2);
      expect(now().name, 'Lea');

      phone.account = null;
      phone.refresh(container);
      await pumpEventQueue();
      expect(now().duration, RoundDuration.sixty);
      expect(now().name, isEmpty);
    },
  );

  test('Antwort verloren: der zweite Druck findet dieselbe Runde', () async {
    start();
    notifier().rename('Lea');
    await pumpEventQueue();
    host.fake.loseNextReply();
    expect(await notifier().open(), isFalse);
    expect(now().failure, isA<RallyOffline>());
    expect(await notifier().open(), isTrue);
  });

  test('schon in einer Runde: die eigene steht da', () async {
    start();
    await pumpEventQueue();
    // Am zweiten Handy derselben Person.
    await game.open(host, stations: stations);
    notifier().rename('Lea');
    expect(await notifier().open(), isFalse);
    expect(now().failure, isA<AlreadyInRound>());
    await pumpEventQueue();
    expect(container.read(currentRoundProvider).snapshot!.id, game.round);
  });

  testWidgets('langsam: nach 10 s noch mal, mit derselben Kennung', (
    WidgetTester tester,
  ) async {
    final _Slow rounds = _Slow();
    phone.rounds = rounds;
    start();
    notifier().rename('Lea');
    unawaited(notifier().open());
    await tester.pump(const Duration(seconds: 9));
    expect(now().sending, SendingPhase.sending);
    await tester.pump(const Duration(seconds: 1));
    expect(now().sending, SendingPhase.slow);

    unawaited(notifier().open());
    await tester.pump();
    expect(now().sending, SendingPhase.sending);
    expect(rounds.operations, hasLength(2));
    expect(rounds.operations.toSet(), hasLength(1));

    // Die erste Anfrage scheitert spät. Es zählt nur noch die zweite.
    rounds.answers.first.completeError(const RallyOffline());
    await tester.pump();
    expect(now().failure, isNull);
    expect(now().sending, SendingPhase.sending);
    container.dispose();
  });
}

/// Nimmt nie eine Station.
final class _Refusing extends _OnlyOpen {
  final List<RoundRequest> requests = <RoundRequest>[];

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) async {
    operations.add(operationId);
    requests.add(request);
    throw StationsNotEligible(<String>[request.puzzleVersionIds.first]);
  }
}

/// Antwortet erst, wenn der Test es will.
final class _Slow extends _OnlyOpen {
  final List<Completer<RoundSnapshot>> answers = <Completer<RoundSnapshot>>[];

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) {
    operations.add(operationId);
    answers.add(Completer<RoundSnapshot>());
    return answers.last.future;
  }
}

abstract base class _OnlyOpen implements RallyRounds {
  final List<String> operations = <String>[];

  @override
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  ) => throw UnimplementedError();

  @override
  Future<List<RoundSnapshot>> appointments() => throw UnimplementedError();

  @override
  Future<RoundSnapshot?> current() async => null;

  @override
  Future<RoundPreview> preview(RoundCode code) => throw UnimplementedError();

  @override
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  }) => throw UnimplementedError();

  @override
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId) =>
      throw UnimplementedError();

  @override
  Stream<RoundUpdate> watch(RoundId id) => throw UnimplementedError();
}

/// Merkt sich, was zum Server ging.
class _Requests implements RallyRounds {
  _Requests(this._inner);

  final RallyRounds _inner;
  final List<RoundRequest> requests = <RoundRequest>[];

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) {
    requests.add(request);
    return _inner.open(request, operationId);
  }

  @override
  Future<RoundSnapshot?> current() => _inner.current();

  @override
  Stream<RoundUpdate> watch(RoundId id) => _inner.watch(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
