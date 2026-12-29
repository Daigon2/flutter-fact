import 'package:fact_app/features/discover_home/domain/sheet_heights.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie hoch das Blatt „Entdecken“ in jeder Stufe steht (P173, S3).
void main() {
  SheetHeights heights({
    double height = 844,
    double top = 47,
    double bottom = 83,
  }) => SheetHeights(height: height, topInset: top, bottomInset: bottom);

  test('auf einem Handy sind es drei Stufen', () {
    final SheetHeights phone = heights();

    expect(phone.stages, SheetStage.values);
    expect(phone.of(SheetStage.small), 143);
    expect(phone.of(SheetStage.medium), moreOrLessEquals(844 * 0.44));
    expect(phone.of(SheetStage.full), 844 - 47);
  });

  test('mittel ist nie niedriger als 331', () {
    expect(heights(height: 667).of(SheetStage.medium), 331);
  });

  test('ist mittel schon voll, bleiben zwei Stufen', () {
    final SheetHeights landscape = heights(height: 320, top: 0);

    expect(landscape.stages, <SheetStage>[SheetStage.small, SheetStage.full]);
    expect(landscape.shown(SheetStage.medium), SheetStage.full);
    expect(landscape.larger(SheetStage.small), SheetStage.full);
    expect(landscape.smaller(SheetStage.full), SheetStage.small);
  });

  test('passt nur eine Stufe, ist es klein', () {
    final SheetHeights tiny = heights(height: 90, top: 0);

    expect(tiny.stages, <SheetStage>[SheetStage.small]);
    for (final SheetStage wanted in SheetStage.values) {
      expect(tiny.shown(wanted), SheetStage.small);
    }
  });

  test('die Höhen steigen echt an und passen immer auf den Bildschirm', () {
    for (double height = 1; height < 1400; height += 7) {
      for (final double bottom in <double>[0, 83, 240]) {
        final SheetHeights any = heights(height: height, bottom: bottom);
        double before = 0;
        for (final SheetStage stage in any.stages) {
          expect(any.of(stage), greaterThan(before), reason: '$height');
          expect(any.of(stage), lessThanOrEqualTo(height));
          before = any.of(stage);
        }
      }
    }
  });

  test('größer und kleiner gehen je eine Stufe, an den Enden keine', () {
    final SheetHeights phone = heights();

    expect(phone.larger(SheetStage.small), SheetStage.medium);
    expect(phone.larger(SheetStage.medium), SheetStage.full);
    expect(phone.larger(SheetStage.full), isNull);
    expect(phone.smaller(SheetStage.full), SheetStage.medium);
    expect(phone.smaller(SheetStage.medium), SheetStage.small);
    expect(phone.smaller(SheetStage.small), isNull);
  });

  group('nach dem Loslassen', () {
    test('ohne Schwung zur nächsten Stufe', () {
      final SheetHeights phone = heights();

      expect(phone.restingAt(160), SheetStage.small);
      expect(phone.restingAt(350), SheetStage.medium);
      expect(phone.restingAt(700), SheetStage.full);
    });

    test('mit Schwung in seine Richtung', () {
      final SheetHeights phone = heights();

      expect(phone.restingAt(160, velocity: 900), SheetStage.medium);
      expect(phone.restingAt(700, velocity: -900), SheetStage.medium);
      expect(phone.restingAt(350, velocity: -900), SheetStage.small);
      expect(phone.restingAt(797, velocity: 900), SheetStage.full);
    });
  });

  test('zwischen den Stufen steht es auf keiner', () {
    final SheetHeights phone = heights();

    expect(phone.at(143.2), SheetStage.small);
    expect(phone.at(200), isNull);
  });
}
