import 'dart:convert';

import 'package:fact_app/features/walk/domain/walk_day.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';
import '../walk_simulation.dart';

/// Ganze Spaziergänge auf festen künstlichen Wegen (P147).
///
/// Die Grenzen sind weit um das Gemessene gelegt. Sie sollen reißen, wenn sich
/// eine Regel ändert, nicht bei der dritten Nachkommastelle. Was gemessen wurde,
/// steht im Konzept, Abschnitt 10.
void main() {
  // So dicht liegen die Stellen um den Marienplatz, und so dicht im
  // Olympiapark.
  final List<WalkStory> oldTown = storiesAround(
    perSquareKilometer: 94,
    within: 700,
  );
  final List<WalkStory> quietQuarter = storiesAround(
    perSquareKilometer: 10,
    within: 700,
  );

  /// Zehn Wege von je einer Stunde.
  WalkResult strolls(
    List<WalkStory> stories, {
    required double error,
    double jumps = 0,
  }) => WalkResult.sum(<WalkResult>[
    for (int seed = 1; seed <= 10; seed++)
      () {
        final TruePath path = TruePath(seed)..stroll(minutes: 60, within: 450);
        final List<WalkFix> fixes = measured(
          path,
          error: error,
          seed: seed,
          jumps: jumps,
        );
        return simulate(path, fixes, stories);
      }(),
  ]);

  double wrongShare(WalkResult result) => result.wrong / result.notices.length;

  test('Altstadt: rund 24 Meldungen je Stunde, jede achte falsch', () {
    final WalkResult result = strolls(oldTown, error: 12);
    expect(result.perHour(result.notices.length), inInclusiveRange(19, 29));
    expect(wrongShare(result), lessThan(0.17));
  });

  test('das Ziel springt nicht einmal halb so oft wie ohne Dämpfung', () {
    final WalkResult result = strolls(oldTown, error: 12);
    expect(result.perHour(result.switches), lessThan(23));
    expect(result.switches, lessThan(result.switchesWithoutDamping / 2));
  });

  test('auch mit Meldung und Ankunft wechselt es höchstens jede Minute', () {
    final WalkResult result = strolls(oldTown, error: 12);
    expect(result.perHour(result.changes), lessThan(60));
  });

  test('ruhiges Viertel: rund drei je Stunde, fast nie falsch', () {
    final WalkResult result = strolls(quietQuarter, error: 6);
    expect(result.perHour(result.notices.length), inInclusiveRange(1.5, 5));
    expect(wrongShare(result), lessThan(0.05));
  });

  test('Café: im Sitzen kommt nichts, danach geht es weiter', () {
    for (int seed = 1; seed <= 10; seed++) {
      final TruePath path = TruePath(seed)..stroll(minutes: 20, within: 450);
      final int sits = path.seconds.length;
      path.rest(50 * 60);
      final int leaves = path.seconds.length;
      path.stroll(minutes: 20, within: 450);
      final WalkResult result = simulate(
        path,
        measured(path, error: 12, seed: seed),
        oldTown,
      );
      bool isBetween(int from, int to) =>
          result.notices.any((n) => n.at >= from && n.at < to);
      expect(isBetween(0, sits), isTrue, reason: 'Weg $seed');
      // Beim Hinsetzen kann gerade noch eine kommen.
      expect(isBetween(sits + 120, leaves), isFalse, reason: 'Weg $seed');
      expect(isBetween(leaves, 1 << 30), isTrue, reason: 'Weg $seed');
      expect(result.state.isRunning, isTrue);
    }
  });

  test('Tram: unterwegs kommt nichts, auch nicht an der Haltestelle', () {
    final List<WalkStory> street = <WalkStory>[
      for (int i = 0; i < 60; i++) story(i, 100.0 * i, north: 10),
    ];
    for (int seed = 1; seed <= 10; seed++) {
      final TruePath path = TruePath(seed)..goTo(500, 0);
      final int boards = path.seconds.length;
      for (int stop = 1; stop <= 10; stop++) {
        path
          ..goTo(500 + 400.0 * stop, 0, speed: 8)
          ..rest(25);
      }
      final int leaves = path.seconds.length;
      path.goTo(5200, 0);
      final WalkResult result = simulate(
        path,
        measured(path, error: 8, seed: seed),
        street,
      );
      final List<int> riding = <int>[
        for (final n in result.notices)
          if (n.at >= boards && n.at < leaves) n.at - boards,
      ];
      // In den ersten Sekunden sieht die Fahrt noch wie Gehen aus.
      expect(riding.every((int after) => after < 20), isTrue);
      final int first = result.notices.firstWhere((n) => n.at >= leaves).at;
      // Eine Minute Gehen. Das Bremsen vor der Haltestelle zählt schon mit,
      // weil das Tempo über eine halbe Minute geglättet ist.
      expect(first - leaves, inInclusiveRange(45, 120), reason: 'Weg $seed');
    }
  });

  test('springendes GPS kostet Meldungen, macht aber keine falschen', () {
    final WalkResult calm = strolls(oldTown, error: 8);
    final WalkResult jumping = strolls(oldTown, error: 8, jumps: 0.03);
    expect(jumping.notices.length, greaterThan(calm.notices.length * 0.7));
    expect(wrongShare(jumping), lessThan(wrongShare(calm) + 0.03));
  });

  test('alle zehn Minuten abgeschaltet: nichts doppelt, wenig verpasst', () {
    int whole = 0;
    int cut = 0;
    for (int seed = 1; seed <= 10; seed++) {
      final TruePath path = TruePath(seed)..stroll(minutes: 60, within: 450);
      final List<WalkFix> fixes = measured(path, error: 12, seed: seed);
      whole += simulate(path, fixes, oldTown).notices.length;
      final WalkResult result = simulate(
        path,
        fixes,
        oldTown,
        reload: (int second, WalkState state) => second % 600 == 0
            ? WalkState.tryFromPayload(
                jsonDecode(jsonEncode(state.toPayload())),
              )!
            : state,
      );
      cut += result.notices.length;
      final List<int> listed = <int>[
        for (final WalkDayEntry entry in result.state.day.entries)
          entry.storyId,
      ];
      expect(listed.toSet().length, listed.length);
      expect(
        listed.toSet().containsAll(<int>[
          for (final n in result.notices) n.storyId,
        ]),
        isTrue,
      );
    }
    expect(cut, greaterThan(whole * 0.8));
  });

  test('ohne Reaktion vibrieren die ersten fünf und dann keine mehr', () {
    final TruePath path = TruePath(1)..stroll(minutes: 60, within: 450);
    final WalkResult result = simulate(
      path,
      measured(path, error: 12),
      oldTown,
    );
    expect(result.notices.length, greaterThan(10));
    expect(
      <bool>[for (final n in result.notices) n.vibrates],
      <bool>[for (int i = 0; i < result.notices.length; i++) i < 5],
    );
  });
}
