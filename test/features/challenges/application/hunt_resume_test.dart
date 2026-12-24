import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eine Jagd übersteht den Neustart, „als hätte man nie aufgehört" (E-65).
///
/// Ein Neustart ist hier ein **zweiter** `ProviderContainer` auf demselben
/// Gerätespeicher: nichts aus dem ersten lebt weiter außer dem, was auf der
/// Platte steht. Der Speicher ist die echte `KeyValueActiveHuntStore`, damit
/// auch JSON und Schlüssel je Konto mitgeprüft sind.
void main() {
  late InMemoryKeyValueStore device;
  late DateTime now;

  setUp(() {
    device = InMemoryKeyValueStore();
    now = DateTime(2026, 12, 18, 10);
  });

  /// Ein App-Start als [account] mit dem Faktenbestand [facts].
  ProviderContainer launch({
    String? account,
    List<Fact>? facts,
    Future<List<Fact>> Function()? loadFacts,
  }) {
    final List<Fact> bestand = facts ?? _facts(4);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        huntAccountProvider.overrideWith((ref) => ref.watch(_accountProvider)),
        _accountProvider.overrideWith(() => _Account(account)),
        activeHuntStoreForAccountProvider.overrideWith(
          (ref, String? who) => KeyValueActiveHuntStore(device, account: who),
        ),
        allFactsProvider.overrideWith(
          (ref) => loadFacts == null ? Future.value(bestand) : loadFacts(),
        ),
        huntClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Liest den Lauf nach dem Start, sobald die Wiederherstellung fertig ist.
  Future<HuntRun?> resumed(ProviderContainer container) async {
    container.listen(huntRunProvider, (_, _) {});
    await pumpEventQueue();
    return container.read(huntRunProvider);
  }

  String? raw(String? account) =>
      device.readString(KeyValueActiveHuntStore.storageKeyFor(account));

  test('Neustart mitten in der Jagd: Station, Ausgänge, Coins, Beginn und '
      'Plan sind wieder da', () async {
    final ProviderContainer first = launch();
    final HuntRunNotifier hunt = first.read(huntRunProvider.notifier);
    await hunt.start(_plan(4, difficulty: PuzzleDifficulty.schwer));
    now = now.add(const Duration(minutes: 5));
    await hunt.solveStop(0, coins: 25);
    await hunt.skipStop(1);
    await hunt.addFactCoins(3, 4);
    final HuntRun before = first.read(huntRunProvider)!;

    final HuntRun? after = await resumed(launch());

    expect(after, isNotNull);
    expect(after!.currentStopIndex, 2);
    expect(
      <HuntStopStatus>[for (final HuntRunStop stop in after.stops) stop.status],
      <HuntStopStatus>[
        HuntStopStatus.solved,
        HuntStopStatus.skipped,
        HuntStopStatus.pending,
        HuntStopStatus.pending,
      ],
    );
    expect(
      <int>[for (final HuntRunStop stop in after.stops) stop.coinsEarned],
      <int>[25, 0, 4, 0],
    );
    expect(after.coinsEarned, before.coinsEarned);
    expect(after.startedAt.isAtSameMomentAs(before.startedAt), isTrue);
    expect(after.finishedAt, isNull);
    expect(after.plan.difficulty, PuzzleDifficulty.schwer);
    expect(after.plan.duration, HuntDuration.sixty);
    expect(
      <int>[for (final HuntStop stop in after.plan.stops) stop.fact.id.value],
      <int>[1, 2, 3, 4],
    );
    expect(after.currentStop.stop.puzzle.id, 'p-3');
  });

  test('nach dem Neustart lässt sich weiterspielen bis zum Ende', () async {
    final ProviderContainer first = launch();
    await first.read(huntRunProvider.notifier).start(_plan(2));
    await first.read(huntRunProvider.notifier).solveStop(0, coins: 10);

    final ProviderContainer second = launch();
    await resumed(second);
    now = now.add(const Duration(minutes: 30));
    await second.read(huntRunProvider.notifier).missStop(1);

    final HuntRun run = second.read(huntRunProvider)!;
    expect(run.isFinished, isTrue);
    expect(run.duration, const Duration(minutes: 30));
    expect(
      (jsonDecode(raw(null)!) as Map<String, Object?>)['finishedAtUs'],
      isNotNull,
    );
  });

  test('Neustart zwischen letzter Station und Ergebnis: das Ergebnis mit '
      'der echten Dauer', () async {
    final ProviderContainer first = launch();
    await first.read(huntRunProvider.notifier).start(_plan(2));
    await first.read(huntRunProvider.notifier).solveStop(0, coins: 10);
    now = now.add(const Duration(minutes: 47));
    await first.read(huntRunProvider.notifier).solveStop(1, coins: 15);

    final HuntRun? after = await resumed(launch());

    expect(after!.isFinished, isTrue);
    expect(after.duration, const Duration(minutes: 47));
    expect(after.coinsEarned, 25);
  });

  test('aufgedeckte Weg-Hinweise überstehen den Neustart (D17)', () async {
    final ProviderContainer first = launch();
    final HuntRunNotifier hunt = first.read(huntRunProvider.notifier);
    await hunt.start(_plan(3));
    await hunt.unlockHint(0, 1);
    await hunt.unlockHint(0, 1);
    await hunt.unlockHint(1, 2);

    final HuntRun? after = await resumed(launch());

    expect(after!.stops[0].unlockedHintIndices, <int>[1]);
    expect(after.stops[1].unlockedHintIndices, <int>[2]);
    expect(after.stops[2].unlockedHintIndices, isEmpty);
    expect(after.toActiveHunt()!.unlockedHintIndices, <int>[1]);
  });

  test(
    'der Hinweis „fortgesetzt" kommt genau nach einer Wiederherstellung',
    () async {
      final ProviderContainer first = launch();
      await first.read(huntRunProvider.notifier).start(_plan(4));
      await first.read(huntRunProvider.notifier).skipStop(0);
      expect(first.read(huntResumedProvider), isNull);

      final ProviderContainer second = launch();
      await resumed(second);

      expect(
        second.read(huntResumedProvider),
        const HuntResumed(stationOrdinal: 2, stationCount: 4),
      );
      second.read(huntResumedProvider.notifier).dismiss();
      expect(second.read(huntResumedProvider), isNull);
    },
  );

  test('fehlt ein Fakt inzwischen, wird die Jagd verworfen und der Speicher '
      'geleert', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(3));
    expect(raw(null), isNotNull);

    final ProviderContainer second = launch(facts: <Fact>[_fact(1), _fact(3)]);
    expect(await resumed(second), isNull);

    expect(raw(null), isNull);
    expect(second.read(activeHuntProvider), isNull);
    expect(second.read(huntResumedProvider), isNull);
  });

  test('fehlt ein Rätsel inzwischen, wird die Jagd ebenso verworfen', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(3));
    final Fact changed = _fact(2).copyWith(puzzles: <FactPuzzle>[_puzzle(99)]);

    final ProviderContainer second = launch(
      facts: <Fact>[_fact(1), changed, _fact(3)],
    );

    expect(await resumed(second), isNull);
    expect(raw(null), isNull);
  });

  test('eine Station ohne Koordinate wird ebenso verworfen', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(2));
    final Fact moved = Fact(
      id: const FactId(2),
      content: const FactText(title: 'Fakt 2'),
      puzzles: <FactPuzzle>[_puzzle(2)],
    );

    expect(await resumed(launch(facts: <Fact>[_fact(1), moved])), isNull);
    expect(raw(null), isNull);
  });

  test(
    'lässt sich der Bestand nicht laden, bleibt die Jagd gespeichert',
    () async {
      await launch().read(huntRunProvider.notifier).start(_plan(2));
      final String? stored = raw(null);

      final ProviderContainer offline = launch(
        loadFacts: () => Future<List<Fact>>.error(Exception('kein Netz')),
      );
      expect(await resumed(offline), isNull);

      expect(raw(null), stored);
      expect(await resumed(launch()), isNotNull);
    },
  );

  test('kommen die Fakten erst später, geht die Jagd dann weiter', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(2));
    bool online = false;
    final ProviderContainer second = launch(
      loadFacts: () => online
          ? Future<List<Fact>>.value(_facts(4))
          : Future<List<Fact>>.error(const FormatException('kein Netz')),
    );
    expect(await resumed(second), isNull);

    online = true;
    second.invalidate(allFactsProvider);
    await pumpEventQueue();

    expect(second.read(huntRunProvider)!.stops, hasLength(2));
    expect(second.read(huntResumedProvider), isNotNull);
  });

  test(
    'eine alte Nutzlast der Fassung 2 wird verworfen und gelöscht',
    () async {
      await device.writeString(
        KeyValueActiveHuntStore.storageKey,
        jsonEncode(<String, Object?>{
          'v': 2,
          'stationOrdinal': 1,
          'stationCount': 2,
          'stationTitle': 'Fakt 1',
          'lat': 49.0,
          'lng': 12.0,
          'hintIndices': <int>[],
          'difficulty': 'leicht',
          'durationMinutes': 30,
        }),
      );

      expect(await resumed(launch()), isNull);
      expect(raw(null), isNull);
    },
  );

  test('ein anderes Konto sieht die Jagd nie, auch nicht nach einem '
      'Neustart', () async {
    await launch(account: 'a').read(huntRunProvider.notifier).start(_plan(2));

    expect(await resumed(launch(account: 'b')), isNull);
    expect(await resumed(launch()), isNull, reason: 'auch kein Gast');
    expect(raw('a'), isNotNull, reason: 'die Jagd von a bleibt bei a');
    expect(await resumed(launch(account: 'a')), isNotNull);
  });

  test('ein Kontowechsel nimmt die laufende Jagd aus dem Zustand', () async {
    final ProviderContainer container = launch(account: 'a');
    await container.read(huntRunProvider.notifier).start(_plan(2));

    container.read(_accountProvider.notifier).set('b');
    await pumpEventQueue();

    expect(container.read(huntRunProvider), isNull);
    expect(container.read(activeHuntProvider), isNull);
    expect(raw('b'), isNull);
  });

  test('abmelden nimmt die Jagd aus dem Zustand, der Gast bekommt seine '
      'eigene zurück', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(3));
    final ProviderContainer container = launch(account: 'a');
    await container.read(huntRunProvider.notifier).start(_plan(2));

    container.read(_accountProvider.notifier).set(null);
    final HuntRun? guest = await resumed(container);

    expect(guest, isNotNull);
    expect(guest!.stops, hasLength(3));
  });

  test('ein Gast, der sich mitten in der Jagd anmeldet, spielt weiter, und '
      'die Jagd zieht in sein Konto um', () async {
    final ProviderContainer container = launch();
    await container.read(huntRunProvider.notifier).start(_plan(2));
    await container.read(huntRunProvider.notifier).solveStop(0, coins: 10);

    container.read(_accountProvider.notifier).set('a');
    await pumpEventQueue();

    expect(container.read(huntRunProvider)!.currentStopIndex, 1);
    await pumpEventQueue();
    expect(raw('a'), isNotNull);
    expect(raw(null), isNull);
    expect((await resumed(launch(account: 'a')))!.coinsEarned, 10);
  });

  test('eine neue Jagd während der Wiederherstellung wird nicht '
      'überschrieben', () async {
    await launch().read(huntRunProvider.notifier).start(_plan(3));
    final Completer<List<Fact>> slow = Completer<List<Fact>>();
    final ProviderContainer second = launch(loadFacts: () => slow.future);
    second.listen(huntRunProvider, (_, _) {});
    await second.read(huntRunProvider.notifier).start(_plan(2));

    slow.complete(_facts(4));
    await pumpEventQueue();

    expect(second.read(huntRunProvider)!.stops, hasLength(2));
    expect(second.read(huntResumedProvider), isNull);
  });

  test(
    'end() ohne laufende Jagd leert trotzdem einen Rest im Speicher',
    () async {
      // E-65, zweite Folge: `end()` räumt auch bei `state == null` auf. Kehrte
      // es sofort zurück, bliebe ein Eintrag liegen, bis die nächste Jagd ihn
      // überschreibt.
      await launch().read(huntRunProvider.notifier).start(_plan(2));
      final ProviderContainer offline = launch(
        loadFacts: () => Future<List<Fact>>.error(Exception('kein Netz')),
      );
      await resumed(offline);

      await offline.read(huntRunProvider.notifier).end();

      expect(raw(null), isNull);
    },
  );

  test('eine Wiederherstellung, die erst nach einem Kontowechsel fertig '
      'wird, setzt nichts mehr', () async {
    await launch(account: 'a').read(huntRunProvider.notifier).start(_plan(2));
    final Completer<List<Fact>> slow = Completer<List<Fact>>();
    final ProviderContainer container = launch(
      account: 'a',
      loadFacts: () => slow.future,
    );
    container.listen(huntRunProvider, (_, _) {});

    container.read(_accountProvider.notifier).set('b');
    container.read(huntRunProvider);
    slow.complete(_facts(4));
    await pumpEventQueue();

    expect(container.read(huntRunProvider), isNull);
    expect(container.read(huntResumedProvider), isNull);
  });

  test('forgetAccount nimmt die laufende Jagd dieses Kontos, keine '
      'fremde', () async {
    final ProviderContainer container = launch(account: 'a');
    final HuntRunNotifier hunt = container.read(huntRunProvider.notifier);
    await hunt.start(_plan(2));

    await hunt.forgetAccount('x');
    expect(container.read(huntRunProvider), isNotNull);

    await hunt.forgetAccount('a');
    expect(container.read(huntRunProvider), isNull);
    expect(raw('a'), isNull);
  });

  test('der flüchtige Standard bleibt ohne Override je Konto getrennt', () {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      identical(
        container.read(activeHuntStoreForAccountProvider('a')),
        container.read(activeHuntStoreForAccountProvider('b')),
      ),
      isFalse,
    );
    expect(container.read(activeHuntStoreProvider), isA<ActiveHuntStore>());
  });
}

