import 'package:fact_app/app/theme/app_reduced_motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// „Bewegung reduzieren“ auf dem iPhone (P98, E-273).
///
/// iOS meldet die Einstellung als `reduceMotion`, Android als
/// `disableAnimations`. `MediaQuery` kennt nur das zweite.
void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    AppReducedMotion(
      child: Builder(
        builder: (BuildContext context) => Text(
          MediaQuery.disableAnimationsOf(context) ? 'ruhig' : 'bewegt',
          textDirection: TextDirection.ltr,
        ),
      ),
    ),
  );

  void device(WidgetTester tester, FakeAccessibilityFeatures features) {
    tester.platformDispatcher.accessibilityFeaturesTestValue = features;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  testWidgets('ohne Einstellung bewegt sich alles', (tester) async {
    await pump(tester);
    expect(find.text('bewegt'), findsOneWidget);
  });

  testWidgets('iPhone: „Bewegung reduzieren“ kommt an', (tester) async {
    device(tester, const FakeAccessibilityFeatures(reduceMotion: true));
    await pump(tester);
    expect(find.text('ruhig'), findsOneWidget);
  });

  testWidgets('Android: „Animationen entfernen“ bleibt, wie es war', (
    tester,
  ) async {
    device(tester, const FakeAccessibilityFeatures(disableAnimations: true));
    await pump(tester);
    expect(find.text('ruhig'), findsOneWidget);
  });

  testWidgets('ein Umschalten zur Laufzeit wirkt, in beide Richtungen', (
    tester,
  ) async {
    await pump(tester);

    device(tester, const FakeAccessibilityFeatures(reduceMotion: true));
    await tester.pump();
    expect(find.text('ruhig'), findsOneWidget);

    device(tester, const FakeAccessibilityFeatures());
    await tester.pump();
    expect(find.text('bewegt'), findsOneWidget);
  });
}
