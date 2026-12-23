import 'dart:math' as math;

import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

/// Die Rechnungen des Tutorials ohne Widget: Loch und Lage der Blase.
///
/// Reine Funktionen, damit sie ohne Bildschirm prüfbar sind. Quelle ist
/// `02_Frontend/app/screen-tour.jsx` am Stand `35d734b`.

/// Durchmesser des Lochs um den Muster-Ballon, `w: 104` (`:235`).
const double tutorialDemoSpotSize = 104;

/// Abstand zwischen Loch und Blase, `gap = 16` (`:306`).
const double tutorialBubbleGap = 16;

/// Größte Breite der Blase, `Math.min(frame.w - 32, 320)` (`:307`).
const double tutorialBubbleMaxWidth = 320;

/// Seitenrand der Blase, 16 (`:307-308`).
const double tutorialBubbleSideMargin = 16;

/// Spielraum der Spitze zum Blasenrand, 22 (`:310`).
const double tutorialNotchInset = 22;

/// Unter dieser Höhe neben dem Loch steht die Blase lieber in der Mitte.
///
/// Die Quelle kennt den Fall nicht: sie dockt immer an und läuft bei großer
/// Schrift aus dem Bild. 160 reicht für Anzeige, eine Titelzeile und die
/// Knöpfe; darunter wäre die Blase nur noch ein Scrollfenster.
const double tutorialBubbleMinDockedHeight = 160;

/// Das Loch im Verdunkler.
@immutable
final class TutorialSpot {
  /// Erzeugt ein Loch aus [rect] mit dem Eckradius [radius].
  const TutorialSpot(this.rect, this.radius);

  /// Lage und Größe in Koordinaten der Bezugsfläche.
  final Rect rect;

  /// Eckradius; die halbe kürzere Seite, also Kreis oder Pille.
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is TutorialSpot && other.rect == rect && other.radius == radius;

  @override
  int get hashCode => Object.hash(rect, radius);

  @override
  String toString() => 'TutorialSpot($rect, r: $radius)';
}

/// Das Loch um [target], `tourSpotFromRect` (`:44-52`).
TutorialSpot tutorialSpotFor(
  Rect target,
  TutorialSpotShape shape,
  double padding,
) {
  switch (shape) {
    case TutorialSpotShape.circle:
      final double d = math.max(target.width, target.height) + padding * 2;
      return TutorialSpot(
        Rect.fromCenter(center: target.center, width: d, height: d),
        d / 2,
      );
    case TutorialSpotShape.pill:
      final Rect r = target.inflate(padding);
      return TutorialSpot(r, r.shortestSide / 2);
  }
}

/// Das Loch um den Muster-Ballon, mittig auf [placeholder].
TutorialSpot tutorialDemoSpotFor(Rect placeholder) => TutorialSpot(
  Rect.fromCenter(
    center: placeholder.center,
    width: tutorialDemoSpotSize,
    height: tutorialDemoSpotSize,
  ),
  tutorialDemoSpotSize / 2,
);

/// Ob ein gemessenes Ziel taugt, `tourRectOk` (`:40-42`): nicht winzig und
/// wenigstens teilweise im Bild.
bool tutorialRectUsable(Rect r, Size frame) =>
    r.width > 4 &&
    r.height > 4 &&
    r.left > -r.width &&
    r.top > -r.height &&
    r.left < frame.width &&
    r.top < frame.height;

/// Wo die Blase steht, `screen-tour.jsx:303-316`.
@immutable
final class TutorialBubbleLayout {
  const TutorialBubbleLayout._({
    required this.left,
    required this.width,
    required this.maxHeight,
    this.top,
    this.bottom,
    this.below,
    this.notchX,
  });

  /// Rechnet die Lage für [spot] in [frame].
  ///
  /// [safeTop] und [safeBottom] sind die Ränder, die die Blase nicht
  /// überschreiten darf (Statusleiste, Systemleiste). Ohne Loch, oder wenn
  /// neben dem Loch zu wenig Platz ist, steht die Blase in der Mitte und
  /// trägt keine Spitze.
  factory TutorialBubbleLayout.compute({
    required Size frame,
    required TutorialSpot? spot,
    required double safeTop,
    required double safeBottom,
  }) {
    final double width = math.min(
      frame.width - tutorialBubbleSideMargin * 2,
      tutorialBubbleMaxWidth,
    );
    final double centerX = spot?.rect.center.dx ?? frame.width / 2;
    final double left = (centerX - width / 2).clamp(
      tutorialBubbleSideMargin,
      math.max(
        tutorialBubbleSideMargin,
        frame.width - tutorialBubbleSideMargin - width,
      ),
    );
    final double centered = frame.height - safeTop - safeBottom;

    if (spot != null) {
      final bool below = spot.rect.center.dy < frame.height * 0.5;
      final double notchX = (spot.rect.center.dx - left).clamp(
        tutorialNotchInset,
        math.max(tutorialNotchInset, width - tutorialNotchInset),
      );
      if (below) {
        final double top = spot.rect.bottom + tutorialBubbleGap;
        final double room = frame.height - safeBottom - top;
        if (room >= tutorialBubbleMinDockedHeight) {
          return TutorialBubbleLayout._(
            left: left,
            width: width,
            maxHeight: room,
            top: top,
            below: true,
            notchX: notchX,
          );
        }
      } else {
        final double bottom = frame.height - spot.rect.top + tutorialBubbleGap;
        final double room = spot.rect.top - tutorialBubbleGap - safeTop;
        if (room >= tutorialBubbleMinDockedHeight) {
          return TutorialBubbleLayout._(
            left: left,
            width: width,
            maxHeight: room,
            bottom: bottom,
            below: false,
            notchX: notchX,
          );
        }
      }
    }
    return TutorialBubbleLayout._(
      left: left,
      width: width,
      maxHeight: math.max(0, centered),
    );
  }

  /// Linker Rand.
  final double left;

  /// Breite.
  final double width;

  /// Größte Höhe; darüber scrollt die Blase in sich.
  final double maxHeight;

  /// Oberkante, wenn die Blase unter dem Loch steht.
  final double? top;

  /// Abstand der Unterkante vom unteren Rand, wenn sie darüber steht.
  final double? bottom;

  /// `true` unter dem Loch, `false` darüber, `null` mittig ohne Spitze.
  final bool? below;

  /// Waagerechte Lage der Spitze innerhalb der Blase, oder `null`.
  final double? notchX;
}
