import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('zwischen Kreis und Spitze der Fahne ist keine Lücke', (
    tester,
  ) async {
    const double size = 100;
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    paintTourPin(
      Canvas(recorder),
      size: size,
      color: Colors.black,
      content: (_, _, _) {},
    );
    final ByteData pixels = (await tester.runAsync(() async {
      final ui.Image image = await recorder.endRecording().toImage(100, 120);
      return (await image.toByteData())!;
    }))!;
    // Die Mittellinie, vom unteren Rand des Kreises bis kurz vor die Spitze.
    for (int y = 90; y < 112; y++) {
      expect(pixels.getUint8((y * 100 + 50) * 4 + 3), 255, reason: 'Zeile $y');
    }
  });
}
