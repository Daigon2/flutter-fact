import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wo eine Karte unten steht (P143, E-728).
void main() {
  ({double left, double right}) sides(double width, double height) =>
      mapCardSides(screenWidth: width, screenHeight: height, inset: 12);

  for (final (double width, double height) in const <(double, double)>[
    (320, 568),
    (360, 800),
    (390, 844),
    (430, 932),
    (400, 800),
    (507, 1024),
  ]) {
    test('${width.round()} mal ${height.round()}: volle Breite wie bisher', () {
      expect(sides(width, height), (left: 12, right: 12));
    });
  }

  test('ein Tablet hochkant: in der Mitte und nicht breiter als nötig', () {
    expect(sides(800, 1280), (left: 140, right: 140));
    expect(sides(1024, 1366), (left: 252, right: 252));
  });

  for (final (double width, double height) in const <(double, double)>[
    (960, 600),
    (1280, 800),
    (1366, 1024),
  ]) {
    test('${width.round()} mal ${height.round()} quer: links, und die Figur '
        'in der Mitte bleibt frei', () {
      final ({double left, double right}) at = sides(width, height);
      expect(at.left, 12);
      expect(
        width - at.right,
        lessThanOrEqualTo(width / 2 - mapCardFigureRoom),
      );
      expect(
        width - at.right - at.left,
        inInclusiveRange(mapCardMinWidth, mapCardMaxWidth),
      );
    });
  }

  test('fast quadratisch und zu schmal für zwei Hälften: in der Mitte', () {
    expect(sides(700, 690), (left: 90, right: 90));
  });
}
