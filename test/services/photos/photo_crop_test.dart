import 'dart:math' as math;

import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ({double left, double top, double width, double height}) boxOf(
    PhotoCrop crop,
  ) => (left: crop.left, top: crop.top, width: crop.width, height: crop.height);

  test('beginnt mit so viel wie möglich aus der Mitte', () {
    expect(boxOf(PhotoCrop.whole(4000, 3000)), (
      left: 0,
      top: 0,
      width: 4000,
      height: 3000,
    ));
    expect(boxOf(PhotoCrop.whole(3000, 4000)), (
      left: 0,
      top: 875,
      width: 3000,
      height: 2250,
    ));
  });

  test('4:3 quer, nur wo es nicht reicht hoch oder quadratisch', () {
    for (final (int width, int height, double ratio)
        in const <(int, int, double)>[
          (4000, 3000, 4 / 3),
          (3000, 4000, 4 / 3),
          (800, 600, 4 / 3),
          (600, 900, 3 / 4),
          (700, 700, 1),
          (600, 600, 1),
        ]) {
      final PhotoCrop crop = PhotoCrop.whole(width, height);
      expect(crop.ratio, ratio, reason: '$width × $height');
      final ({int width, int height}) output = crop.output;
      expect(
        math.min(output.width, output.height),
        greaterThanOrEqualTo(photoShortestSide),
        reason: '$width × $height',
      );
    }
  });

  test('Q6: hinein geht es nur, bis die kurze Seite 600 hat', () {
    for (final (int width, int height) in const <(int, int)>[
      (4096, 3072),
      (900, 1000),
      (600, 900),
      (650, 650),
    ]) {
      final PhotoCrop crop = PhotoCrop.whole(width, height).zoomedBy(100);
      expect(crop.zoom, closeTo(crop.maxZoom, 1e-9));
      final ({int width, int height}) output = crop.output;
      expect(math.min(output.width, output.height), 600);
    }
    expect(PhotoCrop.isTooSmall(599, 4000), isTrue);
    expect(PhotoCrop.isTooSmall(4000, 599), isTrue);
    expect(PhotoCrop.isTooSmall(600, 600), isFalse);
  });

  test('heraus geht es nur bis zum ganzen Bild', () {
    final PhotoCrop start = PhotoCrop.whole(4000, 3000);
    expect(start.zoomedBy(2).zoomedBy(0.01), start);
  });

  test('was unter dem Finger liegt, bleibt dort', () {
    final PhotoCrop before = PhotoCrop.whole(4000, 3000).zoomedBy(2);
    final PhotoCrop after = before.zoomedBy(1.5, x: 0.25, y: 0.75);
    expect(
      after.left + after.width * 0.25,
      closeTo(before.left + before.width * 0.25, 1e-9),
    );
    expect(
      after.top + after.height * 0.75,
      closeTo(before.top + before.height * 0.75, 1e-9),
    );
  });

  test('Schieben endet am Rand', () {
    final PhotoCrop crop = PhotoCrop.whole(4000, 3000).zoomedBy(2);
    expect(crop.movedBy(9, 9).left, 2000);
    expect(crop.movedBy(9, 9).top, 1500);
    expect(crop.movedBy(-9, -9).left, 0);
    expect(crop.movedBy(0.1, 0).left, crop.left + 200);
  });

  test('Q5: Drehen nimmt die Stelle mit', () {
    // Der Ausschnitt oben links liegt nach einer Drehung oben rechts.
    final PhotoCrop crop = PhotoCrop.whole(3000, 3000).zoomedBy(3, x: 0, y: 0);
    final PhotoCrop turned = crop.turned();
    expect(turned.turns, 1);
    expect(turned.zoom, closeTo(crop.zoom, 1e-9));
    expect(
      turned.left + turned.width / 2,
      closeTo(3000 - (crop.top + crop.height / 2), 200),
    );
    expect(turned.turned().turned().turned().turns, 0);
  });

  test('größer als 1600 wird es nie, kleiner nur wenn nötig', () {
    expect(PhotoCrop.whole(4096, 3072).output, (width: 1600, height: 1200));
    expect(PhotoCrop.whole(1000, 750).output, (width: 1000, height: 750));
  });
}