final NotifierProvider<_Account, String?> _accountProvider =
    NotifierProvider<_Account, String?>(() => _Account(null));

class _Account extends Notifier<String?> {
  _Account(this._initial);

  final String? _initial;

  @override
  String? build() => _initial;

  void set(String? account) => state = account;
}

List<Fact> _facts(int count) => <Fact>[
  for (int i = 1; i <= count; i++) _fact(i),
];

HuntPlan _plan(
  int stopCount, {
  PuzzleDifficulty difficulty = PuzzleDifficulty.leicht,
}) => HuntPlan(
  stops: <HuntStop>[
    for (int i = 1; i <= stopCount; i++)
      HuntStop(fact: _fact(i), puzzle: _puzzle(i)),
  ],
  difficulty: difficulty,
  duration: HuntDuration.sixty,
);

Fact _fact(int id) => Fact(
  id: FactId(id),
  content: FactText(title: 'Fakt $id'),
  coordinates: FactCoordinates(latitude: 48.0 + id, longitude: 11.0 + id),
  puzzles: <FactPuzzle>[_puzzle(id)],
);

FactPuzzle _puzzle(int factId) => FactPuzzle(
  id: 'p-$factId',
  question: 'Wie viele Löwen bewachen das Tor?',
  type: 'inschrift',
  difficulty: PuzzleDifficulty.leicht,
  confidence: 'curated',
);
