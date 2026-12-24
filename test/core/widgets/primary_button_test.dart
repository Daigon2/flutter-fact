import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/rendered_pixels.dart';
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

  // E-480: bis P133 sah ein gesperrter Knopf aus wie ein bereiter.
  for (final ThemeData theme in <ThemeData>[
    FactTheme.light(),
    FactTheme.dark(),
  ]) {
    group('gesperrt, ${theme.brightness.name}', () {
      const Key picture = Key('picture');
      final FactColors colors = theme.extension<FactColors>()!;

      Future<Size> show(WidgetTester tester, VoidCallback? onPressed) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: picture,
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: PrimaryButton(label: 'Weiter', onPressed: onPressed),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byType(PrimaryButton));
      }

      testWidgets('ist nichts mehr rot', (WidgetTester tester) async {
        await show(tester, () {});
        expect(
          await countPixels(tester, picture, colors.redFill),
          greaterThan(1000),
        );

        await show(tester, null);
        expect(await countPixels(tester, picture, colors.redFill), 0);
      });

      // Die Kontrastprüfung der App lässt Gesperrtes aus, deshalb eigens.
      testWidgets('bleibt die Schrift lesbar', (WidgetTester tester) async {
        await show(tester, null);
        expect(
          await countPixels(tester, picture, colors.surface3, tolerance: 0),
          greaterThan(1000),
        );
        expect(
          contrastBetween(
            tester.widget<Text>(find.text('Weiter')).style!.color!,
            colors.surface3,
          ),
          greaterThanOrEqualTo(readableTextContrast),
        );
      });

      testWidgets('springt beim Freigeben nicht', (WidgetTester tester) async {
        expect(await show(tester, null), await show(tester, () {}));
      });
    });
  }

  testWidgets('beim Drücken gesperrt, steht er danach nicht eingesunken da', (
    WidgetTester tester,
  ) async {
    Future<double> top(VoidCallback? onPressed) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: FactTheme.light(),
          home: Center(
            child: PrimaryButton(label: 'Los', onPressed: onPressed),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.text('Los')).dy;
    }

    final double rest = await top(() {});
    final TestGesture finger = await tester.startGesture(
      tester.getCenter(find.text('Los')),
    );
    await tester.pump(kPressTimeout);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Los')).dy,
      rest + PrimaryButton.pressDepth,
    );
    await top(null);
    await finger.up();

    expect(await top(() {}), rest);
  });
}
