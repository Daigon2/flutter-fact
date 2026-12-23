import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/presentation/picture_point.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vom Finger zur Stelle im Bild (F5, R1 bis R3 in
/// `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  final Matrix4 none = Matrix4.identity();

  /// Zweifach um die Mitte des Feldes.
  Matrix4 twice(Size area) =>
      Matrix4.diagonal3Values(2, 2, 1)
        ..setTranslationRaw(-area.width / 2, -area.height / 2, 0);

  test('R1: 1600 × 1200 auf 320 Punkten Breite', () {
    final Rect frame = pictureFrame(const Size(320, 240), 1600 / 1200);
    expect(frame, const Rect.fromLTWH(0, 0, 320, 240));
    expect(
      pointUnder(const Offset(160, 60), frame: frame, zoom: none),
      const ImagePoint(500, 250),
    );
  });

  test('R2: Zoom 2 um die Mitte', () {
    const Size area = Size(320, 240);
    final Rect frame = pictureFrame(area, 1600 / 1200);
    ImagePoint? at(double x, double y) =>
        pointUnder(Offset(x, y), frame: frame, zoom: twice(area));
    expect(at(160, 120), const ImagePoint(500, 500));
    expect(at(0, 0), const ImagePoint(250, 250));
  });

  test('R2: im Rand neben dem Bild liegt keine Stelle', () {
    const Size tall = Size(320, 400);
    final Rect frame = pictureFrame(tall, 1600 / 1200);
    expect(frame, const Rect.fromLTWH(0, 80, 320, 240));
    ImagePoint? at(double x, double y) =>
        pointUnder(Offset(x, y), frame: frame, zoom: none);
    expect(at(160, 40), isNull);
    expect(at(160, 361), isNull);
    expect(at(160, 200), const ImagePoint(500, 500));

    const Size wide = Size(400, 240);
    final Rect inWide = pictureFrame(wide, 1600 / 1200);
    expect(inWide, const Rect.fromLTWH(40, 0, 320, 240));
    expect(
      pointUnder(const Offset(20, 100), frame: inWide, zoom: none),
      isNull,
    );
  });

  test('R3: jede Ecke ist 0 oder 1000, auch bei krummen Maßen', () {
    for (final (Size area, double aspect) in <(Size, double)>[
      (const Size(320, 240), 4 / 3),
      (const Size(350.4, 337.6), 1600 / 1067),
      (const Size(280, 500.7), 733 / 1600),
    ]) {
      final Rect frame = pictureFrame(area, aspect);
      for (final Matrix4 zoom in <Matrix4>[none, twice(area)]) {
        ImagePoint? at(Offset corner) => pointUnder(
          MatrixUtils.transformPoint(zoom, corner),
          frame: frame,
          zoom: zoom,
        );
        expect(at(frame.topLeft), const ImagePoint(0, 0));
        expect(at(frame.topRight), const ImagePoint(1000, 0));
        expect(at(frame.bottomLeft), const ImagePoint(0, 1000));
        expect(at(frame.bottomRight), const ImagePoint(1000, 1000));
      }
    }
  });

  test('der Ring sitzt da, wo der Finger war', () {
    const Size area = Size(320, 400);
    final Rect frame = pictureFrame(area, 4 / 3);
    const Offset finger = Offset(131, 222);
    final ImagePoint point = pointUnder(
      finger,
      frame: frame,
      zoom: twice(area),
    )!;
    expect(
      (placeOf(point, frame: frame, zoom: twice(area)) - finger).distance,
      lessThan(1),
    );
  });

  test('was an den Server geht, und was davon wieder eine Stelle ist', () {
    expect(const ImagePoint(412, 655).wire, '412;655');
    expect(ImagePoint.tryParse('412;655'), const ImagePoint(412, 655));
    for (final String other in <String>[
      '',
      'c2',
      '412',
      '412;655;1',
      '-1;5',
      '1001;5',
      '4.5;5',
    ]) {
      expect(ImagePoint.tryParse(other), isNull, reason: other);
    }
  });
}
