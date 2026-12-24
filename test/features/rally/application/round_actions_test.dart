import 'dart:async';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_phone.dart';

/// Die Reihe wartender Aktionen: nichts geht still verloren, nichts zählt
/// doppelt.
void main() {
  late RallyGame game;
  setUp(() => game = RallyGame(InMemoryRallyWorld()));

  Future<AppPhone> startedPhone(RallyPlayer player) async {
    final AppPhone phone = AppPhone(player);
    await phone.settle();
    return phone;
  }

  List<StationState> states(RoundSnapshot round) => <StationState>[
    for (final RoundStation station in round.stations) station.state,
  ];

  group('mit Netz', () {
    test('eine Ankunft und eine Antwort gehen sofort hinaus', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      expect(phone.queue.waiting, hasLength(2));

      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.isHeld, isFalse);
      expect(phone.queue.notices, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.right);
    });

    test('zweimal getippt ist einmal geantwortet', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions
        ..arrive(1, ArrivalKind.located)
        ..arrive(1, ArrivalKind.reported);
      phone
        ..answer(1, right: false)
        ..answer(1);
      expect(phone.queue.waiting, hasLength(2));

      await phone.settle();
      final RoundStation station = phone.round.snapshot!.stations.first;
      expect(station.state, StationState.secondTry);
      expect(station.answers, hasLength(1));
    });

    test('ohne Ankunft gibt es nichts zu beantworten', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.answer(1);
      expect(phone.queue.waiting, isEmpty);
    });

    test('der zweite Versuch braucht einen falschen ersten', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1, right: false);
      phone.answer(1, attempt: 2);
      expect(phone.queue.waiting, hasLength(2));
      await phone.settle();

      phone.answer(1, attempt: 2);
      await phone.settle();
      expect(phone.round.snapshot!.stations.first.state, StationState.right);
    });

    test('T74: B war schneller, das ist ein Hinweis und kein Fehler', () async {
      final List<RallyPlayer> all = await game.running(2);
      final AppPhone phone = await startedPhone(all.first);
      await all.first.arrive(1);
      await phone.settle();
      // Beide tippen im selben Augenblick, B kommt zuerst an.
      final Future<RoundReply> other = all.last.answer(1);
      phone.answer(1, right: false);
      await other;
      await phone.settle();

      final RoundStation station = phone.round.snapshot!.stations.first;
      expect(station.state, StationState.right);
      expect(station.answers, hasLength(1));
      expect(phone.queue.notices, <ActionNotice>[
        MateWasFaster(1, station.answers.single.by),
      ]);
      expect(phone.queue.waiting, isEmpty);
    });

    test('zwei falsche zugleich verbrauchen einen Versuch', () async {
      final List<RallyPlayer> all = await game.running(2);
      final AppPhone first = await startedPhone(all.first);
      final AppPhone second = await startedPhone(all.last);
      await all.first.arrive(1);
      await first.settle();
      first.answer(1, right: false);
      second.answer(1, right: false);
      await first.settle();
      final RoundStation station = first.round.snapshot!.stations.first;
      expect(station.state, StationState.secondTry);
      expect(station.answers, hasLength(1));
      expect(
        first.queue.notices.length + second.queue.notices.length,
        1,
        reason: 'genau eine der beiden Personen erfährt, dass sie zu spät war',
      );
    });
  });

  group('ohne Netz', () {
    test('T68: zwei Stationen spielen, dann kommt das Netz', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      await phone.settle();
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      phone.actions.arrive(2, ArrivalKind.reported);
      phone.answer(2, right: false);
      phone.actions.arrive(3, ArrivalKind.located);
      await phone.settle();
      expect(phone.queue.isHeld, isTrue);
      expect(phone.queue.waiting, hasLength(5));

      a.fake.isOnline = true;
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.notices, isEmpty);
      expect(states(phone.round.snapshot!), <StationState>[
        StationState.right,
        StationState.wrong,
        StationState.open,
      ]);
    });

    test('drei Stationen auslassen und die vierte erreichen', () async {
      final RallyPlayer a = (await game.running(1, stationCount: 4)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions
        ..arrive(1, ArrivalKind.located)
        ..skip(2)
        ..skip(3)
        ..arrive(4, ArrivalKind.located);
      await phone.settle();
      a.fake.isOnline = true;
      await phone.settle();
      expect(states(phone.round.snapshot!), <StationState>[
        StationState.skipped,
        StationState.skipped,
        StationState.skipped,
        StationState.open,
      ]);
    });

    test('T69: die App wird beendet, dieselben Kennungen gehen los', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone before = await startedPhone(a);
      a.fake.isOnline = false;
      before.actions.arrive(1, ArrivalKind.located);
      before.answer(1);
      await before.settle();
      final List<WaitingAction> waiting = before.queue.waiting;
      before.kill();

      final AppPhone after = AppPhone(a, storage: before.storage);
      expect(after.queue.waiting, waiting);
      await after.settle();
      expect(after.queue.waiting, hasLength(2));

      a.fake.isOnline = true;
      await after.container.read(currentRoundProvider.notifier).refresh();
      await after.settle();
      expect(after.queue.waiting, isEmpty);
      expect(after.round.snapshot!.stations.first.state, StationState.right);
      expect(
        AppPhone(a, storage: before.storage).queue.waiting,
        isEmpty,
        reason: 'gesendet heißt auch am Gerät gelöscht',
      );
    });

    testWidgets('kein Signal vom Netz: nach 15 Sekunden noch einmal', (
      WidgetTester tester,
    ) async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = AppPhone(a);
      await tester.pump();
      await tester.pump();
      a.fake.failNext(const RallyUnavailable());
      phone.actions.arrive(1, ArrivalKind.located);
      await tester.pump();
      await tester.pump();
      expect(phone.queue.isHeld, isTrue);
      expect(phone.queue.waiting, hasLength(1));

      await tester.pump(RoundRules.retryOffline);
      await tester.pump();
      await tester.pump();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.open);
    });

    testWidgets('E-497: ausgeschaltet wartet die Antwort, ohne zu fragen', (
      WidgetTester tester,
    ) async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      final RallyPlayer a = (await RallyGame(world).running(1)).first;
      final AppPhone phone = AppPhone(a);
      await tester.pump();
      await tester.pump();
      world.server.isSwitchedOff = true;
      phone.actions.arrive(1, ArrivalKind.located);
      await tester.pump();
      await tester.pump();
      world.server.isSwitchedOff = false;
      await tester.pump(const Duration(hours: 1));
      await tester.pump();
      expect(phone.queue.waiting, hasLength(1));

      await phone.container.read(currentRoundProvider.notifier).refresh();
      await tester.pump();
      await tester.pump();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.open);
    });

    test('im Hintergrund still, beim Öffnen geht es weiter', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      phone.background();
      a.fake.isOnline = true;
      await phone.settle();
      phone.foreground();
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
    });

    test('eine zu alte App behält die Reihe', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.failNext(const RallyUpdateRequired());
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      expect(phone.queue.waiting, hasLength(1));
      phone.kill();
      final AppPhone updated = AppPhone(a, storage: phone.storage);
      await updated.settle();
      expect(updated.queue.waiting, isEmpty);
      expect(updated.round.snapshot!.stations.first.state, StationState.open);
    });
  });

  group('kaputt machen', () {
    test('die Antwort des Servers geht verloren: es zählt einmal', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      a.fake.loseNextReply();
      phone.answer(1, right: false);
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      final RoundStation station = phone.round.snapshot!.stations.first;
      expect(station.answers, hasLength(1));
      expect(station.state, StationState.secondTry);
      expect(phone.queue.notices, isEmpty);
    });

    test('verlorene Antwort, App weg, Runde vorbei: trotzdem kein falsches '
        '„zu spät“', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      phone.use(_LosesContactAfterBooking(a));
      await phone.settle();
      phone.answer(1);
      await phone.settle();
      expect(phone.queue.waiting, hasLength(1));
      phone.kill();
      await game.pass(const Duration(hours: 2));

      a.fake.isOnline = true;
      final AppPhone later = AppPhone(a, storage: phone.storage);
      await later.settle();
      expect(later.round.snapshot!.state, RoundState.finished);
      expect(later.queue.waiting, isEmpty);
      expect(later.queue.notices, isEmpty);
      expect(later.round.snapshot!.stations.first.state, StationState.right);
    });

    test('zu spät angekommen: gesagt, nicht verschwiegen', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();
      await game.pass(const Duration(hours: 2));
      a.fake.isOnline = true;
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.notices, <ActionNotice>[const AnswerTooLate()]);
    });

    test('T71: die Mitte wird abgelehnt, der Rest läuft weiter', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      phone.actions.arrive(2, ArrivalKind.located);
      phone.answer(2);
      await phone.settle();
      final _RefusesAnswers refusing = _RefusesAnswers(a.phone, station: 1);
      phone.use(refusing);
      a.fake.isOnline = true;
      await phone.settle();

      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.notices, <ActionNotice>[const ActionsLost()]);
      expect(states(phone.round.snapshot!).take(2), <StationState>[
        StationState.skipped,
        StationState.right,
      ]);
    });

    test('mehrere Ablehnungen sind ein Hinweis', () async {
      final RallyPlayer a = (await game.running(2)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      phone.actions.arrive(2, ArrivalKind.located);
      phone.answer(2);
      await phone.settle();
      await a.fakeOnline(() => a.act(const LeaveRound()));
      a.fake.isOnline = true;
      await phone.actions.sendWaiting();
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.notices, <ActionNotice>[const ActionsLost()]);
    });

    test('keine Zahl: die Station bleibt offen und sagt es', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      a.fake.failNext(const AnswerDoesNotFit());
      phone.answer(1);
      await phone.settle();
      expect(phone.queue.notices, <ActionNotice>[const AnswerNotReadable(1)]);
      expect(phone.round.snapshot!.stations.first.state, StationState.open);

      phone.answer(1);
      await phone.settle();
      expect(phone.round.snapshot!.stations.first.state, StationState.right);
    });

    test('T70: eine andere Person meldet sich an', () async {
      final List<RallyPlayer> all = await game.running(2);
      final RallyPlayer a = all.first;
      final RallyPlayer b = all.last;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();

      phone.container.updateOverrides(phone.overridesFor(b));
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect((await b.look()).stations.first.state, StationState.ahead);
    });

    test('Kontowechsel, während eine Aktion unterwegs ist', () async {
      final List<RallyPlayer> all = await game.running(2);
      final RallyPlayer a = all.first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      phone.container.updateOverrides(phone.overridesFor(all.last));
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      // B kann sofort selbst etwas senden, die Reihe von A hält ihn nicht auf.
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect((await all.last.look()).stations.first.state, StationState.open);
    });

    test(
      'Abmelden löscht die Reihe, auch gegen ein spätes Schreiben',
      () async {
        final RallyPlayer a = (await game.running(1)).first;
        final AppPhone phone = await startedPhone(a);
        a.fake.isOnline = false;
        phone.actions.arrive(1, ArrivalKind.located);
        await phone.actions.forgetAccount(a.person.name);
        expect(phone.queue.waiting, isEmpty);
        await phone.settle();
        phone.kill();
        expect(AppPhone(a, storage: phone.storage).queue.waiting, isEmpty);
      },
    );

    test('die Runde ist inzwischen eine andere', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();
      phone.kill();
      await a.fakeOnline(() => a.act(const LeaveRound()));
      final RallyPlayer other = await game.secondPhone(a);
      await game.open(other);
      await other.start();

      a.fake.isOnline = true;
      final AppPhone later = AppPhone(a, storage: phone.storage);
      await later.settle();
      expect(later.queue.waiting, isEmpty);
      expect(later.queue.notices, <ActionNotice>[const ActionsLost()]);
      expect(states(later.round.snapshot!).first, StationState.ahead);
    });

    test('Speicher voll: gesendet wird trotzdem', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = AppPhone(a, storage: _FullStorage());
      await phone.settle();
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      a.fake.isOnline = true;
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.open);
    });

    test('ein hängender Speicher hält das Senden nicht auf', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = AppPhone(a, storage: _HangingStorage());
      await phone.settle();
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
    });

    testWidgets('eine Anfrage ohne Antwort blockiert nicht für immer', (
      WidgetTester tester,
    ) async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = AppPhone(a);
      final _SwallowsOne swallowing = _SwallowsOne(a.phone);
      phone.use(swallowing);
      await tester.pump();
      await tester.pump();
      phone.actions.arrive(1, ArrivalKind.located);
      await tester.pump();
      expect(phone.queue.isHeld, isFalse);
      await tester.pump(RoundActionsNotifier.replyTimeout);
      expect(phone.queue.isHeld, isTrue);
      await tester.pump(RoundRules.retryOffline);
      await tester.pump();
      await tester.pump();
      expect(phone.queue.waiting, isEmpty);
      expect(swallowing.operations, hasLength(2));
      expect(swallowing.operations.toSet(), hasLength(1));
    });

    test('Umstellen der Sprache verliert nichts', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = AppPhone(a, storage: _FullStorage());
      await phone.settle();
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();
      final RallyPlayer inEnglish = await game.secondPhone(a);
      phone.container.updateOverrides(phone.overridesFor(inEnglish));
      await phone.settle();
      expect(phone.queue.waiting, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.right);
    });

    test('nach dem Zeitende nimmt die App nichts Neues an', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      phone.elapsed += const Duration(minutes: 60);
      phone.answer(1);
      expect(phone.queue.waiting, isEmpty);
      expect(phone.queue.notices, <ActionNotice>[const AnswerTooLate()]);
    });

    test('was vor dem Zeitende getippt wurde, zählt bis 60 Sekunden '
        'danach', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();
      await game.pass(const Duration(minutes: 60, seconds: 59));
      a.fake.isOnline = true;
      await phone.settle();
      expect(phone.queue.notices, isEmpty);
      expect(phone.round.snapshot!.stations.first.state, StationState.right);
    });

    test('ein kaputter Eintrag reißt die anderen nicht mit', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      final List<WaitingAction> waiting = phone.queue.waiting;
      phone.kill();
      final String key = KeyValueRoundQueueStore.storageKeyFor(a.person.name);
      final String good = phone.storage.readString(key)!;
      await phone.storage.writeString(
        key,
        good.replaceFirst('[', '[{"kind":"fliegen"},'),
      );
      expect(AppPhone(a, storage: phone.storage).queue.waiting, waiting);
    });
  });

  group('Hinweise', () {
    test('gelesen ist gelesen', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      phone.elapsed += const Duration(minutes: 60);
      phone.actions.arrive(1, ArrivalKind.located);
      expect(phone.queue.notices, isEmpty, reason: 'eine Ankunft ist nichts');
      phone.answer(1);
      expect(phone.queue.notices, isEmpty, reason: 'nie angekommen');
    });
  });

  group('Handlungen, die Netz brauchen', () {
    test('zuerst geht hinaus, was wartet', () async {
      final List<RallyPlayer> all = await game.running(2);
      final RallyPlayer a = all.first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      phone.answer(1);
      await phone.settle();
      a.fake.isOnline = true;
      await phone.actions.perform(const LeaveRound());
      expect((await all.last.look()).stations.first.state, StationState.right);
      expect(phone.queue.notices, isEmpty);
    });

    test('ohne Netz wird nicht gegangen und nichts weggeworfen', () async {
      final RallyPlayer a = (await game.running(1)).first;
      final AppPhone phone = await startedPhone(a);
      a.fake.isOnline = false;
      phone.actions.arrive(1, ArrivalKind.located);
      await phone.settle();
      await expectLater(
        phone.actions.perform(const LeaveRound()),
        throwsA(isA<RallyOffline>()),
      );
      expect(phone.queue.waiting, hasLength(1));
    });

    test('der zweite Druck nimmt dieselbe Kennung', () async {
      final List<RallyPlayer> all = await game.running(2);
      final AppPhone phone = await startedPhone(all.first);
      all.first.fake.loseNextReply();
      await expectLater(
        phone.actions.perform(const EndRound()),
        throwsA(isA<RallyOffline>()),
      );
      final RoundReply reply = await phone.actions.perform(const EndRound());
      expect(reply.outcome, isA<Applied>());
    });
  });

  test('ist die Seite zu, geht die Reihe trotzdem hinaus', () async {
    final RallyPlayer player = (await game.running(1)).first;
    final AppPhone phone = AppPhone(player, isListening: false);
    final ProviderSubscription<Object?> page = phone.container.listen(
      roundActionsProvider,
      (_, _) {},
    );
    await phone.settle();
    player.fake.isOnline = false;
    phone.actions.arrive(1, ArrivalKind.reported);
    phone.answer(1);
    await phone.settle();
    expect(phone.queue.waiting, hasLength(2));

    page.close();
    player.fake.isOnline = true;
    await phone.container.read(currentRoundProvider.notifier).refresh();
    await phone.settle();

    expect((await player.look()).stations.first.points, 100);
  });
}

