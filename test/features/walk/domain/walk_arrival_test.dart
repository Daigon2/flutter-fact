import 'package:fact_app/features/walk/domain/walk_arrival.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_track.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Wann sich eine Geschichte meldet und welche dazugehören (P147, Tabelle in
/// Abschnitt 3).
void main() {
  /// Nach 200 Sekunden mit 1 m/s nach Osten, also bei 200 Metern.
  final WalkTrack walking = straight(
    from: 0,
    to: 200,
    speed: 1,
  ).fold(WalkTrack.empty, (WalkTrack track, WalkFix fix) => track.after(fix));

  List<int> reached(
    List<WalkStory> open, {
    WalkTrack? track,
    List<WalkPosition> reported = const <WalkPosition>[],
  }) => <int>[
    for (final WalkStory story in storiesReached(
      track: track ?? walking,
      open: open,
      reported: reported,
    ))
      story.id,
  ];

  group('Vor dem Ort', () {
    test('höchstens 45 Sekunden vorher', () {
      expect(reached(<WalkStory>[story(1, 244.9)]), <int>[1]);
      expect(reached(<WalkStory>[story(1, 245.1)]), isEmpty);
    });

    test('wenn der Weg höchstens 30 Meter daran vorbeiführt', () {
      expect(reached(<WalkStory>[story(1, 230, north: 29.9)]), <int>[1]);
      expect(reached(<WalkStory>[story(1, 230, north: 30.1)]), isEmpty);
    });

    test('unter 20 Metern immer, auch wenn man schon vorbei ist', () {
      expect(reached(<WalkStory>[story(1, 180.1)]), <int>[1]);
      expect(reached(<WalkStory>[story(1, 179.9)]), isEmpty);
    });

    test('ein großes Gebäude zählt ab der Fassade', () {
      expect(reached(<WalkStory>[story(1, 284, extent: 40)]), <int>[1]);
      expect(reached(<WalkStory>[story(1, 286, extent: 40)]), isEmpty);
      expect(reached(<WalkStory>[story(1, 220, north: 60, extent: 40)]), <int>[
        1,
      ]);
    });
  });

  group('Nur wer unterwegs ist', () {
    test('sonst meldet sich auch das nicht, wovor man steht', () {
      final WalkTrack sits = resting(from: 0, to: 600, east: 0).fold(
        WalkTrack.empty,
        (WalkTrack track, WalkFix fix) => track.after(fix),
      );
      expect(reached(<WalkStory>[story(1, 0)], track: sits), isEmpty);
    });

    test('und nur mit einer Ortung, die zählt', () {
      expect(
        reached(<WalkStory>[
          story(1, 200),
        ], track: walking.after(fix(205, 205, error: 80))),
        isEmpty,
      );
    });
  });

  group('Jede Stelle einmal', () {
    test('was höchstens 40 Meter daneben liegt, gehört dazu', () {
      expect(
        reached(<WalkStory>[story(3, 261), story(2, 260), story(1, 220)]),
        <int>[1, 2],
      );
    });

    test('vorn steht, woran man zuerst vorbeikommt', () {
      expect(
        reached(<WalkStory>[story(1, 240), story(2, 225), story(3, 230)]),
        <int>[2, 1, 3],
      );
    });

    test('stehen mehrere vor einem, zählt die nähere', () {
      expect(
        reached(<WalkStory>[story(1, 215), story(2, 205), story(3, 190)]),
        <int>[2, 1, 3],
      );
    });

    test('um eine gemeldete Stelle ist Ruhe, dahinter nicht mehr', () {
      final List<WalkPosition> reported = <WalkPosition>[spot(190)];
      expect(reached(<WalkStory>[story(1, 230)], reported: reported), isEmpty);
      expect(reached(<WalkStory>[story(1, 230.1)], reported: reported), <int>[
        1,
      ]);
    });

    test('was schon zu einer Stelle gehörte, kommt nicht noch einmal mit', () {
      expect(
        reached(
          <WalkStory>[story(1, 240), story(2, 205)],
          reported: <WalkPosition>[spot(170)],
        ),
        <int>[1],
      );
    });
  });
}
