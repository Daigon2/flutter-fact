import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screen_findings.dart';
import '../../support/main_screens.dart';

/// Alle Hauptbildschirme bei großer Schrift (E-620, P121).
///
/// Nichts läuft über, kein Wort wird zerteilt, keine Beschriftung in Chip oder
/// Feld ist abgeschnitten, kein Text liegt auf einem anderen, und jedes
/// Bedienelement lässt sich treffen, notfalls nach dem Rollen. Dazu hat jedes
/// einen Namen und tut etwas, wenn ein Vorleser es auslöst.
void main() {
  setUpAll(loadAppFonts);

  for (final (double width, double scale) in const <(double, double)>[
    (320, 2),
    (390, 2),
    (320, 3),
    (390, 3),
  ]) {
    group('$width breit, Schrift ${(scale * 100).round()} % und „Groß“:', () {
      for (final MainScreen screen in MainScreen.values) {
        testWidgets(screen.name, (WidgetTester tester) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: Size(width, 700),
            textScale: scale,
            textSize: TextSize.large,
          );
          final MainScreenFindings found = MainScreenFindings(screen);
          await scrollThroughEverything(tester, () => found.look(tester));
          expect(found.problems, isEmpty);
          await leaveMainScreen(tester, app);
        });
      }
    });
  }

  group('bei normaler Schrift hat jeder Knopf Namen und Wirkung:', () {
    for (final MainScreen screen in MainScreen.values) {
      testWidgets(screen.name, (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(tester, screen);
        final MainScreenFindings found = MainScreenFindings(screen);
        await scrollThroughEverything(tester, () => found.look(tester));
        expect(found.silent, isEmpty);
        await leaveMainScreen(tester, app);
      });
    }
  });
}
