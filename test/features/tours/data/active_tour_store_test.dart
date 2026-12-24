import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/recording_diagnostic_sink.dart';
import '../tour_run_fixtures.dart';

final SavedTourProposal _proposal = SavedTourProposal(
  start: const TourStart(
    latitude: 48.1373,
    longitude: 11.5755,
    kind: TourStartKind.spot,
    spotId: 'muc-marienplatz',
  ),
  minutes: 90,
  topics: const <String>['history', 'myth'],
  hasHighlights: true,
  stops: const <int>[3, 1, 2],
  removed: const <int>[7],
  changedAt: tourStartedAt,
);

/// Jede Phase, mit allem, was ein Rundgang tragen kann.
final Map<String, TourRun> _runs = () {
  final TourRun fresh = runOf(3);
  final TourRun underway = fresh
      .apply(const TourFactCollected(102), later(4))
      .apply(const TourFactCollected(999), later(5))
      .apply(const TourStopSkipped(101), later(6))
      .apply(
        const TourLocated(walkedInMeters: 412.5, isAtStart: false),
        later(7),
      );
  final TourRun returning = underway.apply(
    const TourFactCollected(103),
    later(8),
  );
  final TourRun arrived = returning.apply(
    const TourLocated(isAtStart: true),
    later(9),
  );
  return <String, TourRun>{
    'frisch': fresh,
    'unterwegs': underway,
    'Rückweg': returning,
    'angekommen': arrived,
    'beendet': arrived.apply(const TourEnded(), later(10)),
  };
}();

