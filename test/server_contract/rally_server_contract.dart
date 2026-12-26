import 'dart:async';

import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/rally/support/rally_contract.dart';
import '../features/rally/support/rally_game.dart';
import 'support/database_rally_world.dart';
import 'support/world.dart';

/// Die Runde (P126): derselbe Vertrag wie gegen die Attrappe.
void rallyServerContract(World Function() world) {
  late RallyStage stage;
  setUpAll(() async => stage = await RallyStage.open(world()));
  tearDownAll(() => stage.close());

  DatabaseRallyWorld fresh() {
    final DatabaseRallyWorld fresh = DatabaseRallyWorld(stage);
    addTearDown(fresh.close);
    return fresh;
  }

  rallyContract(fresh, timeout: const Timeout(Duration(minutes: 3)));

  test('der Kanal weckt, wer dabei ist, und niemanden sonst', () async {
    if (!await stage.hasRealtime()) {
      markTestSkipped('Realtime läuft auf diesem Stapel nicht');
      return;
    }
    final DatabaseRallyWorld w = fresh();
    final RallyGame game = RallyGame(w);
    final RallyPlayer anna = await game.account('Anna');
    final RallyPlayer fremd = await game.account('Fremd');
    final RoundSnapshot round = await game.open(anna);

    final StreamIterator<bool> member = StreamIterator<bool>(
      w.channelOf(anna.person, round.id),
    );
    final StreamIterator<bool> stranger = StreamIterator<bool>(
      w.channelOf(fremd.person, round.id),
    );
    addTearDown(member.cancel);
    addTearDown(stranger.cancel);
    expect(await member.moveNext() && member.current, isTrue, reason: 'steht');
    expect(await stranger.moveNext() && stranger.current, isFalse);

    // Länger als ein Signal braucht, kürzer als das Nachfragen ohne Leitung.
    final Future<bool> woken = member.moveNext().timeout(
      const Duration(seconds: 5),
    );
    await anna.act(const SetTeamCount(2));
    expect(await woken && member.current, isTrue);
  });
}
