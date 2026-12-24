import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fährt die Bildschirmtastatur mit [height] aus, wie auf dem Handy erst,
/// wenn ein Feld den Fokus hat.
Future<void> openKeyboard(WidgetTester tester, {double height = 300}) async {
  tester.view.viewInsets = FakeViewPadding(
    bottom: height * tester.view.devicePixelRatio,
  );
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpAndSettle();
}

/// Ob [finder] ganz über der Tastatur steht.
void expectAboveKeyboard(WidgetTester tester, Finder finder) {
  final double free =
      (tester.view.physicalSize.height - tester.view.viewInsets.bottom) /
      tester.view.devicePixelRatio;
  final Rect rect = tester.getRect(finder);
  expect(rect.bottom, lessThanOrEqualTo(free), reason: '$finder');
  expect(rect.top, greaterThanOrEqualTo(0), reason: '$finder');
}
