import 'dart:math' as math;

import 'package:fact_app/app/onboarding/tour_steps.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

/// Die Rechnungen des Tutorials ohne Widget: Loch und Lage der Blase.
///
/// Reine Funktionen, damit sie ohne Bildschirm prüfbar sind. Quelle ist
/// `02_Frontend/app/screen-tour.jsx` am Stand `35d734b`.

/// Durchmesser des Lochs um den Muster-Ballon, `w: 104` (`:235`).
const double tourDemoSpotSize = 104;

/// Abstand zwischen Loch und Blase, `gap = 16` (`:306`).
const double tourBubbleGap = 16;

/// Größte Breite der Blase, `Math.min(frame.w - 32, 320)` (`:307`).
const double tourBubbleMaxWidth = 320;

/// Seitenrand der Blase, 16 (`:307-308`).
const double tourBubbleSideMargin = 16;

/// Spielraum der Spitze zum Blasenrand, 22 (`:310`).
const double tourNotchInset = 22;

/// Unter dieser Höhe neben dem Loch steht die Blase lieber in der Mitte.
///
/// Die Quelle kennt den Fall nicht: sie dockt immer an und läuft bei großer
/// Schrift aus dem Bild. 160 reicht für Anzeige, eine Titelzeile und die
/// Knöpfe; darunter wäre die Blase nur noch ein Scrollfenster.
const double tourBubbleMinDockedHeight = 160;

/// Das Loch im Verdunkler.
@immutable
final class TourSpot {
  /// Erzeugt ein Loch aus [rect] mit dem Eckradius [radius].
  const TourSpot(this.rect, this.radius);

  /// Lage und Größe in Koordinaten der Bezugsfläche.
  final Rect rect;

  /// Eckradius; die halbe kürzere Seite, also Kreis oder Pille.
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is TourSpot && other.rect == rect && other.radius == radius;

  @override
  int get hashCode => Object.hash(rect, radius);

  @override
  String toString() => 'TourSpot($rect, r: $radius)';
}

/// Das Loch um [target], `tourSpotFromRect` (`:44-52`).
TourSpot tourSpotFor(Rect target, TourSpotShape shape, double padding) {
  switch (shape) {
    case TourSpotShape.circle:
      final double d = math.max(target.width, target.height) + padding * 2;
      return TourSpot(
        Rect.fromCenter(center: target.center, width: d, height: d),
        d / 2,
      );
    case TourSpotShape.pill:
      final Rect r = target.inflate(padding);
      return TourSpot(r, r.shortestSide / 2);
  }
}

/// Das Loch um den Muster-Ballon, mittig auf [placeholder].
TourSpot tourDemoSpotFor(Rect placeholder) => TourSpot(
  Rect.fromCenter(
    center: placeholder.center,
    width: tourDemoSpotSize,
    height: tourDemoSpotSize,
  ),
  tourDemoSpotSize / 2,
);

/// Ob ein gemessenes Ziel taugt, `tourRectOk` (`:40-42`): nicht winzig und
/// wenigstens teilweise im Bild.
bool tourRectUsable(Rect r, Size frame) =>
    r.width > 4 &&
    r.height > 4 &&
    r.left > -r.width &&
    r.top > -r.height &&
    r.left < frame.width &&
    r.top < frame.height;

/// Wo die Blase steht, `screen-tour.jsx:303-316`.
@immutable
final class TourBubbleLayout {
  const TourBubbleLayout._({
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
  factory TourBubbleLayout.compute({
    required Size frame,
    required TourSpot? spot,
    required double safeTop,
    required double safeBottom,
  }) {
    final double width = math.min(
      frame.width - tourBubbleSideMargin * 2,
      tourBubbleMaxWidth,
    );
    final double centerX = spot?.rect.center.dx ?? frame.width / 2;
    final double left = (centerX - width / 2).clamp(
      tourBubbleSideMargin,
      math.max(
        tourBubbleSideMargin,
        frame.width - tourBubbleSideMargin - width,
      ),
    );
    final double centered = frame.height - safeTop - safeBottom;

    if (spot != null) {
      final bool below = spot.rect.center.dy < frame.height * 0.5;
      final double notchX = (spot.rect.center.dx - left).clamp(
        tourNotchInset,
        math.max(tourNotchInset, width - tourNotchInset),
      );
      if (below) {
        final double top = spot.rect.bottom + tourBubbleGap;
        final double room = frame.height - safeBottom - top;
        if (room >= tourBubbleMinDockedHeight) {
          return TourBubbleLayout._(
            left: left,
            width: width,
            maxHeight: room,
            top: top,
            below: true,
            notchX: notchX,
          );
        }
      } else {
        final double bottom = frame.height - spot.rect.top + tourBubbleGap;
        final double room = spot.rect.top - tourBubbleGap - safeTop;
        if (room >= tourBubbleMinDockedHeight) {
          return TourBubbleLayout._(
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
    return TourBubbleLayout._(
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