/// Der Vertrag gilt für beide Umsetzungen, dazu, was nur der Gerätespeicher
/// kann (L19 bis L21).
void main() {
  for (final (String name, ActiveTourStore Function() create)
      in <(String, ActiveTourStore Function())>[
        ('flüchtig', InMemoryActiveTourStore.new),
        (
          'Gerätespeicher',
          () => KeyValueActiveTourStore(InMemoryKeyValueStore()),
        ),
      ]) {
    group('Vertrag, $name', () {
      late ActiveTourStore store;
      setUp(() => store = create());

      test('ohne Stand kommt nichts', () async {
        expect(store.read(), isNull);
        await store.clear();
        expect(store.read(), isNull);
      });

      test('L19: jeder Stand kommt zurück, wie er war', () async {
        for (final MapEntry<String, TourRun> entry in _runs.entries) {
          await store.write(SavedTourRun(entry.value));
          final SavedTour? read = store.read();
          expect(
            read?.toPayload(),
            SavedTourRun(entry.value).toPayload(),
            reason: entry.key,
          );
          expect(
            (read! as SavedTourRun).run.phase,
            entry.value.phase,
            reason: entry.key,
          );
        }
        await store.write(_proposal);
        expect(store.read()?.toPayload(), _proposal.toPayload());
      });

      test('es liegt nie mehr als ein Stand da', () async {
        await store.write(_proposal);
        await store.write(SavedTourRun(runOf(2)));
        expect(store.read(), isA<SavedTourRun>());
        await store.clear();
        expect(store.read(), isNull);
      });

      test('Aufträge wirken in der Reihenfolge der Aufrufe', () async {
        unawaited(store.write(_proposal));
        unawaited(store.write(SavedTourRun(runOf(2))));
        await store.clear();
        expect(store.read(), isNull);
      });
    });
  }

  test(
    'L20: jede kaputte Form wird verworfen, gelöscht und gemeldet',
    () async {
      Map<String, Object?> payload(SavedTour tour) =>
          jsonDecode(jsonEncode(tour.toPayload())) as Map<String, Object?>;
      Map<String, Object?> run([Map<String, Object?> change = const {}]) {
        final Map<String, Object?> whole = payload(SavedTourRun(runOf(3)));
        (whole['content']! as Map<String, Object?>).addAll(change);
        return whole;
      }

      Map<String, Object?> proposal(Map<String, Object?> change) {
        final Map<String, Object?> whole = payload(_proposal);
        (whole['content']! as Map<String, Object?>).addAll(change);
        return whole;
      }

      List<Object?> stops(Iterable<int> ids) => <Object?>[
        for (final int id in ids) <String, Object?>{'id': id, 'state': 'open'},
      ];

      // Unverändert ist die Form lesbar, sonst bewiese der Rest nichts.
      expect(SavedTour.tryFromPayload(run()), isNotNull);
      expect(SavedTour.tryFromPayload(proposal(const {})), isNotNull);

      // Ein Vorschlag von vor P133 kennt keine Highlights und gilt weiter.
      final Map<String, Object?> older = proposal(const {});
      (older['content']! as Map<String, Object?>).remove('highlights');
      expect(
        (SavedTour.tryFromPayload(older)! as SavedTourProposal).hasHighlights,
        isFalse,
      );

      final Map<String, String> broken = <String, String>{
        'Highlights keine Antwort': jsonEncode(proposal({'highlights': 'ja'})),
        'kein JSON': 'kein json',
        'keine Abbildung': '[1]',
        'fremde Version': jsonEncode(run()..['version'] = 2),
        'fremde Art': jsonEncode(run()..['kind'] = 'walk'),
        'kein Inhalt': jsonEncode(run()..['content'] = null),
        'kein Stopp': jsonEncode(run({'stops': <Object?>[]})),
        '21 Stopps': jsonEncode(
          run({'stops': stops(List<int>.generate(21, (int i) => i + 1))}),
        ),
        'doppelter Stopp': jsonEncode(
          run({
            'stops': stops(<int>[1, 1]),
          }),
        ),
        'unbekannter Stand': jsonEncode(
          run({
            'stops': <Object?>[
              <String, Object?>{'id': 1, 'state': 'lost'},
            ],
          }),
        ),
        'Zeiger dahinter': jsonEncode(run({'last': 3})),
        'Zeiger davor': jsonEncode(run({'last': -1})),
        // `jsonDecode` macht daraus unendlich.
        'Meter unendlich': jsonEncode(
          run(),
        ).replaceFirst('"walked":0.0', '"walked":1e999'),
        'Meter negativ': jsonEncode(run({'walked': -1})),
        'Breite unendlich': jsonEncode(
          run(),
        ).replaceFirst('"lat":48.1374', '"lat":1e999'),
        'Breite über 90': jsonEncode(
          run(),
        ).replaceFirst('"lat":48.1374', '"lat":91'),
        'Ende vor Beginn': jsonEncode(
          run({'endedAt': later(-1).toIso8601String()}),
        ),
        'kein Beginn': jsonEncode(run({'startedAt': null})),
        'Ankunft kein Datum': jsonEncode(run({'arrivedAt': 'gestern'})),
        'Vorschlag ohne Stopp': jsonEncode(proposal({'stops': <int>[]})),
        'Vorschlag doppelt': jsonEncode(
          proposal({
            'stops': <int>[1, 1],
          }),
        ),
        'Vorschlag ohne Datum': jsonEncode(proposal({'changedAt': null})),
        'Vorschlag mit Zahl als Thema': jsonEncode(
          proposal({
            'topics': <int>[1],
          }),
        ),
      };
      for (final MapEntry<String, String> entry in broken.entries) {
        final InMemoryKeyValueStore device = InMemoryKeyValueStore(
          <String, Object>{KeyValueActiveTourStore.storageKey: entry.value},
        );
        final RecordingDiagnosticSink sink = RecordingDiagnosticSink();
        final KeyValueActiveTourStore store = KeyValueActiveTourStore(
          device,
          sink: sink,
        );

        expect(store.read(), isNull, reason: entry.key);
        expect(sink.names, <String>[
          KeyValueActiveTourStore.discardedEventName,
        ], reason: entry.key);
        expect(sink.events.single.attributes, isEmpty, reason: entry.key);
        await pumpEventQueue();
        expect(
          device.readString(KeyValueActiveTourStore.storageKey),
          isNull,
          reason: entry.key,
        );
      }
    },
  );

  test('L21: ein hängendes Schreiben holt nichts zurück', () async {
    final _SlowStore device = _SlowStore();
    final KeyValueActiveTourStore store = KeyValueActiveTourStore(device);
    unawaited(store.write(SavedTourRun(runOf(3))));
    unawaited(store.write(SavedTourRun(_runs['beendet']!)));
    final Future<void> cleared = store.clear();
    await pumpEventQueue();

    device.gate.complete();
    await cleared;
    expect(device.readString(KeyValueActiveTourStore.storageKey), isNull);
  });

  test('nach einem gescheiterten Auftrag geht es weiter', () async {
    final _SlowStore device = _SlowStore();
    final KeyValueActiveTourStore store = KeyValueActiveTourStore(device);
    final Future<void> failed = expectLater(
      store.write(_proposal),
      throwsStateError,
    );
    final Future<void> second = store.write(SavedTourRun(runOf(1)));
    await pumpEventQueue();
    final Completer<void> full = device.gate;
    device.gate = Completer<void>()..complete();
    full.completeError(StateError('voll'));
    await failed;
    await second;
    expect(store.read(), isA<SavedTourRun>());
  });

  test('jedes Konto hat seinen Platz', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await KeyValueActiveTourStore(device, account: 'a').write(_proposal);
    expect(KeyValueActiveTourStore(device).read(), isNull);
    expect(KeyValueActiveTourStore(device, account: 'b').read(), isNull);
    expect(KeyValueActiveTourStore(device, account: 'a').read(), isNotNull);
  });
}

/// Schreibt erst, wenn [gate] aufgeht. Löschen geht sofort, wie bei einem
/// Gerätespeicher, der Aufträge nicht ordnet.
class _SlowStore implements KeyValueStore {
  final InMemoryKeyValueStore _inner = InMemoryKeyValueStore();
  Completer<void> gate = Completer<void>();

  @override
  bool? readBool(String key) => _inner.readBool(key);

  @override
  String? readString(String key) => _inner.readString(key);

  @override
  Future<void> writeBool(String key, bool value) =>
      _inner.writeBool(key, value);

  @override
  Future<void> writeString(String key, String value) async {
    await gate.future;
    await _inner.writeString(key, value);
  }

  @override
  Future<void> remove(String key) => _inner.remove(key);
}
