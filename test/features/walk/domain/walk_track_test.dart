import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_track.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Was aus einer Folge von Ortungen folgt: wo jemand ist, wohin er geht und
/// ob er überhaupt zu Fuß unterwegs ist (P147, Tabelle in Abschnitt 3).
void main() {
  WalkTrack track(Iterable<WalkFix> fixes, [WalkTrack? before]) => fixes.fold(
    before ?? WalkTrack.empty,
    (WalkTrack track, WalkFix fix) => track.after(fix),
  );

  double east(WalkTrack track) => spot(0).offsetTo(track.position!).east;

  group('Unsichere Ortungen zählen nicht', () {
    final WalkTrack walking = track(straight(from: 0, to: 120));

    test('genau 50 Meter Fehler zählen, mehr nicht', () {
      expect(walking.after(fix(125, 156, error: 50)).position, isNotNull);
      expect(walking.after(fix(125, 156, error: 50.1)).position, isNull);
    });

    test('ein Fehler unter null oder ohne Zahl ist ungültig (E-154)', () {
      for (final double error in <double>[-1, double.nan, double.infinity]) {
        expect(walking.after(fix(125, 156, error: error)).position, isNull);
      }
    });

    test('danach geht es weiter, als wäre nichts gewesen', () {
      final WalkTrack after = track(<WalkFix>[
        fix(125, 900, error: 80),
        fix(130, 162.5),
      ], walking);
      expect(after.isWalking, isTrue);
      expect(east(after), closeTo(162.5, 0.5));
    });

    test('eine Ortung von vorhin wird übergangen', () {
      expect(walking.after(fix(100, 0)).position, isNull);
      expect(walking.after(fix(120, 0)).position, isNull);
    });

    test('stellt jemand die Uhr zurück, beginnt der Weg neu', () {
      final WalkTrack after = walking.after(fix(-3600, 0));
      expect(after.position, isNotNull);
      expect(after.isWalking, isFalse);
    });
  });

  group('Ein Sprung zählt erst nach drei Ortungen in Folge', () {
    final WalkTrack walking = track(straight(from: 0, to: 120));

    test('ein und zwei Ausreißer ändern nichts', () {
      WalkTrack after = walking.after(fix(125, 156, north: 120));
      expect(after.position, isNull);
      after = after.after(fix(130, 162, north: 120));
      expect(after.position, isNull);
      after = after.after(fix(135, 168.75));
      expect(after.isWalking, isTrue);
      expect(east(after), closeTo(168.75, 0.5));
    });

    test('der dritte gilt, aber was davor war, beweist nichts mehr', () {
      final WalkTrack after = track(<WalkFix>[
        fix(125, 156, north: 120),
        fix(130, 156, north: 121),
        fix(135, 156, north: 119),
      ], walking);
      expect(spot(0).offsetTo(after.position!).north, closeTo(119, 0.5));
      expect(after.isWalking, isFalse);
    });

    test('ein guter Punkt dazwischen fängt das Zählen neu an', () {
      final WalkTrack after = track(<WalkFix>[
        fix(125, 156, north: 120),
        fix(130, 162, north: 120),
        fix(135, 168.75),
        fix(140, 175, north: 120),
        fix(145, 181, north: 120),
      ], walking);
      expect(after.position, isNull);
    });

    test('dieselbe Ortung dreimal ist nur eine', () {
      final WalkFix jump = fix(125, 156, north: 120);
      final WalkTrack after = track(<WalkFix>[jump, jump, jump], walking);
      expect(after.position, isNull);
      expect(after.walkedFor, walking.walkedFor);
      expect(after.after(fix(130, 162.5)).isWalking, isTrue);
    });

    test('die erste Minute muss danach niemand wiederholen', () {
      final WalkTrack after = track(<WalkFix>[
        for (int t = 125; t <= 135; t += 5) fix(t, 156, north: 120),
      ], walking);
      expect(after.walkedFor, walking.walkedFor);
    });
  });

  group('Nur wer unterwegs ist', () {
    test('80 Meter in drei Minuten reichen, darunter nicht', () {
      // 0,45 m/s wären 81 Meter, aber unter 0,5 zählt keine Zeit als Gehen.
      final WalkTrack walked = track(straight(from: 0, to: 200));
      bool goesOn(double speed) => track(
        straight(from: 205, to: 600, startEast: 250, speed: speed),
        walked,
      ).isWalking;
      expect(goesOn(80.4 / 180), isTrue);
      expect(goesOn(79 / 180), isFalse);
    });

    test('bei schlechter Ortung muss es das Fünffache des Fehlers sein', () {
      // In drei Minuten sind es 225 Meter.
      List<WalkFix> walk(double error, {double? lastError}) => <WalkFix>[
        for (int t = 0; t <= 300; t += 5)
          fix(t, t * 1.25, error: t == 300 ? lastError ?? error : error),
      ];
      expect(track(walk(44)).isWalking, isTrue);
      expect(track(walk(46)).isWalking, isFalse);
      // Es zählt der größere Fehler, am Anfang der drei Minuten oder am Ende.
      expect(track(walk(10, lastError: 46)).isWalking, isFalse);
      expect(track(walk(46, lastError: 10)).isWalking, isFalse);
    });

    test('was länger als drei Minuten her ist, zählt nicht', () {
      final WalkTrack walked = track(straight(from: 0, to: 200));
      expect(walked.isWalking, isTrue);
      // Er bleibt stehen. Nach einer halben Minute hat er in den letzten drei
      // Minuten noch 187 Meter gemacht, nach zweieinhalb keine 40 mehr.
      final List<WalkFix> stands = resting(from: 205, to: 350, east: 250);
      expect(track(stands.take(6), walked).isWalking, isTrue);
      expect(track(stands, walked).isWalking, isFalse);
    });

    test('ein Sitzplatz mit wackelndem GPS ist kein Weg', () {
      final WalkTrack sits = track(
        resting(from: 0, to: 1800, east: 0, wobble: 25),
      );
      expect(sits.isWalking, isFalse);
    });
  });

  group('Erst eine Minute gehen', () {
    test('am Anfang', () {
      expect(track(straight(from: 0, to: 55)).walkedFor, lessThan(_minute));
      expect(track(straight(from: 0, to: 60)).walkedFor, _minute);
      // Schnell genug für 80 Meter, aber noch keine Minute unterwegs.
      expect(track(straight(from: 0, to: 55, speed: 2)).isWalking, isFalse);
      expect(track(straight(from: 0, to: 60, speed: 2)).isWalking, isTrue);
    });

    test('Stehen zählt nicht mit', () {
      expect(
        track(resting(from: 0, to: 600, east: 0)).walkedFor,
        Duration.zero,
      );
    });

    test('ab 9 km/h ist es eine Fahrt, darunter nicht', () {
      expect(track(straight(from: 0, to: 200, speed: 2.49)).isWalking, isTrue);
      final WalkTrack rides = track(straight(from: 0, to: 200, speed: 2.51));
      expect(rides.isWalking, isFalse);
      expect(rides.walkedFor, Duration.zero);
    });

    test('nach einer Fahrt noch einmal', () {
      final WalkTrack rode = track(straight(from: 0, to: 200, speed: 6));
      final List<WalkFix> walks = straight(from: 205, to: 400, startEast: 1205);
      expect(track(walks.take(12), rode).isWalking, isFalse);
      expect(track(walks, rode).isWalking, isTrue);
    });

    test('auch nach einer Fahrt, die schneller ist als jeder Sprung', () {
      // Mit 20 m/s liegt jede Ortung weiter weg, als ein Fußgänger kommt. Die
      // Regel für Sprünge darf die Fahrt nicht verschlucken.
      final WalkTrack walked = track(straight(from: 0, to: 200));
      expect(walked.walkedFor, greaterThan(_minute));
      final WalkTrack rode = track(
        straight(from: 205, to: 400, startEast: 350, speed: 20),
        walked,
      );
      expect(rode.isWalking, isFalse);
      expect(rode.walkedFor, Duration.zero);
    });
  });

  group('Eine Lücke in der Ortung', () {
    final WalkTrack walked = track(straight(from: 0, to: 200));

    test('eine kurze stört nicht', () {
      expect(walked.after(fix(255, 318.75)).isWalking, isTrue);
    });

    test('nach mehr als einer Minute muss Vorankommen neu bewiesen sein', () {
      final WalkTrack after = walked.after(fix(270, 330));
      expect(after.position, isNotNull);
      expect(after.isWalking, isFalse);
      expect(after.walkedFor, walked.walkedFor);
    });

    test('wer dabei weiter kam, als man geht, ist gefahren', () {
      expect(walked.after(fix(500, 3250)).walkedFor, Duration.zero);
    });
  });

  group('Ob sich jemand vom Fleck bewegt hat', () {
    /// Wie oft auf dem Weg.
    int moves(Iterable<WalkFix> fixes, [WalkTrack before = WalkTrack.empty]) {
      int count = 0;
      WalkTrack track = before;
      for (final WalkFix fix in fixes) {
        track = track.after(fix);
        count += track.hasMovedOn ? 1 : 0;
      }
      return count;
    }

    test('zählt alle 200 Meter, so langsam jemand auch geht', () {
      for (final double speed in <double>[0.2, 0.6, 1.25]) {
        expect(
          moves(straight(from: 0, to: 640 / speed, speed: speed)),
          3,
          reason: '$speed',
        );
      }
    });

    test('Fahren und ein Weg ohne Ortung zählen', () {
      expect(moves(straight(from: 0, to: 200, speed: 8)), greaterThan(5));
      expect(track(straight(from: 0, to: 195, speed: 20)).hasMovedOn, isTrue);
      final WalkTrack walked = track(straight(from: 0, to: 60));
      expect(walked.after(fix(500, 220)).hasMovedOn, isTrue);
    });

    test('Sitzen, ein kleiner Weg und ein GPS-Sprung nicht', () {
      final WalkTrack sat = track(resting(from: 0, to: 600, east: 0));
      expect(sat.hasMovedOn, isFalse);
      expect(sat.after(fix(900, 190)).hasMovedOn, isFalse);
      // Hin und zurück, wie zwischen hohen Häusern.
      expect(
        moves(<WalkFix>[
          for (int t = 605; t <= 615; t += 5) fix(t, 0, north: 210),
          for (int t = 620; t <= 700; t += 5) fix(t, 0),
        ], sat),
        0,
      );
      // Drei Sprünge in verschiedene Richtungen sehen aus wie eine Fahrt.
      expect(
        moves(<WalkFix>[
          fix(605, 0, north: 120),
          fix(610, 0, north: -120),
          fix(615, 120),
        ], sat),
        0,
      );
    });

    test('auch mit einer Ortung alle zwei Minuten zählt ein Weg einmal', () {
      expect(
        moves(<WalkFix>[
          fix(0, 0),
          for (int t = 120; t <= 3600; t += 120) fix(t, 300),
        ]),
        1,
      );
    });

    test('auf und ab vor einer Tür ist derselbe Fleck', () {
      expect(
        moves(<WalkFix>[
          for (int t = 0; t <= 3600; t += 5) fix(t, 60 * math.sin(t / 60)),
        ]),
        0,
      );
    });
  });

  test('die Ausgabe verrät keinen Standort', () {
    expect(fix(0, 0).toString(), isNot(contains('48')));
    expect(spot(0).toString(), isNot(contains('48')));
  });
}

const Duration _minute = Duration(minutes: 1);
