/// Wiederkommen und schließen: T79 und T80 des Plans.
library;

import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_entry.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';

void main() {
  late RallyGame game;
  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  /// Startet die App neu und fragt, wohin es geht.
  Future<RoundEntry> restart(RallyPlayer player) async {
    final AppPhone phone = AppPhone(player);
    await phone.settle();
    return phone.container.read(roundEntryProvider);
  }

  group('T79: nach einem Neustart', () {
    test('ohne Runde nichts, offen und laufend die Seite', () async {
      final RallyPlayer host = await game.account('Anna');
      expect(await restart(host), RoundEntry.none);
      await game.open(host);
      expect(await restart(host), RoundEntry.page);
      await host.start();
      expect(await restart(host), RoundEntry.page);
    });

    for (final (Duration after, RoundEntry entry) in <(Duration, RoundEntry)>[
      (const Duration(hours: 11), RoundEntry.page),
      (const Duration(hours: 12), RoundEntry.card),
      (const Duration(hours: 13), RoundEntry.card),
    ]) {
      test('Ende vor ${after.inHours} h: ${entry.name}', () async {
        final RallyPlayer player = (await game.running(2)).first;
        await player.act(const EndRound());
        await game.pass(after);
        expect(await restart(player), entry);
      });
    }

    test('eine abgesagte Runde drängt sich nicht auf', () async {
      final List<RallyPlayer> all = await game.openWith(2);
      await all.first.act(const CancelRound());
      expect(await restart(all.last), isNot(RoundEntry.page));
    });

    test('solange die App nichts weiß, sagt sie nichts', () async {
      final RallyPlayer player = (await game.running(1)).first;
      player.fake.isOnline = false;
      expect(await restart(player), RoundEntry.none);
    });
  });

  group('T80: geschlossen', () {
    test('bleibt es weg, nach Neustart und auf dem zweiten Handy', () async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final AppPhone phone = AppPhone(all.first);
      await phone.settle();
      await phone.actions.closeResult();
      await phone.settle();

      expect(phone.round.snapshot, isNull);
      expect(await restart(all.first), RoundEntry.none);
      expect(await restart(await game.secondPhone(all.first)), RoundEntry.none);
      // Für die anderen steht es weiter da.
      expect(await restart(all.last), RoundEntry.page);
    });

    test('holt es vorher die Coins, die noch warten', () async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final AppPhone phone = AppPhone(all.first);
      await phone.settle();
      final List<RoundReward?> seen = <RoundReward?>[];
      phone.container.listen<RoundReward?>(
        currentRoundProvider.select((CurrentRound now) => now.snapshot?.reward),
        (_, RoundReward? reward) => seen.add(reward),
      );

      await phone.actions.closeResult();

      expect(seen, contains(isA<RewardPaid>()));
    });

    test('kommt es ohne Netz wieder, samt Coins', () async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final AppPhone phone = AppPhone(all.first);
      await phone.settle();
      all.first.fake.isOnline = false;

      await phone.actions.closeResult();

      all.first.fake.isOnline = true;
      expect(await restart(all.first), RoundEntry.page);
      expect((await all.first.look()).reward, isA<RewardWaiting>());
    });

    test('auch wenn die Seite schon zu ist und niemand mehr zuhört', () async {
      final List<RallyPlayer> all = await game.running(2);
      await all.first.playAll();
      final AppPhone phone = AppPhone(all.first, isListening: false);
      final List<ProviderSubscription<Object?>> page =
          <ProviderSubscription<Object?>>[
            phone.container.listen(currentRoundProvider, (_, _) {}),
            phone.container.listen(roundActionsProvider, (_, _) {}),
          ];
      await phone.settle();

      final Future<void> closing = phone.actions.closeResult();
      for (final ProviderSubscription<Object?> each in page) {
        each.close();
      }
      await closing;

      expect(await all.first.phone.current(), isNull);
    });
  });
}
