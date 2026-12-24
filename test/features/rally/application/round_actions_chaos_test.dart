import 'dart:math';

import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';

/// Zwei Personen eines Teams, Funklöcher, verlorene Antworten, beendete Apps,
/// alles gewürfelt. Am Ende muss für jede abgegebene Antwort gelten: Sie steht
/// beim Server, oder die Person hat einen Hinweis bekommen.
void main() {
  for (int seed = 0; seed < 60; seed++) {
    test('gewürfelt, Lauf $seed', () async {
      final Random dice = Random(seed);
      final RallyGame game = RallyGame(InMemoryRallyWorld());
      final List<_Hand> hands = <_Hand>[
        for (final RallyPlayer player in await game.running(2, stationCount: 5))
          _Hand(player),
      ];
      for (final _Hand hand in hands) {
        await hand.phone.settle();
      }
      for (int step = 0; step < 60; step++) {
        final _Hand hand = hands[dice.nextInt(2)];
        switch (dice.nextInt(12)) {
          case 0:
            hand.player.fake.isOnline = false;
          case 1 || 2:
            hand.player.fake.isOnline = true;
          case 3:
            hand.player.fake.loseNextReply();
          case 4:
            await hand.restart();
          case 5:
            await hand.phone.settle();
          case 6:
            hand.phone.background();
            hand.phone.foreground();
          default:
            hand.play(dice);
        }
        if (dice.nextBool()) {
          await Future<void>.value();
        }
      }
      for (final _Hand hand in hands) {
        hand.player.fake.isOnline = true;
      }
      // Dreimal, denn ein Handy kann das andere noch wecken, und eine verlorene
      // Antwort kann noch ausstehen.
      for (int i = 0; i < 3; i++) {
        for (final _Hand hand in hands) {
          await hand.phone.container
              .read(currentRoundProvider.notifier)
              .refresh();
          await hand.phone.actions.sendWaiting();
          await hand.phone.settle();
        }
      }

      final RoundSnapshot end = await hands.first.player.look();
      for (final RoundStation station in end.stations) {
        expect(
          station.answers.map((TeamAnswer a) => a.attempt).toSet(),
          hasLength(station.answers.length),
          reason: 'kein Versuch zählt doppelt',
        );
      }
      for (final _Hand hand in hands) {
        expect(hand.phone.queue.waiting, isEmpty);
        final RoundSnapshot mine = await hand.player.look();
        expect(
          hand.told.whereType<MateWasFaster>().where(
            (MateWasFaster notice) => notice.by == mine.me.id,
          ),
          isEmpty,
          reason: 'niemand war schneller als er selbst',
        );
        hand.given.forEach((String operation, AnswerStation answer) {
          final bool counted = mine.stations
              .firstWhere((RoundStation s) => s.no == answer.station)
              .answers
              .any(
                (TeamAnswer a) =>
                    a.by == mine.me.id &&
                    a.attempt == answer.attempt &&
                    a.value == answer.answer,
              );
          final bool told = hand.told.any(
            (ActionNotice notice) => switch (notice) {
              MateWasFaster(:final int station) ||
              TeamHadMovedOn(:final int station) ||
              StationWasShut(:final int station) ||
              AnswerNotReadable(
                :final int station,
              ) => station == answer.station,
              AnswerTooLate() || ActionsLost() => true,
            },
          );
          expect(
            counted || told,
            isTrue,
            reason: 'still verschwunden: $answer',
          );
        });
      }
    });
  }
}

/// Eine Person, die spielt, was ihr Handy ihr gerade zeigt.
class _Hand {
  _Hand(this.player) {
    phone = AppPhone(player);
    _listen();
  }

  final RallyPlayer player;
  late AppPhone phone;

  /// Jede Antwort, die die Reihe angenommen hat.
  final Map<String, AnswerStation> given = <String, AnswerStation>{};

  /// Jeder Hinweis, den die Person gesehen hat, auch vor einem Neustart.
  final Set<ActionNotice> told = <ActionNotice>{};

  void _listen() =>
      phone.container.listen(roundActionsProvider, (_, RoundActions next) {
        told.addAll(next.notices);
        for (final WaitingAction entry in next.waiting) {
          if (entry.action case final AnswerStation answer) {
            given[entry.operationId] = answer;
          }
        }
      });

  /// Zwei Takte später: So lange braucht ein Schreibauftrag bis zum Gerät. In
  /// der App liegen zwischen Tippen und Ende viele Bilder.
  Future<void> restart() async {
    await null;
    await null;
    phone.kill();
    phone = AppPhone(player, storage: phone.storage);
    _listen();
  }

  void play(Random dice) {
    final RoundSnapshot? round = phone.round.snapshot;
    if (round == null) {
      return;
    }
    final int station = dice.nextInt(round.stations.length) + 1;
    switch (dice.nextInt(5)) {
      case 0 || 1:
        phone.actions.arrive(station, ArrivalKind.located);
      case 2:
        phone.actions.skip(station);
      default:
        final RoundStation current =
            round.currentStation ?? round.stations.first;
        phone.actions.arrive(current.no, ArrivalKind.located);
        phone.answer(
          current.no,
          right: dice.nextBool(),
          attempt: dice.nextInt(2) + 1,
        );
    }
  }
}
