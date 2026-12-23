import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/in_memory_rally_world.dart';
import 'support/rally_game.dart';

/// Das Beispiel aus `docs/rebuild/nv1-rallye.md`, Abschnitt 6.6: zwei Handys
/// an einer Attrappe, in einem Widget-Test.
void main() {
  testWidgets('beide Handys sehen, dass die Frage offen ist', (
    WidgetTester tester,
  ) async {
    final RallyGame game = RallyGame(InMemoryRallyWorld());
    final List<RallyPlayer> players = await game.running(2);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            for (final RallyPlayer player in players)
              ProviderScope(
                overrides: [
                  rallyRoundsProvider.overrideWithValue(player.phone),
                ],
                child: _Station(game.round),
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ahead'), findsNWidgets(2));

    await players.last.arrive(1);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsNWidgets(2));

    players.first.fake.isOnline = false;
    await players.last.answer(1);
    await tester.pumpAndSettle();
    expect(find.text('offline'), findsOneWidget);
    expect(find.text('right'), findsOneWidget);
  });

  test('ohne Einrichtung ist die Runde nicht verfügbar', () async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    final RallyRounds rounds = container.read(rallyRoundsProvider);
    await expectLater(
      rounds.preview(const RoundCode('K7MQ2')),
      throwsA(isA<RallyUnavailable>()),
    );
    await expectLater(
      rounds.watch(const RoundId('r1')),
      emitsError(isA<RallyUnavailable>()),
    );
  });
}

final _round = StreamProvider.family<RoundUpdate, RoundId>(
  (Ref ref, RoundId id) => ref.watch(rallyRoundsProvider).watch(id),
);

class _Station extends ConsumerWidget {
  const _Station(this.round);

  final RoundId round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RoundUpdate? update = ref.watch(_round(round)).value;
    return Text(
      update?.connection == RoundConnection.offline
          ? 'offline'
          : update?.snapshot?.stations.first.state.name ?? '',
    );
  }
}
