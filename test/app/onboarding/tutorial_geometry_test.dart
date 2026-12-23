import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loch und Blasenlage, `screen-tour.jsx:44-52` und `:303-316`.
void main() {
  const Size frame = Size(390, 844);

  group('Das Loch', () {
    test('Kreis: Durchmesser aus der längeren Seite plus doppeltem Rand', () {
      final spot = tutorialSpotFor(
        const Rect.fromLTWH(100, 200, 40, 60),
        TutorialSpotShape.circle,
        16,
      );

      expect(
        spot.rect,
        Rect.fromCenter(center: const Offset(120, 230), width: 92, height: 92),
      );
      expect(spot.radius, 46);
    });

    test('Pille: Rechteck plus Rand, Radius halbe kürzere Seite', () {
      final spot = tutorialSpotFor(
        const Rect.fromLTWH(10, 700, 120, 50),
        TutorialSpotShape.pill,
        6,
      );

      expect(spot.rect, const Rect.fromLTWH(4, 694, 132, 62));
      expect(spot.radius, 31);
    });

    test('Muster-Ballon: 104 Punkte mittig auf dem Ersatzrechteck', () {
      final spot = tutorialDemoSpotFor(const Rect.fromLTWH(175, 464, 38, 38));

      expect(spot.rect.size, const Size(104, 104));
      expect(spot.rect.center, const Offset(194, 483));
      expect(spot.radius, 52);
    });

    test('ein winziges oder weit außerhalb liegendes Ziel taugt nicht', () {
      expect(
        tutorialRectUsable(const Rect.fromLTWH(10, 10, 4, 30), frame),
        isFalse,
      );
      expect(
        tutorialRectUsable(const Rect.fromLTWH(400, 10, 30, 30), frame),
        isFalse,
      );
      expect(
        tutorialRectUsable(const Rect.fromLTWH(-20, 10, 30, 30), frame),
        isTrue,
      );
    });
  });

  group('Die Blase', () {
    test('Spot in der oberen Hälfte: darunter, mit 16 Abstand', () {
      final layout = TutorialBubbleLayout.compute(
        frame: frame,
        spot: TutorialSpot(const Rect.fromLTWH(150, 200, 90, 90), 45),
        safeTop: 0,
        safeBottom: 0,
      );

      expect(layout.below, isTrue);
      expect(layout.top, 306);
      expect(layout.width, 320);
      expect(layout.left, 35);
      expect(layout.notchX, 160);
    });

    test('Spot in der unteren Hälfte: darüber', () {
      final layout = TutorialBubbleLayout.compute(
        frame: frame,
        spot: TutorialSpot(const Rect.fromLTWH(10, 760, 200, 60), 30),
        safeTop: 0,
        safeBottom: 0,
      );

      expect(layout.below, isFalse);
      expect(layout.bottom, 844 - 760 + 16);
      expect(layout.left, 16, reason: 'links am Rand festgehalten');
      expect(layout.notchX, 94);
    });

    test('ohne Spot mittig und ohne Spitze', () {
      final layout = TutorialBubbleLayout.compute(
        frame: frame,
        spot: null,
        safeTop: 0,
        safeBottom: 0,
      );

      expect(layout.below, isNull);
      expect(layout.notchX, isNull);
      expect(layout.top, isNull);
      expect(layout.bottom, isNull);
    });

    test('auf 320 Punkten Breite bleibt 16 Rand auf jeder Seite', () {
      final layout = TutorialBubbleLayout.compute(
        frame: const Size(320, 568),
        spot: TutorialSpot(const Rect.fromLTWH(250, 100, 60, 60), 30),
        safeTop: 0,
        safeBottom: 0,
      );

      expect(layout.width, 288);
      expect(layout.left, 16);
    });

    test('zu wenig Platz neben dem Spot: lieber mittig', () {
      final layout = TutorialBubbleLayout.compute(
        frame: const Size(320, 568),
        spot: TutorialSpot(const Rect.fromLTWH(100, 120, 120, 280), 60),
        safeTop: 0,
        safeBottom: 0,
      );

      expect(layout.below, isNull);
    });
  });
}
