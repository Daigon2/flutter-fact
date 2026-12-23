import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_spotlight.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was im Loch wirklich zu sehen ist, am Bildpunkt gemessen (E-111).
///
/// Ein `BoxShadow` ohne Ausdehnung füllt in Flutter auch das Innere der Form,
/// anders als `box-shadow` im Browser. Am Widget-Baum ist das nicht zu sehen.
void main() {
  testWidgets('das Loch bleibt frei, der Schein liegt nur außen (E-111)', (
    tester,
  ) async {
    const Key boundary = Key('flaeche');
    final TutorialSpot spot = tutorialSpotFor(
      const Rect.fromLTWH(160, 260, 80, 80),
      TutorialSpotShape.circle,
      10,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: boundary,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: TutorialSpotlight(
              spot: spot,
              demoBalloon: false,
              reduceMotion: true,
            ),
          ),
        ),
      ),
    );

    final RenderRepaintBoundary render = tester.renderObject(
      find.byKey(boundary),
    );
    late final ByteData pixels;
    late final int width;
    await tester.runAsync(() async {
      final ui.Image image = await render.toImage();
      width = image.width;
      pixels = (await image.toByteData())!;
      image.dispose();
    });
    Color at(Offset point) {
      final int offset = (point.dy.round() * width + point.dx.round()) * 4;
      return Color.fromARGB(
        pixels.getUint8(offset + 3),
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      );
    }

    final Offset center = spot.rect.center;
    final double radius = spot.rect.width / 2;
    expect(at(center), const Color(0xFFFFFFFF));
    expect(at(center + Offset(radius - 4, 0)), const Color(0xFFFFFFFF));
    // Gegenprobe: der Ring selbst ist da.
    expect(at(center + Offset(radius + 2, 0)), isNot(const Color(0xFFFFFFFF)));
  });
}
