import 'dart:async';
import 'dart:math';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/data/in_memory/round_name_filter.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/in_memory_rally_world.dart';
import '../../support/rally_game.dart';

/// Was nur die Attrappe kann: Funkloch, verlorene Antwort, laufende Uhr. Die
/// Regeln der Runde prüft der Vertrag.
void main() {
  late InMemoryRallyWorld world;
  late RallyGame game;

  setUp(() {
    world = InMemoryRallyWorld();
    game = RallyGame(world);
  });

  test('ohne Netz scheitert jeder Aufruf, und nichts geschieht', () async {
    final RallyPlayer anna = (await game.running(1)).first;
    anna.fake.isOnline = false;
    await expectLater(anna.look(), throwsA(isA<RallyOffline>()));
    await expectLater(anna.arrive(1), throwsA(isA<RallyOffline>()));
    anna.fake.isOnline = true;
    expect((await anna.look()).stations.first.state, StationState.ahead);
  });

  test('T94: im Funkloch bleibt der letzte Stand, danach der neue', () async {
    final List<RallyPlayer> all = await game.running(2);
    final List<RoundUpdate> seen = <RoundUpdate>[];
    final StreamSubscription<RoundUpdate> watching = all.first.phone
        .watch(game.round)
        .listen(seen.add);
    await pumpEventQueue();
    all.first.fake.isOnline = false;
    await all.last.arrive(1);
    await pumpEventQueue();
    expect(seen.last.connection, RoundConnection.offline);
    expect(
      seen.last.snapshot!.stations.first.state,
      StationState.ahead,
      reason: 'was seither geschah, weiß es nicht',
    );
    all.first.fake.isOnline = true;
    await pumpEventQueue();
    expect(seen.last.connection, RoundConnection.connected);
    expect(seen.last.snapshot!.stations.first.state, StationState.open);
    expect(seen, hasLength(3), reason: 'kein Stand doppelt');
    await watching.cancel();
  });

  test('eine verlorene Antwort hat gebucht', () async {
    final RallyPlayer anna = (await game.running(1)).first;
    await anna.arrive(1);
    final RoundAction action = anna.answerOf(1);
    final String operation = newOperationId();
    anna.fake.loseNextReply();
    await expectLater(
      anna.act(action, operation),
      throwsA(isA<RallyOffline>()),
    );
    expect((await anna.look()).stations.first.points, 100);
    expect((await anna.act(action, operation)).outcome, isA<Applied>());
  });

  test('ein bestellter Fehler kommt einmal, vor jeder Wirkung', () async {
    final RallyPlayer anna = (await game.running(1)).first;
    anna.fake.failNext(const RallyUnavailable());
    await expectLater(anna.arrive(1), throwsA(isA<RallyUnavailable>()));
    expect((await anna.arrive(1)).outcome, isA<Applied>());
  });

  test('E-462: ein Gastgeber, der zusieht, gilt nie als still', () async {
    final List<RallyPlayer> all = await game.openWith(2);
    // Das Tablet kam nach Bens Handy dazu. Die Reihenfolge darf nicht zählen.
    final RallyPlayer tablet = await game.secondPhone(all.first);
    final StreamSubscription<RoundUpdate> lead = tablet.phone
        .watch(game.round)
        .listen((_) {});
    RoundSnapshot? shown;
    final StreamSubscription<RoundUpdate> other = all.last.phone
        .watch(game.round)
        .listen((RoundUpdate update) => shown = update.snapshot);
    await pumpEventQueue();
    final int version = shown!.version;
    world.server.elapse(RoundRules.leadSilence);
    await pumpEventQueue();
    expect(shown!.version, version);
    expect(shown!.mayStart(world.server.now), isFalse);
    await lead.cancel();
    world.server.elapse(RoundRules.leadSilence);
    await pumpEventQueue();
    expect(shown!.mayStart(world.server.now), isTrue);
    await other.cancel();
  });

  testWidgets('mit laufender Uhr kommt das Ende von selbst', (
    WidgetTester tester,
  ) async {
    final InMemoryRallyWorld running = InMemoryRallyWorld(
      clock: tester.binding.clock.now,
    );
    final RallyGame game = RallyGame(running);
    final RallyPlayer anna = (await game.running(
      1,
      duration: RoundDuration.thirty,
    )).first;
    final List<RoundState> states = <RoundState>[];
    final StreamSubscription<RoundUpdate> watching = anna.phone
        .watch(game.round)
        .listen((RoundUpdate update) => states.add(update.snapshot!.state));
    await tester.pump(const Duration(minutes: 31));
    expect(states, <RoundState>[RoundState.running]);
    await tester.pump(const Duration(seconds: 1));
    expect(states, <RoundState>[RoundState.running, RoundState.finished]);
    // Hier nicht abwarten: Im Widget-Test kehrt `await cancel()` nie zurück.
    unawaited(watching.cancel());
  });

  test('T49: der Tag wechselt um Mitternacht in der Stadt', () async {
    final List<RallyPlayer> all = await game.openWith(2);
    // 14 Uhr UTC ist 15 Uhr in München. Ende um 23:50, dann um 0:10.
    await game.pass(const Duration(hours: 2, minutes: 50));
    await all.first.act(const CancelRound());
    await game.pass(const Duration(hours: 6));
    Future<RoundReward?> playAndClaim() async {
      final RoundSnapshot round = await game.open(all.first);
      await all.last.join(round);
      await all.first.start();
      await all.first.playAll();
      return (await all.first.act(const ClaimReward())).snapshot!.reward;
    }

    expect(await playAndClaim(), isA<RewardPaid>());
    await game.pass(const Duration(minutes: 9));
    expect(
      (await playAndClaim())! as RewardRefused,
      isA<RewardRefused>().having(
        (RewardRefused r) => r.reason,
        'Grund',
        RewardRefusal.alreadyToday,
      ),
    );
    await game.pass(const Duration(minutes: 11));
    expect(await playAndClaim(), isA<RewardPaid>());
  });

  test('30 Tage nach dem Ende ist die Runde weg', () async {
    final RallyPlayer anna = (await game.running(1)).first;
    await anna.act(const EndRound());
    await game.pass(RoundRules.keptAfterEnd - const Duration(seconds: 1));
    expect((await anna.look()).state, RoundState.finished);
    await game.pass(const Duration(seconds: 1));
    expect(await anna.phone.current(), isNull);
  });

  test('ein Code enthält nie ein verbotenes Wort', () async {
    // Alles ist verboten, was ein K enthält: Ein Drittel der Codes fiele durch.
    final InMemoryRallyServer strict = InMemoryRallyServer(
      random: Random(3),
      blockedTerms: const <BlockedTerm>[BlockedTerm('k')],
    );
    final RallyGame game = RallyGame(InMemoryRallyWorld(server: strict));
    final RallyPlayer anna = await game.account('Anna');
    await game.open(anna);
    for (int i = 0; i < 100; i++) {
      final RoundSnapshot round = (await anna.act(const RenewCode())).snapshot!;
      expect(round.code!.value, isNot(contains('K')));
    }
  });
}
