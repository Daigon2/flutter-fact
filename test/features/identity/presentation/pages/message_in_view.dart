import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prüft, dass eine Meldung ganz im sichtbaren Teil des Formulars steht (P115).
///
/// `findsOneWidget` allein sagt darüber nichts: die Seiten bauen ihr Formular
/// am Stück, auch das Weggescrollte.
void expectInView(WidgetTester tester, Finder message) {
  final Rect box = tester.getRect(message);
  final Rect view = tester.getRect(
    find.ancestor(of: message, matching: find.byType(SingleChildScrollView)),
  );
  expect(box.top, greaterThanOrEqualTo(view.top), reason: '$box in $view');
  expect(box.bottom, lessThanOrEqualTo(view.bottom), reason: '$box in $view');
}
