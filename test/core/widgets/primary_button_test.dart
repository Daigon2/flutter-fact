import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/unbroken_words.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<double> pump(
    WidgetTester tester,
    String label, {
    required double scale,
    required double width,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FactTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Center(
            child: SizedBox(
              width: width,
              child: PrimaryButton(label: label, onPressed: () {}),
            ),
          ),
        ),
      ),
    );
    return tester.getSize(find.text(label)).height;
  }

  testWidgets('dreifache Schrift bricht kein Wort auseinander (E-478)', (
    WidgetTester tester,
  ) async {
    for (final String label in <String>['Antwort abschicken', 'Reiseführer']) {
      await pump(tester, label, scale: 3, width: 256);
      expectNoBrokenWords(tester);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('passt alles, bleibt die Schrift so groß wie eingestellt', (
    WidgetTester tester,
  ) async {
    final double normal = await pump(tester, 'Los', scale: 1, width: 256);
    final double large = await pump(tester, 'Los', scale: 3, width: 256);
    expect(large, closeTo(3 * normal, 3));
  });

  testWidgets('der Knopf nennt seine Größe vorab, auch verkleinert', (
    WidgetTester tester,
  ) async {
    // Der Startbildschirm und jeder `AlertDialog` fragen danach.
    for (final double width in <double>[120, 400]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: FactTheme.light(),
          home: Center(
            child: SizedBox(
              width: width,
              child: IntrinsicHeight(
                child: PrimaryButton(
                  label: 'Datenschutzerklärung lesen',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
      expect(
        tester
            .getRect(find.byType(PrimaryButton))
            .expandToInclude(
              tester.getRect(find.text('Datenschutzerklärung lesen')),
            ),
        tester.getRect(find.byType(PrimaryButton)),
      );
    }
  });
}
