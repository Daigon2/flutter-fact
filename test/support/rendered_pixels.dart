import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie viele Pixel unter dem `RepaintBoundary` [key] die Farbe [color] haben,
/// ohne ihren Alphawert, mit etwas Spiel für halbe Deckung.
Future<int> countPixels(
  WidgetTester tester,
  Key key,
  Color color, {
  int tolerance = 24,
}) async => (await tester.runAsync(() async {
  final RenderRepaintBoundary box = tester.renderObject(find.byKey(key));
  final ui.Image image = await box.toImage();
  final ByteData bytes = (await image.toByteData())!;
  image.dispose();
  final int rgb = color.toARGB32();
  final List<int> want = <int>[
    (rgb >> 16) & 0xFF,
    (rgb >> 8) & 0xFF,
    rgb & 0xFF,
  ];
  int count = 0;
  for (int i = 0; i < bytes.lengthInBytes; i += 4) {
    bool same = true;
    for (int c = 0; c < 3; c++) {
      same = same && (bytes.getUint8(i + c) - want[c]).abs() <= tolerance;
    }
    if (same) {
      count++;
    }
  }
  return count;
}))!;
