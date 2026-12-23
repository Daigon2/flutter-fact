import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_spin.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('die Stationen der Quelle, `index.html:76`', () {
    void at(int milliseconds, double scale, double degrees) {
      final frame = factCollectSpinAt(Duration(milliseconds: milliseconds));
      expect(frame.scale, closeTo(scale, 1e-6), reason: '$milliseconds ms');
      expect(frame.degrees, closeTo(degrees, 1e-6), reason: '$milliseconds ms');
    }

    at(0, 1, 0);
    at(175, 1.55, 120);
    at(420, 1.25, 300);
    at(595, 0.9, 360);
    at(700, 1, 360);
    at(5000, 1, 360);
  });

  Future<void> pumpSpin(WidgetTester tester, {bool still = false}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: FactCollectSpin(
              origin: const Offset(200, 300),
              style: unknownFactCategoryStyle,
              mapScale: 1,
            ),
          ),
        ),
      );

  Finder drawn() => find.descendant(
    of: find.byType(FactCollectSpin),
    matching: find.byType(CustomPaint),
  );

  testWidgets('dreht 700 ms und ist dann weg', (tester) async {
    await pumpSpin(tester);
    expect(drawn(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 690));
    expect(drawn(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 20));
    expect(drawn(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bewegung reduzieren: nichts', (tester) async {
    await pumpSpin(tester, still: true);
    expect(drawn(), findsNothing);
  });
}
