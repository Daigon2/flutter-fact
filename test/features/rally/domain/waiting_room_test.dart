import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/waiting_room.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';

/// Der Warteraum aus Sicht einer Person (1.3, Zeile `StartRound`).
void main() {
  late RallyGame game;

  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  Future<WaitingRoom> seenBy(RallyPlayer player, {Duration? later}) async {
    final RoundSnapshot round = await player.look();
    return WaitingRoom(round, round.serverNow.add(later ?? Duration.zero));
  }

  test('ein Team: allein starten geht', () async {
    final WaitingRoom room = await seenBy((await game.openWith(1)).single);
    expect(room.mayStart, isTrue);
    expect(room.isAlone, isTrue);
    expect(room.missing, 0);
  });

  test('zwei Teams: allein fehlt jemand', () async {
    final WaitingRoom room = await seenBy(
      (await game.openWith(1, teams: 2)).single,
    );
    expect(room.missing, 1);
  });

  test('zu dritt in zwei Teams ist unfair, zu viert nicht', () async {
    final List<RallyPlayer> three = await game.openWith(3, teams: 2);
    expect((await seenBy(three.first)).isUnfair, isTrue);
    await three.first.act(const SetTeamCount(1));
    expect((await seenBy(three.first)).isUnfair, isFalse);
  });

  test('ein Gegangener zählt nicht mehr', () async {
    final List<RallyPlayer> two = await game.openWith(2, teams: 2);
    expect((await seenBy(two.first)).missing, 0);
    await two.last.leave();
    expect((await seenBy(two.first)).missing, 1);
  });

  test('schweigt der Gastgeber, dürfen nach drei Minuten alle', () async {
    final List<RallyPlayer> two = await game.openWith(2);
    final WaitingRoom now = await seenBy(two.last);
    expect(now.mayStart, isFalse);
    expect(now.leadWaitsUntil(now.round.serverNow), RoundRules.leadSilence);

    final WaitingRoom later = await seenBy(
      two.last,
      later: RoundRules.leadSilence,
    );
    expect(later.mayStart, isTrue);
    expect(later.leadWaitsUntil(later.round.serverNow), isNull);
  });

  test('für den Gastgeber läuft keine Frist', () async {
    final WaitingRoom room = await seenBy((await game.openWith(2)).first);
    expect(room.leadWaitsUntil(room.round.serverNow), isNull);
  });

  test('geht der Gastgeber und sind nur Gäste da, darf jeder', () async {
    final RallyPlayer host = await game.account('Lea');
    final RoundSnapshot opened = await game.open(host);
    final RallyPlayer guest = await game.guest('Ben');
    await guest.join(opened);
    await host.leave();
    final WaitingRoom room = await seenBy(guest);
    expect(room.lead, isNull);
    expect(room.mayStart, isTrue);
  });
}
