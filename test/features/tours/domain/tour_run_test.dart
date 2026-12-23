import 'dart:convert';
import 'dart:math' as math;

import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_run_fixtures.dart';

/// Der laufende Rundgang (RG4). Die Nummern L1 bis L18 stehen in
/// `docs/rebuild/nv1-rundgang-faelle.md`, Abschnitt 2. L13 bis L16 brauchen
/// Koordinaten und stehen bei `ActiveTourNotifier`.
void main() {
  /// Die Nummer des Stopps, der dran ist, ab 1.
  int? next(TourRun run) {
    final int? index = run.nextStopIndex;
    return index == null ? null : index + 1;
  }

  /// Alle [numbers] hier eingesammelt. Stopp n trägt den Fakt 100 + n.
  TourRun collect(TourRun run, Iterable<int> numbers) => numbers.fold(
    run,
    (TourRun run, int n) => run.apply(TourFactCollected(100 + n), later(n)),
  );

  const TourLocated atStart = TourLocated(isAtStart: true);
  const TourLocated away = TourLocated(isAtStart: false);

  group('Reihenfolge', () {
    test('ohne Fund ist der erste Stopp dran', () {
      expect(next(runOf(9)), 1);
      expect(runOf(9).phase, TourPhase.underway);
    });

    test('L1: nach Stopp 3 kommt 4, am Ende 1 und 2', () {
      TourRun run = collect(runOf(9), <int>[3]);
      expect(next(run), 4);
      run = collect(run, <int>[4, 5, 6, 7, 8, 9]);
      expect(next(run), 1);
      expect(next(collect(run, <int>[1])), 2);
    });

    test('L2: was ein anderes Gerät sammelt, bewegt den Zeiger nicht', () {
      final TourRun run = runOf(
        9,
      ).apply(const TourCollectionSynced(<int>{107, 999}), later(1));
      expect(run.stops[6].state, TourStopState.reached);
      expect(next(run), 1);
      expect(run.detours, isEmpty);
    });

    test('kommt der Abgleich dem eigenen Fund zuvor, gilt er trotzdem', () {
      // Die Sammlung meldet sich, bevor die Karte „hier gesammelt“ sagt.
      final TourRun run = runOf(9)
          .apply(const TourCollectionSynced(<int>{103}), later(1))
          .apply(const TourFactCollected(103), later(1));
      expect(next(run), 4);
    });

    test('L3: ausgelassen und zurückgeholt', () {
      final TourRun atFour = collect(runOf(9), <int>[1, 2, 3]);
      final TourRun skipped = atFour.apply(
        const TourStopSkipped(104),
        later(5),
      );
      expect(next(skipped), 5);
      expect(next(skipped.apply(const TourStopRestored(104), later(6))), 4);
    });

    test('L4: ein ausgelassener Stopp zählt, wenn er doch gesammelt wird', () {
      final TourRun run = collect(
        runOf(9).apply(const TourStopSkipped(102), later(1)),
        <int>[2],
      );
      expect(run.stops[1].state, TourStopState.reached);
      expect(run.reachedCount, 1);
      expect(next(run), 3);
    });

    test('L5: erreicht bleibt erreicht', () {
      final TourRun reached = collect(runOf(9), <int>[1]);
      for (final TourEvent event in const <TourEvent>[
        TourStopSkipped(101),
        TourStopRestored(101),
        // Die Sammlung kennt ihn nicht mehr.
        TourCollectionSynced(<int>{}),
      ]) {
        expect(reached.apply(event, later(2)), same(reached));
      }
    });

    test('L6: ein Fund abseits zählt einmal als Abstecher', () {
      final TourRun once = runOf(
        9,
      ).apply(const TourFactCollected(999), later(1));
      expect(once.detours, <int>{999});
      expect(once.apply(const TourFactCollected(999), later(2)), same(once));
      expect(next(once), 1);
    });
  });

  group('Fakten', () {
    final Set<int> allBut9 = <int>{for (int n = 1; n < 9; n++) 100 + n};

    test('L7: ein verschwundener Stopp wird übersprungen und kommt wieder', () {
      final TourRun waiting = collect(
        runOf(9),
        List<int>.generate(8, (int i) => i + 1),
      );
      final TourRun gone = waiting.apply(TourFactsLoaded(allBut9), later(10));
      expect(gone.phase, TourPhase.returning);
      expect(gone.nextStopIndex, isNull);
      expect(
        gone.toPayload(),
        waiting.toPayload(),
        reason: 'wird nicht gespeichert',
      );

      final TourRun back = gone.apply(
        TourFactsLoaded(<int>{...allBut9, 109}),
        later(11),
      );
      expect(back.phase, TourPhase.underway);
      expect(next(back), 9);
    });

    test('L8: eine leere Liste ändert nichts', () {
      final TourRun run = runOf(9).apply(TourFactsLoaded(allBut9), later(1));
      expect(run.apply(const TourFactsLoaded(<int>{}), later(2)), same(run));
    });
  });

  group('Zurück am Start', () {
    test('L9: erst mit allen Stopps, dann am Start', () {
      final TourRun early = runOf(2).apply(atStart, later(1));
      expect(early.phase, TourPhase.underway);

      final TourRun returning = collect(early.apply(away, later(2)), <int>[
        1,
        2,
      ]);
      expect(returning.phase, TourPhase.returning);
      final TourRun arrived = returning.apply(atStart, later(30));
      expect(arrived.phase, TourPhase.arrived);
      expect(arrived.arrivedAt, later(30));
    });

    test('L10: liegt der letzte Stopp am Start, ist man sofort da', () {
      final TourRun run = collect(runOf(1).apply(atStart, later(1)), <int>[1]);
      expect(run.phase, TourPhase.arrived);
    });

    test('auch der letzte ausgelassene Stopp beendet die Runde', () {
      final TourRun run = runOf(
        1,
      ).apply(atStart, later(1)).apply(const TourStopSkipped(101), later(2));
      expect(run.phase, TourPhase.arrived);
    });

    test('L11: zurückgeholt heißt wieder unterwegs', () {
      final TourRun arrived = collect(
        runOf(2).apply(const TourStopSkipped(102), later(1)),
        <int>[1],
      ).apply(atStart, later(20));
      expect(arrived.phase, TourPhase.arrived);
      final TourRun again = arrived.apply(
        const TourStopRestored(102),
        later(21),
      );
      expect(again.phase, TourPhase.underway);
      expect(again.arrivedAt, isNull);
    });

    test('nach der Ankunft zählen keine Meter mehr', () {
      final TourRun arrived = collect(
        runOf(1),
        <int>[1],
      ).apply(const TourLocated(walkedInMeters: 40, isAtStart: true), later(5));
      expect(arrived.walkedInMeters, 40);
      final TourRun home = arrived.apply(
        const TourLocated(walkedInMeters: 60, isAtStart: false),
        later(9),
      );
      expect(home.walkedInMeters, 40);
      expect(home.phase, TourPhase.arrived);
    });
  });

  group('Zeit', () {
    test('beendet ändert sich nichts mehr', () {
      final TourRun ended = runOf(3).apply(const TourEnded(), later(7));
      expect(ended.phase, TourPhase.ended);
      expect(ended.duration, const Duration(minutes: 7));
      for (final TourEvent event in const <TourEvent>[
        TourFactCollected(101),
        TourFactCollected(999),
        TourStopSkipped(101),
        TourCollectionSynced(<int>{102}),
        TourLocated(walkedInMeters: 50, isAtStart: true),
        TourContinued(),
        TourEnded(),
      ]) {
        expect(ended.apply(event, later(9)), same(ended));
      }
    });

    test('die Zeit endet mit der Ankunft, nicht mit dem Knopf', () {
      final TourRun run = collect(runOf(1), <int>[
        1,
      ]).apply(atStart, later(40)).apply(const TourEnded(), later(90));
      expect(run.duration, const Duration(minutes: 40));
    });

    test('L18: eine zurückgestellte Uhr ergibt null Minuten', () {
      final TourRun run = runOf(3).apply(const TourEnded(), later(-60));
      expect(run.phase, TourPhase.ended);
      expect(run.duration, Duration.zero);
      expect(TourRun.tryFromPayload(run.toPayload()), isNotNull);
    });

    test('über 24 Stunden gibt es keine Zeit', () {
      Duration? after(Duration duration) => runOf(
        1,
      ).apply(const TourEnded(), tourStartedAt.add(duration)).duration;
      expect(after(const Duration(hours: 24)), const Duration(hours: 24));
      expect(after(const Duration(hours: 24, seconds: 1)), isNull);
    });

    test('L17: gefragt wird ab einer Sekunde über 24 Stunden', () {
      final TourRun run = runOf(3);
      bool asks(Duration since) =>
          run.needsConfirmationAt(tourStartedAt.add(since));
      expect(asks(const Duration(hours: 24)), isFalse);
      expect(asks(const Duration(hours: 24, seconds: 1)), isTrue);
      expect(asks(const Duration(hours: -5)), isFalse);

      // „Weitergehen“ stellt die Frage nicht gleich noch einmal.
      final DateTime tomorrow = tourStartedAt.add(const Duration(hours: 30));
      expect(
        run
            .apply(const TourContinued(), tomorrow)
            .needsConfirmationAt(tomorrow),
        isFalse,
      );
    });

    test('verfallen: beendet nach 24 Stunden, laufend nach 7 Tagen', () {
      final TourRun ended = runOf(1).apply(const TourEnded(), tourStartedAt);
      bool gone(TourRun run, Duration since) =>
          run.isExpiredAt(tourStartedAt.add(since));
      const Duration second = Duration(seconds: 1);
      expect(gone(ended, const Duration(days: 1)), isFalse);
      expect(gone(ended, const Duration(days: 1) + second), isTrue);
      expect(gone(runOf(1), const Duration(days: 7)), isFalse);
      expect(gone(runOf(1), const Duration(days: 7) + second), isTrue);
      expect(gone(ended, const Duration(days: -9)), isFalse);
    });

    test(
      'im Stehen merkt er sich höchstens jede Minute, dass jemand da ist',
      () {
        final TourRun run = runOf(3);
        expect(
          run.apply(away, tourStartedAt.add(const Duration(seconds: 59))),
          same(run),
        );
        expect(run.apply(away, later(1)).lastSeenAt, later(1));
        // Auch eine Uhr, die vorging, wird wieder richtig.
        expect(run.apply(away, later(-30)).lastSeenAt, later(-30));
      },
    );
  });

  test('beliebige Folgen von Ereignissen halten die Zusagen', () {
    for (int seed = 1; seed <= 300; seed++) {
      final math.Random random = math.Random(seed);
      final int count = 1 + random.nextInt(6);
      int anyFact() => 101 + random.nextInt(count + 2);
      Set<int> anyFacts() => <int>{
        for (int n = 1; n <= count; n++)
          if (random.nextInt(4) > 0) 100 + n,
      };
      TourRun run = runOf(count);
      for (int step = 0; step < 40; step++) {
        final TourEvent event = switch (random.nextInt(20)) {
          < 5 => TourFactCollected(anyFact()),
          < 8 => TourStopSkipped(anyFact()),
          < 11 => TourStopRestored(anyFact()),
          < 13 => TourCollectionSynced(anyFacts()),
          < 15 => TourFactsLoaded(anyFacts()),
          < 19 => TourLocated(
            walkedInMeters: random.nextInt(3) * 30,
            isAtStart: random.nextBool(),
          ),
          _ => step > 30 ? const TourEnded() : const TourContinued(),
        };
        // Die Uhr läuft meistens vorwärts.
        final DateTime at = later(step * 3 - random.nextInt(8));
        final TourRun next = run.apply(event, at);
        final String reason = 'Lauf $seed, Schritt $step, $event';

        expect(
          next.reachedCount,
          greaterThanOrEqualTo(run.reachedCount),
          reason: reason,
        );
        expect(
          next.walkedInMeters,
          greaterThanOrEqualTo(run.walkedInMeters),
          reason: reason,
        );
        expect(
          next.phase == TourPhase.underway,
          next.nextStopIndex != null,
          reason: reason,
        );
        if (next.phase == TourPhase.arrived) {
          expect(next.arrivedAt, isNotNull, reason: reason);
        }
        if (next.phase == TourPhase.underway) {
          expect(next.arrivedAt, isNull, reason: reason);
        }
        // Was gespeichert wird, lässt sich auch wieder lesen.
        final Object? stored = jsonDecode(jsonEncode(next.toPayload()));
        expect(
          TourRun.tryFromPayload(stored)?.toPayload(),
          next.toPayload(),
          reason: reason,
        );
        run = next;
      }
    }
  });
}
