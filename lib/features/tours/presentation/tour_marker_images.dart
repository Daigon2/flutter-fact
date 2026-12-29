/// Die Nummern und die Startfahne als Bilder für die Karte.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:flutter/material.dart';

/// Wo eine Marke neben ihrem Ort steht.
enum TourMarkerPlace {
  /// Mit der Spitze darauf.
  onSpot,

  /// Links davon. So steht die Fahne, wenn ein Stopp am Start liegt (K3).
  left,

  /// Rechts davon, die Nummer dieses Stopps.
  right,

  /// Rechts neben der Schnur des Ballons.
  besideBalloon,
}

/// Wie eine Marke aussieht.
enum TourMarkerLook {
  /// Ein offener Stopp, oder die Fahne.
  open,

  /// Der gewählte oder der nächste Stopp.
  chosen,

  /// Erreicht.
  done,

  /// Ausgelassen.
  skipped,
}

/// Eine Marke. Ohne [number] ist sie die Startfahne.
typedef TourMarker = ({
  int? number,
  TourMarkerLook look,
  TourMarkerPlace place,
});

/// Zeichnet die Marken und nennt ihre Bildnamen.
class TourMarkerImages {
  /// Erzeugt den Zeichner. [textScale] wächst mit der Schrift, aber gedeckelt:
  /// Marken, die sich überdecken, helfen niemandem.
  TourMarkerImages({required double textScale, required this.pixelRatio})
    : _scale = textScale.clamp(1, 1.6);

  final double _scale;

  /// Bildpunkte je Pixel.
  final double pixelRatio;

  /// So hoch über dem Ort sitzt die Mitte eines Abzeichens: neben der Schnur,
  /// unter dem Kopf. Nahe Ballons wachsen nach oben und decken es nicht zu.
  static const double _badgeHeight = 38;

  /// Der Name des Bildes.
  String idOf(TourMarker marker) => <Object>[
    'tour',
    marker.number ?? 'start',
    marker.look.name,
    marker.place.name,
    _scale.toStringAsFixed(2),
    pixelRatio,
  ].join('.');

  double _sizeOf(TourMarker marker) =>
      _scale *
      (marker.number == null
          ? 32
          : marker.place == TourMarkerPlace.besideBalloon
          ? 24
          : marker.look == TourMarkerLook.chosen
          ? 38
          : 30);

  /// Zeichnet [marker].
  Future<MapOverlayImage> draw(TourMarker marker) async {
    final double size = _sizeOf(marker);
    // Das Bild steht mit der Mitte seiner Unterkante auf dem Ort. Wer daneben
    // stehen soll, bekommt ein breiteres Bild und nur dessen eine Hälfte.
    final Size canvasSize = switch (marker.place) {
      TourMarkerPlace.onSpot => Size(size, tourPinHeight(size)),
      TourMarkerPlace.left ||
      TourMarkerPlace.right => Size(2 * size + 4, tourPinHeight(size)),
      TourMarkerPlace.besideBalloon => Size(
        2 * (size + 10),
        _badgeHeight + size / 2,
      ),
    };
    final Offset origin = switch (marker.place) {
      TourMarkerPlace.onSpot || TourMarkerPlace.left => Offset.zero,
      TourMarkerPlace.right => Offset(size + 4, 0),
      TourMarkerPlace.besideBalloon => Offset(size + 20, 0),
    };
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..translate(origin.dx, origin.dy);
    if (marker.place == TourMarkerPlace.besideBalloon) {
      final Offset center = Offset(size / 2, size / 2);
      canvas
        ..drawCircle(center, size / 2, Paint()..color = Colors.white)
        ..drawCircle(center, size / 2 - 2, Paint()..color = _color(marker));
      _sign(marker)(canvas, center, size / 2 - 2);
    } else {
      paintTourPin(
        canvas,
        size: size,
        color: _color(marker),
        content: _sign(marker),
      );
    }
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(
      (canvasSize.width * pixelRatio).ceil(),
      (canvasSize.height * pixelRatio).ceil(),
    );
    picture.dispose();
    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return MapOverlayImage(
      styleId: idOf(marker),
      bytes: bytes!.buffer.asUint8List(),
      pixelRatio: pixelRatio,
    );
  }

  static Color _color(TourMarker marker) => switch (marker.look) {
    // Dunkel ist der Start, rot das Ziel einer fertigen Tour.
    TourMarkerLook.chosen when marker.number == null =>
      FactColors.light.redFill,
    _ when marker.number == null => tourInk,
    TourMarkerLook.open => FactColors.light.redFill,
    TourMarkerLook.chosen => tourInk,
    TourMarkerLook.done => tourDoneGreen,
    TourMarkerLook.skipped => tourSkippedGray,
  };

  void Function(Canvas, Offset, double) _sign(TourMarker marker) {
    if (marker.number == null) {
      return paintTourFlagSign;
    }
    return (Canvas canvas, Offset center, double radius) {
      if (marker.look == TourMarkerLook.done) {
        canvas.drawPath(
          Path()
            ..moveTo(center.dx - radius * 0.42, center.dy + radius * 0.02)
            ..lineTo(center.dx - radius * 0.1, center.dy + radius * 0.36)
            ..lineTo(center.dx + radius * 0.46, center.dy - radius * 0.32),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, radius * 0.24)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        return;
      }
      final TextPainter text = TextPainter(
        text: TextSpan(
          text: '${marker.number}',
          style: FactTypography.emphasis.copyWith(
            fontSize: radius * 1.08,
            height: 1,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text
        ..paint(canvas, center - Offset(text.width / 2, text.height / 2))
        ..dispose();
    };
  }
}