extension on RallyPlayer {
  /// Handelt am Funkloch vorbei, als stünde die Person an ihrem anderen Handy.
  Future<void> fakeOnline(Future<void> Function() body) async {
    fake.isOnline = true;
    await body();
    fake.isOnline = false;
  }
}

/// Ein Speicher, der nichts behält.
class _FullStorage extends _BrokenStorage {
  @override
  Future<void> writeString(String key, String value) async {}
}

/// Ein Speicher, dessen Schreiben nie fertig wird.
class _HangingStorage extends _BrokenStorage {
  @override
  Future<void> writeString(String key, String value) =>
      Completer<void>().future;
}

abstract class _BrokenStorage implements KeyValueStore {
  @override
  bool? readBool(String key) => null;

  @override
  String? readString(String key) => null;

  @override
  Future<void> writeBool(String key, bool value) async {}

  @override
  Future<void> remove(String key) async {}
}

abstract class _Through implements RallyRounds {
  _Through(this.inner);

  final RallyRounds inner;

  @override
  Future<RoundSnapshot?> current() => inner.current();

  @override
  Stream<RoundUpdate> watch(RoundId id) => inner.watch(id);

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) =>
      inner.open(request, operationId);

  @override
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  }) => inner.join(code, name, operationId, leaveOther: leaveOther);

  @override
  Future<RoundPreview> preview(RoundCode code) => inner.preview(code);

  @override
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  ) => inner.openPlanned(request, operationId);

  @override
  Future<List<RoundSnapshot>> appointments() => inner.appointments();
}

/// Der Server lehnt jede Antwort an einer Station ab.
class _RefusesAnswers extends _Through {
  _RefusesAnswers(super.inner, {required this.station});

  final int station;

  @override
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId) =>
      action is AnswerStation && action.station == station
      ? Future<RoundReply>.error(const RoundRequestRejected('test'))
      : inner.act(id, action, operationId);
}

/// Die erste Aktion verschwindet spurlos.
class _SwallowsOne extends _Through {
  _SwallowsOne(super.inner);

  final List<String> operations = <String>[];

  @override
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId) {
    operations.add(operationId);
    return operations.length == 1
        ? Completer<RoundReply>().future
        : inner.act(id, action, operationId);
  }
}

/// Der Server bucht, und auf dem Rückweg reißt das Netz ab.
class _LosesContactAfterBooking extends _Through {
  _LosesContactAfterBooking(this.player) : super(player.phone);

  final RallyPlayer player;

  @override
  Future<RoundReply> act(
    RoundId id,
    RoundAction action,
    String operationId,
  ) async {
    await inner.act(id, action, operationId);
    player.fake.isOnline = false;
    throw const RallyOffline();
  }
}
