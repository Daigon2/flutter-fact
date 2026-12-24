import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';

void main() {
  late RallyGame game;
  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  test('ohne Runde: erst gefragt, dann keine', () async {
    final _Phone phone = _Phone(await game.account('A'));
    expect(phone.now.sync, RoundSync.asking);
    await phone.settle();
    expect(phone.now.sync, RoundSync.live);
    expect(phone.now.snapshot, isNull);
  });

  test('T61: B tritt bei, und A sieht es ohne Zutun', () async {
    final RallyPlayer a = await game.account('A');
    final RoundSnapshot opened = await game.open(a);
    final _Phone phone = _Phone(a);
    await phone.settle();
    expect(phone.names, <String>['A']);

    await (await game.account('B')).join(opened);
    await phone.settle();
    expect(phone.names, <String>['A', 'B']);
  });

  test('was open und join liefern, steht sofort da', () async {
    final RallyPlayer a = await game.account('A');
    final _Phone phone = _Phone(a);
    await phone.settle();
    phone.notifier.enter(await game.open(a));
    expect(phone.names, <String>['A']);

    await (await game.account('B')).join(phone.now.snapshot!);
    await phone.settle();
    expect(phone.names, <String>['A', 'B']);
  });

  test('eine Aktion bringt den Stand gleich mit', () async {
    final RallyPlayer a = (await game.openWith(2)).first;
    final _Phone phone = _Phone(a);
    await phone.settle();
    final RoundReply reply = await phone.notifier.act(const StartRound(), 'op');
    expect(reply.outcome, isA<Applied>());
    expect(phone.now.snapshot!.state, RoundState.running);
  });

  test('gehen: hier gleich keine Runde mehr, am zweiten Handy auch', () async {
    final RallyPlayer b = (await game.openWith(2)).last;
    final _Phone first = _Phone(b);
    final _Phone second = _Phone(await game.secondPhone(b));
    await first.settle();
    await second.settle();
    expect(second.names, hasLength(2));

    await first.notifier.act(const LeaveRound(), 'op');
    expect(first.now.snapshot, isNull);
    await second.settle();
    expect(second.now.snapshot, isNull);
    expect(second.now.sync, RoundSync.live);
  });

  test('entfernt: der Grund bleibt, bis man ihn gelesen hat', () async {
    final List<RallyPlayer> all = await game.openWith(2);
    final _Phone phone = _Phone(all.last);
    await phone.settle();
    final RoundMember b = (await all.first.look()).members.last;
    await all.first.act(RemoveMember(b.id));
    await phone.settle();
    expect(phone.now.snapshot, isNull);
    expect(phone.now.wasRemoved, isTrue);

    phone
      ..background()
      ..foreground();
    await phone.settle();
    expect(phone.now.wasRemoved, isTrue);

    phone.notifier.acknowledgeRemoval();
    expect(phone.now.wasRemoved, isFalse);
  });

  test('T72: ein älterer Stand ersetzt keinen neueren', () async {
    final RallyPlayer a = await game.account('A');
    final RoundSnapshot old = await game.open(a);
    final _Phone phone = _Phone(a);
    await phone.settle();
    await (await game.account('B')).join(old);
    await phone.settle();

    phone.notifier.enter(old);
    expect(phone.names, <String>['A', 'B']);
  });

  test('eine Frage von vorhin löscht keinen Beitritt von eben', () async {
    final RallyPlayer a = await game.account('A');
    final _Phone phone = _Phone(a);
    // Die Frage ist unterwegs, da kommt schon die neue Runde.
    final RoundSnapshot opened = await game.open(a);
    final _Phone other = _Phone(await game.account('B'));
    await other.settle();
    final Future<void> asking = other.notifier.refresh();
    other.notifier.enter(opened);
    await asking;
    expect(other.now.snapshot, isNotNull);
    await phone.settle();
  });

  test('Funkloch: der Stand bleibt stehen und heißt offline', () async {
    final RallyPlayer a = (await game.openWith(1)).first;
    final _Phone phone = _Phone(a);
    await phone.settle();
    a.fake.isOnline = false;
    await phone.settle();
    expect(phone.now.sync, RoundSync.offline);
    expect(phone.names, hasLength(1));

    a.fake.isOnline = true;
    await phone.settle();
    expect(phone.now.sync, RoundSync.live);
  });

  testWidgets('kein Netz am Anfang: nach 15 Sekunden fragt es noch einmal', (
    WidgetTester tester,
  ) async {
    final RallyPlayer a = (await game.openWith(1)).first;
    a.fake.isOnline = false;
    final _Phone phone = _Phone(a);
    await tester.pump();
    expect(phone.now.sync, RoundSync.offline);
    expect(phone.now.snapshot, isNull);

    a.fake.isOnline = true;
    await tester.pump(RoundRules.retryOffline);
    await tester.pump();
    expect(phone.names, hasLength(1));
  });

  group('E-497: der Server schaltet die Rallye aus,', () {
    late InMemoryRallyServer server;
    late RallyPlayer a;
    setUp(() async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      server = world.server;
      game = RallyGame(world);
      a = (await game.openWith(1)).first;
    });

    /// Fragte die App von selbst weiter, stünde danach wieder `live` da.
    Future<void> waitInVain(WidgetTester tester, _Phone phone) async {
      expect(phone.now.sync, RoundSync.switchedOff);
      server.isSwitchedOff = false;
      await tester.pump(const Duration(hours: 1));
      await tester.pump();
      expect(phone.now.sync, RoundSync.switchedOff);
    }

    testWidgets('schon beim Start: still bis zum nächsten Öffnen', (
      WidgetTester tester,
    ) async {
      server.isSwitchedOff = true;
      final _Phone phone = _Phone(a);
      await tester.pump();
      await waitInVain(tester, phone);

      phone
        ..background()
        ..foreground();
      await tester.pump();
      expect(phone.now.sync, RoundSync.live);
      expect(phone.names, hasLength(1));
    });

    testWidgets('mitten in der Runde: der Stand bleibt, ein Tipp holt sie '
        'zurück', (WidgetTester tester) async {
      final _Phone phone = _Phone(a);
      await tester.pump();
      await tester.pump();
      expect(phone.now.sync, RoundSync.live);
      server.isSwitchedOff = true;
      await tester.pump();
      expect(phone.names, hasLength(1));
      await waitInVain(tester, phone);

      await phone.notifier.refresh();
      expect(phone.now.sync, RoundSync.live);
      expect(phone.names, hasLength(1));
    });

    testWidgets('die App erfährt es an einer Aktion', (
      WidgetTester tester,
    ) async {
      final _Phone phone = _Phone(a);
      await tester.pump();
      await tester.pump();
      a.fake.failNext(const RallySwitchedOff());
      await expectLater(
        phone.notifier.act(const StartRound(), 'op'),
        throwsA(isA<RallySwitchedOff>()),
      );
      await waitInVain(tester, phone);
    });

    testWidgets('eine Störung ist etwas anderes: nach 15 Sekunden wieder da', (
      WidgetTester tester,
    ) async {
      a.fake.failNext(const RallyUnavailable());
      final _Phone phone = _Phone(a);
      await tester.pump();
      expect(phone.now.sync, RoundSync.offline);
      await tester.pump(RoundRules.retryOffline);
      await tester.pump();
      expect(phone.names, hasLength(1));
    });
  });

  testWidgets('eine zu alte App fragt nicht weiter', (
    WidgetTester tester,
  ) async {
    final RallyPlayer a = await game.account('A');
    a.fake.failNext(const RallyUpdateRequired());
    final _Phone phone = _Phone(a);
    await tester.pump();
    expect(phone.now.sync, RoundSync.updateRequired);
  });

  test('im Hintergrund kein Lebenszeichen, beim Öffnen neu gelesen', () async {
    final List<RallyPlayer> all = await game.openWith(2);
    final _Phone host = _Phone(all.first);
    await host.settle();
    host.background();
    expect(host.now.sync, RoundSync.refreshing);

    await game.pass(RoundRules.leadSilence);
    await all.last.start();
    await host.settle();
    expect(host.now.snapshot!.state, RoundState.open);

    host.foreground();
    await host.settle();
    expect(host.now.snapshot!.state, RoundState.running);
    expect(host.now.sync, RoundSync.live);
  });

  test('die Uhr ist die des Servers und läuft weiter', () async {
    final RallyPlayer a = (await game.openWith(1)).first;
    final _Phone phone = _Phone(a);
    await phone.settle();
    final DateTime then = phone.now.clock!.now;
    phone.elapsed += const Duration(minutes: 3);
    expect(phone.now.clock!.now.difference(then), const Duration(minutes: 3));
  });

  test('ein anderes Konto fängt von vorn an', () async {
    final RallyPlayer a = (await game.openWith(1)).first;
    final RallyPlayer b = await game.account('B');
    final _Phone phone = _Phone(a);
    await phone.settle();
    phone.container.updateOverrides(phone.overridesFor(b));
    expect(phone.now.snapshot, isNull);
    await phone.settle();
    expect(phone.now.sync, RoundSync.live);
    expect(phone.now.snapshot, isNull);
  });
}

/// Ein Handy mit seinem Provider-Container.
class _Phone {
  _Phone(RallyPlayer player) {
    container = ProviderContainer(overrides: overridesFor(player));
    addTearDown(container.dispose);
    container.listen(currentRoundProvider, (_, _) {});
  }

  late final ProviderContainer container;
  Duration elapsed = Duration.zero;

  List<Override> overridesFor(RallyPlayer player) => <Override>[
    rallyRoundsProvider.overrideWithValue(player.phone),
    roundClockProvider.overrideWithValue((DateTime serverNow) {
      final Duration start = elapsed;
      return RoundClock(serverNow, elapsed: () => elapsed - start);
    }),
  ];

  CurrentRound get now => container.read(currentRoundProvider);

  CurrentRoundNotifier get notifier =>
      container.read(currentRoundProvider.notifier);

  List<String?> get names => <String?>[
    for (final RoundMember m in now.snapshot!.present) m.name,
  ];

  void background() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.paused);

  void foreground() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.resumed);

  Future<void> settle() => pumpEventQueue();
}
