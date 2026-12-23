import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/simulated_fixes.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Vorschlag und Rundgang im Betrieb (RG4), L13 bis L17 und L21 bis L26 aus
/// `docs/rebuild/nv1-rundgang-faelle.md`.
void main() {
  late InMemoryKeyValueStore device;
  late DateTime now;
  late String? account;
  late Future<List<Fact>> Function() loadFacts;
  late List<FactId> alreadyCollected;
  final List<Fact> facts = <Fact>[
    for (int n = 1; n <= 5; n++) factAt(100 + n, north: 200.0 * n),
  ];

  setUp(() {
    device = InMemoryKeyValueStore();
    now = tourStartedAt;
    account = null;
    loadFacts = () async => facts;
    alreadyCollected = const <FactId>[];
  });

  /// Öffnet die App: neuer Zustand über demselben Gerätespeicher.
  Future<ProviderContainer> open({KeyValueStore? store}) async {
    final Map<String?, ActiveTourStore> stores = <String?, ActiveTourStore>{};
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourClockProvider.overrideWithValue(() => now),
        _accountProvider.overrideWith(() => _Account(account)),
        tourAccountProvider.overrideWith((ref) => ref.watch(_accountProvider)),
        collectedFactsAccountProvider.overrideWith(
          (ref) => ref.watch(_accountProvider),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(alreadyCollected),
        ),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) => stores.putIfAbsent(
            account,
            () => KeyValueActiveTourStore(store ?? device, account: account),
          ),
        ),
        allFactsProvider.overrideWith((ref) {
          ref.watch(collectedFactsAccountProvider);
          return loadFacts();
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen<ActiveTour?>(activeTourProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  ActiveTourNotifier tour(ProviderContainer container) =>
      container.read(activeTourProvider.notifier);

  ActiveTour? state(ProviderContainer container) =>
      container.read(activeTourProvider);

  TourRun run(ProviderContainer container) =>
      (state(container)! as TourRunning).run;

  SavedTour? saved([String? account]) =>
      KeyValueActiveTourStore(device, account: account).read();

  TourPlan plan([List<Fact>? stops]) => TourPlan(
    start: center,
    minutes: 90,
    stops: stops ?? facts,
    topics: const <FactTopic>{FactTopic.history},
    removed: <FactId>{const FactId(7)},
  );

  Future<void> signInAs(ProviderContainer container, String? account) async {
    container.read(_accountProvider.notifier).change(account);
    await pumpEventQueue();
  }

  group('Vorschlag', () {
    test('L24: 24 Stunden lang da, eine Sekunde später weg', () async {
      tour(await open()).propose(plan());
      await pumpEventQueue();

      now = tourStartedAt.add(const Duration(hours: 24));
      final TourPlan again = (state(await open())! as TourProposed).plan;
      expect(again.start, center);
      expect(again.minutes, 90);
      expect(again.topics, <FactTopic>{FactTopic.history});
      expect(again.removed, <FactId>{const FactId(7)});
      expect(again.stops, facts);

      now = now.add(const Duration(seconds: 1));
      expect(state(await open()), isNull);
      expect(saved(), isNull);
    });

    test('ein verschwundener Stopp fällt beim Öffnen heraus', () async {
      tour(await open()).propose(plan());
      await pumpEventQueue();
      now = later(60);
      loadFacts = () async => facts.sublist(1);
      final ProviderContainer container = await open();
      expect((state(container)! as TourProposed).plan.stops, facts.sublist(1));

      // Das ist keine Änderung durch die Person, die Frist läuft weiter.
      expect((state(container)! as TourProposed).changedAt, tourStartedAt);

      loadFacts = () async => <Fact>[factAt(999)];
      expect(state(await open()), isNull);
      expect(saved(), isNull);
    });

    test('verwerfen leert den Speicher', () async {
      final ProviderContainer container = await open();
      tour(container).propose(plan());
      tour(container).finish();
      await pumpEventQueue();
      expect(state(container), isNull);
      expect(saved(), isNull);
    });

    test('während eines Rundgangs ändert ein Vorschlag nichts', () async {
      final ProviderContainer container = await open();
      tour(container)
        ..propose(plan())
        ..setOff()
        ..propose(plan(facts.sublist(3)));
      expect(run(container).stops, hasLength(5));
    });
  });

  group('Losgehen', () {
    test('L25: seit dem Planen Gesammeltes fehlt in der Route', () async {
      final ProviderContainer container = await open();
      tour(container).propose(plan());
      for (final int id in <int>[101, 103]) {
        await container
            .read(collectedFactsProvider.notifier)
            .collect(FactId(id));
      }
      expect(tour(container).setOff(), (started: true, alreadyCollected: 2));
      expect(run(container).stops.map((TourRunStop stop) => stop.factId), <int>[
        102,
        104,
        105,
      ]);
      await pumpEventQueue();
      expect(saved(), isA<SavedTourRun>());
    });

    test('L25: ist alles gesammelt, geht es nicht los', () async {
      final ProviderContainer container = await open();
      tour(container).propose(plan(<Fact>[facts.first]));
      await container
          .read(collectedFactsProvider.notifier)
          .collect(const FactId(101));
      expect(tour(container).setOff(), (started: false, alreadyCollected: 1));
      expect(state(container), isA<TourProposed>());
    });

    test('zweimal getippt gibt einen Rundgang', () async {
      final ProviderContainer container = await open();
      tour(container)
        ..propose(plan())
        ..setOff();
      final TourRun first = run(container);
      now = later(1);
      expect(tour(container).setOff(), (started: false, alreadyCollected: 0));
      expect(run(container), same(first));
    });
  });

  /// Geöffnet und losgegangen.
  Future<ProviderContainer> walking({KeyValueStore? store}) async {
    final ProviderContainer container = await open(store: store);
    tour(container)
      ..propose(plan())
      ..setOff();
    return container;
  }

  void locateAll(ProviderContainer container, Iterable<SimulatedFix> fixes) {
    for (final SimulatedFix fix in fixes) {
      now = now.add(const Duration(seconds: 1));
      tour(
        container,
      ).locate(fix.at, accuracyInMeters: fix.accuracyInMeters, isWalking: true);
    }
  }

  void locate(
    ProviderContainer container,
    double north, {
    double accuracy = 5,
    bool isWalking = true,
  }) => tour(container).locate(
    offsetPosition(north: north),
    accuracyInMeters: accuracy,
    isWalking: isWalking,
  );

  group('Meter', () {
    test('L13: zehn Minuten im Stehen sind 0 m', () async {
      for (final double accuracy in <double>[5, 10, 15, 20, 25]) {
        for (int seed = 1; seed <= 20; seed++) {
          final ProviderContainer container = await walking();
          locateAll(
            container,
            simulatedFixes(
              seconds: 600,
              accuracyInMeters: accuracy,
              memoryInSeconds: 60,
              seed: seed,
            ),
          );
          expect(
            run(container).walkedInMeters,
            0,
            reason: '$accuracy m genau, Startwert $seed',
          );
          tour(container).finish();
          await pumpEventQueue();
        }
      }
    });

    test('L13: auch mit Fehlern, die nicht zusammenhängen', () async {
      final ProviderContainer container = await walking();
      locateAll(
        container,
        // 4,5 m Streuung je Achse, gemeldet als 10 m.
        simulatedFixes(
          seconds: 600,
          accuracyInMeters: 4.5 * 1.515,
        ).map((SimulatedFix fix) => (at: fix.at, accuracyInMeters: 10)),
      );
      expect(run(container).walkedInMeters, 0);
    });

    test('L13: wer nach 240 m stehen bleibt, behält rund 240 m', () async {
      double sum = 0;
      for (int seed = 1; seed <= 20; seed++) {
        final ProviderContainer container = await walking();
        int second = 0;
        locateAll(
          container,
          simulatedFixes(
            seconds: 800,
            accuracyInMeters: 10,
            memoryInSeconds: 45,
            seed: seed,
          ).map((SimulatedFix fix) {
            final double north = 1.2 * math.min(second++, 200);
            return (
              at: MapPosition(
                latitude: fix.at.latitude + north / 111195,
                longitude: fix.at.longitude,
              ),
              accuracyInMeters: 10,
            );
          }),
        );
        sum += run(container).walkedInMeters;
        tour(container).finish();
        await pumpEventQueue();
      }
      expect(sum / 20, closeTo(240, 40));
    });

    test('L14: 720 m geradeaus sind 650 bis 790 m', () async {
      final ProviderContainer container = await walking();
      locateAll(
        container,
        simulatedFixes(
          seconds: 601,
          accuracyInMeters: 4.5 * 1.515,
          metersPerSecond: 1.2,
        ).map((SimulatedFix fix) => (at: fix.at, accuracyInMeters: 10)),
      );
      expect(run(container).walkedInMeters, inInclusiveRange(650, 790));
    });

    test('L15: Sprung und Fahrt zählen nicht, danach geht es weiter', () async {
      final ProviderContainer container = await walking();
      locate(container, 0);
      locate(container, 201);
      expect(run(container).walkedInMeters, 0);
      locate(container, 241);
      expect(run(container).walkedInMeters, closeTo(40, 0.1));
      locate(container, 341, isWalking: false);
      expect(run(container).walkedInMeters, closeTo(40, 0.1));
      locate(container, 371);
      expect(run(container).walkedInMeters, closeTo(70, 0.1));
    });

    test('L16: bei 20 m Genauigkeit zählen erst 80 m', () async {
      final ProviderContainer container = await walking();
      locate(container, 0, accuracy: 20);
      locate(container, 79, accuracy: 20);
      expect(run(container).walkedInMeters, 0);
      locate(container, 80.01, accuracy: 20);
      expect(run(container).walkedInMeters, closeTo(80, 0.1));
    });

    test('nach einem Neustart zählt der Weg dazwischen nicht', () async {
      final ProviderContainer before = await walking();
      locate(before, 0);
      locate(before, 30);
      await pumpEventQueue();
      final ProviderContainer after = await open();
      locate(after, 150);
      expect(run(after).walkedInMeters, closeTo(30, 0.1));
      locate(after, 180);
      expect(run(after).walkedInMeters, closeTo(60, 0.1));
    });

    test('L9, L12: angekommen ab 50 m und mit höchstens 30 m', () async {
      final ProviderContainer container = await walking();
      for (final Fact fact in facts) {
        tour(container).collectedHere(fact.id);
      }
      // Der Startpunkt der Tests rechnet mit 111.320 m je Grad, das sind bis
      // hierher unter 1 cm Unterschied.
      locate(container, 0, accuracy: 31);
      expect(run(container).phase, TourPhase.returning);
      locate(container, 51);
      expect(run(container).phase, TourPhase.returning);
      locate(container, 49.9, accuracy: 30);
      expect(run(container).phase, TourPhase.arrived);
    });
  });

  group('Sammeln', () {
    test('die Sammlung erreicht Stopps, der Zeiger bleibt', () async {
      final ProviderContainer container = await walking();
      await container.read(collectedFactsProvider.notifier).replaceAll(
        const <FactId>[FactId(103), FactId(999)],
      );
      await pumpEventQueue();
      expect(run(container).reachedCount, 1);
      expect(run(container).nextStopIndex, 0);
      expect(run(container).detours, isEmpty);

      tour(container).collectedHere(const FactId(104));
      expect(run(container).nextStopIndex, 4);
      tour(container)
        ..skip(const FactId(105))
        ..restore(const FactId(105))
        ..skip(const FactId(101));
      expect(run(container).nextStopIndex, 4);
    });

    test('was ohne laufende App dazukam, gilt nach dem Öffnen', () async {
      await walking();
      await pumpEventQueue();
      alreadyCollected = const <FactId>[FactId(102)];
      final ProviderContainer after = await open();
      expect(run(after).reachedCount, 1);
      expect(run(after).nextStopIndex, 0);
    });
  });

  group('Fakten', () {
    test('L8: ohne Verbindung wartet der Rundgang und bleibt liegen', () async {
      await walking();
      await pumpEventQueue();
      for (final Future<List<Fact>> Function() broken
          in <Future<List<Fact>> Function()>[
            () => Future<List<Fact>>.error(StateError('kein Netz')),
            () async => <Fact>[],
          ]) {
        loadFacts = broken;
        final ProviderContainer container = await open();
        expect(state(container), isA<TourWaiting>());
        expect(saved(), isA<SavedTourRun>());

        loadFacts = () async => facts;
        container.invalidate(allFactsProvider);
        await pumpEventQueue();
        expect(run(container).phase, TourPhase.underway);
      }
    });

    test('auch wartend lässt er sich beenden', () async {
      tour(await walking()).collectedHere(const FactId(101));
      await pumpEventQueue();
      loadFacts = () => Future<List<Fact>>.error(StateError('kein Netz'));
      final ProviderContainer container = await open();
      tour(container).end();
      expect(run(container).phase, TourPhase.ended);
      tour(container).finish();
      await pumpEventQueue();
      expect(saved(), isNull);
    });

    test(
      'ein verschwundener Stopp ist beim Öffnen schon übersprungen',
      () async {
        final ProviderContainer before = await walking();
        for (final int id in <int>[101, 102, 103, 104]) {
          tour(before).collectedHere(FactId(id));
        }
        await pumpEventQueue();
        loadFacts = () async => facts.sublist(0, 4);
        expect(run(await open()).phase, TourPhase.returning);
        loadFacts = () async => facts;
        expect(run(await open()).phase, TourPhase.underway);
      },
    );
  });

  group('Beenden', () {
    test('U13: ohne erreichten Stopp gibt es kein Ergebnis', () async {
      final ProviderContainer container = await walking();
      tour(container)
        ..skip(const FactId(101))
        ..end();
      expect(state(container), isNull);
      await pumpEventQueue();
      expect(saved(), isNull);
    });

    test('U8: gibt es keine Geschichte mehr, sagt es der Rundgang', () async {
      final ProviderContainer container = await walking();
      expect(run(container).hasOnlyLostStops, isFalse);
      loadFacts = () async => <Fact>[factAt(900, north: 50)];
      container.invalidate(allFactsProvider);
      await pumpEventQueue();
      expect(run(container).hasOnlyLostStops, isTrue);
      expect(run(container).isGone(101), isTrue);
    });

    test('U8: ausgelassene Stopps sind nicht verschwunden', () async {
      final ProviderContainer container = await walking();
      for (final Fact stop in facts) {
        tour(container).skip(stop.id);
      }
      expect(run(container).hasOnlyLostStops, isFalse);
    });
  });

  group('Zurück aus dem Hintergrund', () {
    void leaveAndReturn(ProviderContainer container, Duration away) {
      final AppForegroundNotifier app = container.read(
        appForegroundProvider.notifier,
      )..apply(AppLifecycleState.paused);
      now = now.add(away);
      app.apply(AppLifecycleState.resumed);
    }

    test('ein Vorschlag hält 24 Stunden', () async {
      final ProviderContainer container = await open();
      tour(container).propose(plan());
      leaveAndReturn(container, const Duration(hours: 24));
      expect(state(container), isA<TourProposed>());
      leaveAndReturn(container, const Duration(seconds: 1));
      expect(state(container), isNull);
      await pumpEventQueue();
      expect(saved(), isNull);
    });

    test('ein Rundgang hält 7 Tage und fragt ab 24 Stunden', () async {
      final ProviderContainer container = await walking();
      leaveAndReturn(container, const Duration(hours: 24));
      expect((state(container)! as TourRunning).isAsking, isFalse);
      leaveAndReturn(container, const Duration(seconds: 1));
      expect((state(container)! as TourRunning).isAsking, isTrue);
      leaveAndReturn(container, const Duration(days: 6, seconds: -1));
      expect(state(container), isA<TourRunning>());
      leaveAndReturn(container, const Duration(seconds: 1));
      expect(state(container), isNull);
      await pumpEventQueue();
      expect(saved(), isNull);
    });

    test('ein Ergebnis hält 24 Stunden', () async {
      final ProviderContainer container = await walking();
      tour(container)
        ..collectedHere(const FactId(101))
        ..end();
      leaveAndReturn(container, const Duration(hours: 24));
      expect(run(container).phase, TourPhase.ended);
      leaveAndReturn(container, const Duration(seconds: 1));
      expect(state(container), isNull);
    });

    test('U10: eine Ortung beantwortet die Frage nicht', () async {
      final ProviderContainer container = await walking();
      now = now.add(const Duration(hours: 25));
      void locate() => tour(container).locate(
        tourStopPosition(factAt(1, north: 500)),
        accuracyInMeters: 5,
        isWalking: true,
      );
      locate();
      locate();
      expect((state(container)! as TourRunning).isAsking, isTrue);
      tour(container).continueWalking();
      expect((state(container)! as TourRunning).isAsking, isFalse);
      now = now.add(const Duration(minutes: 5));
      locate();
      expect((state(container)! as TourRunning).isAsking, isFalse);
    });
  });

  test('U5: „Weiter bei“ gilt bis zum nächsten Stopp', () async {
    await walking();
    await pumpEventQueue();
    final ProviderContainer container = await open();
    expect((state(container)! as TourRunning).isResumed, isTrue);
    now = later(5);
    tour(container).locate(
      tourStopPosition(factAt(1, north: 500)),
      accuracyInMeters: 5,
      isWalking: true,
    );
    expect((state(container)! as TourRunning).isResumed, isTrue);
    tour(container).skip(const FactId(101));
    expect((state(container)! as TourRunning).isResumed, isFalse);
  });

  group('Speicher', () {
    test(
      'L17: nach langer Pause fragen, nach sieben Tagen vergessen',
      () async {
        await walking();
        await pumpEventQueue();
        now = tourStartedAt.add(const Duration(hours: 25));
        final ProviderContainer container = await open();
        expect(run(container).needsConfirmationAt(now), isTrue);
        tour(container).continueWalking();
        expect(run(container).needsConfirmationAt(now), isFalse);
        await pumpEventQueue();

        now = now.add(const Duration(days: 7, seconds: 1));
        expect(state(await open()), isNull);
        expect(saved(), isNull);
      },
    );

    test('L21: „Fertig“ gewinnt gegen ein hängendes Schreiben', () async {
      final _GatedStore slow = _GatedStore(device);
      final ProviderContainer container = await walking(store: slow);
      tour(container)
        ..collectedHere(const FactId(101))
        ..end()
        ..finish();
      expect(state(container), isNull);
      slow.gate.complete();
      await pumpEventQueue();
      expect(saved(), isNull);
      expect(state(container), isNull);
    });

    test('L22: scheitert das Schreiben, geht der Rundgang weiter', () async {
      final ProviderContainer container = await walking(store: _FullStore());
      tour(container).collectedHere(const FactId(101));
      await pumpEventQueue();
      expect(run(container).reachedCount, 1);
    });

    test('geschrieben wird nur, wenn sich etwas geändert hat', () async {
      final _CountingStore counting = _CountingStore(device);
      final ProviderContainer container = await walking(store: counting);
      await pumpEventQueue();
      final int before = counting.writes;
      locateAll(
        container,
        simulatedFixes(seconds: 55, accuracyInMeters: 5, memoryInSeconds: 30),
      );
      tour(container).collectedHere(const FactId(101));
      tour(container).collectedHere(const FactId(101));
      await pumpEventQueue();
      // Einmal „am Start“ und einmal gesammelt.
      expect(counting.writes - before, 2);
    });
  });

  group('Konto', () {
    test('L23: ein Gast nimmt den Rundgang mit und lässt ihn beim Abmelden '
        'zurück', () async {
      final ProviderContainer container = await walking();
      tour(container).collectedHere(const FactId(101));
      await signInAs(container, 'a');
      expect(run(container).reachedCount, 1);
      expect(saved(), isNull);
      expect(saved('a'), isA<SavedTourRun>());

      await signInAs(container, null);
      expect(state(container), isNull);
      await tour(container).forgetAccount('a');
      expect(saved('a'), isNull);
    });

    test('L23: ein Vorschlag geht ebenso mit', () async {
      final ProviderContainer container = await open();
      tour(container).propose(plan());
      await signInAs(container, 'a');
      expect(state(container), isA<TourProposed>());
      expect(saved('a'), isA<SavedTourProposal>());
      expect(saved(), isNull);
    });

    test('ohne eigenen Stand gilt der des Kontos', () async {
      account = 'a';
      await walking();
      await pumpEventQueue();
      account = null;
      final ProviderContainer container = await open();
      expect(state(container), isNull);
      await signInAs(container, 'a');
      expect(run(container).stops, hasLength(5));
    });

    test(
      'L26: ein Wechsel, während Fakten laden, zeigt nichts Fremdes',
      () async {
        account = 'a';
        await walking();
        await pumpEventQueue();

        final Completer<List<Fact>> slow = Completer<List<Fact>>();
        loadFacts = () => slow.future;
        final ProviderContainer container = await open();
        expect(state(container), isA<TourWaiting>());
        await signInAs(container, 'b');
        slow.complete(facts);
        await pumpEventQueue();
        expect(state(container), isNull);
        expect(saved('a'), isA<SavedTourRun>());
        expect(saved('b'), isNull);
      },
    );
  });

  test('L26: die Fakten des vorigen Kontos wecken nichts', () async {
    account = 'b';
    await walking();
    await pumpEventQueue();
    account = 'a';
    final ProviderContainer container = await open();
    final Completer<List<Fact>> slow = Completer<List<Fact>>();
    loadFacts = () => slow.future;
    await signInAs(container, 'b');
    expect(state(container), isA<TourWaiting>());
    slow.complete(facts);
    await pumpEventQueue();
    expect(state(container), isA<TourRunning>());
  });

  test('ein Konto vergessen, das gerade läuft', () async {
    account = 'a';
    final ProviderContainer container = await walking();
    final Future<void> forgotten = tour(container).forgetAccount('a');
    expect(state(container), isNull);
    await forgotten;
    expect(saved('a'), isNull);
  });
}

final NotifierProvider<_Account, String?> _accountProvider =
    NotifierProvider<_Account, String?>(() => _Account(null));

class _Account extends Notifier<String?> {
  _Account(this._first);

  final String? _first;

  @override
  String? build() => _first;

  void change(String? account) => state = account;
}

abstract class _WrappedStore implements KeyValueStore {
  _WrappedStore(this._inner);

  final KeyValueStore _inner;

  @override
  bool? readBool(String key) => _inner.readBool(key);

  @override
  String? readString(String key) => _inner.readString(key);

  @override
  Future<void> writeBool(String key, bool value) =>
      _inner.writeBool(key, value);

  @override
  Future<void> writeString(String key, String value) =>
      _inner.writeString(key, value);

  @override
  Future<void> remove(String key) => _inner.remove(key);
}

class _GatedStore extends _WrappedStore {
  _GatedStore(super._inner);

  final Completer<void> gate = Completer<void>();

  @override
  Future<void> writeString(String key, String value) async {
    await gate.future;
    await super.writeString(key, value);
  }
}

class _CountingStore extends _WrappedStore {
  _CountingStore(super._inner);

  int writes = 0;

  @override
  Future<void> writeString(String key, String value) {
    writes++;
    return super.writeString(key, value);
  }
}

/// Behält nichts und wirft nicht, wie der Vertrag von [KeyValueStore] es für
/// einen vollen Speicher verlangt.
class _FullStore extends _WrappedStore {
  _FullStore() : super(InMemoryKeyValueStore());

  @override
  Future<void> writeString(String key, String value) async {}
}
