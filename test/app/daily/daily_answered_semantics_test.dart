import 'dart:ui' show Tristate;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Die beantwortete Geschichte des Tages mit Vorleser (E-619, P121): die ganze
/// Seite hing an „Stadt merken“ und meldete sich als ein Schalter, der aus ist.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('nur „Stadt merken“ selbst ist ein Schalter, und er schaltet', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.dailyAnswered,
    );
    final Map<String, Control> switches = <String, Control>{};
    await scrollThroughEverything(tester, () {
      for (final Control control in controlsOnScreen(tester)) {
        if (control.data.flagsCollection.isToggled != Tristate.none) {
          switches[control.name] = control;
        }
      }
    });
    expect(switches.keys, <String>['♡ Stadt für meine Reise merken']);
    expect(switches.values.single.canBeTriggered, isTrue);
    await leaveMainScreen(tester, app);
  });
}
