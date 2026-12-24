import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';
import '../../support/text_layout.dart';

/// Der Kiosk bei großer Schrift (E-618, P121): der Titel stand Buchstabe für
/// Buchstabe untereinander, die Coins lagen darauf, und Knöpfe ragten hinaus.
void main() {
  setUpAll(loadAppFonts);

  for (final (double width, double scale, TextSize textSize)
      in const <(double, double, TextSize)>[
        (390, 1, TextSize.normal),
        (320, 1, TextSize.normal),
        (320, 1.3, TextSize.normal),
        (390, 1.5, TextSize.large),
        (320, 2, TextSize.large),
        (390, 2, TextSize.large),
        (320, 3, TextSize.large),
        (390, 3, TextSize.large),
      ]) {
    for (final MainScreen screen in const <MainScreen>[
      MainScreen.kiosk,
      MainScreen.kioskGuest,
      MainScreen.kioskBuy,
    ]) {
      testWidgets('${screen.name} hält bei $width und $scale '
          '${textSize.name}', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          screen,
          size: Size(width, 700),
          textScale: scale,
          textSize: textSize,
        );
        if (screen == MainScreen.kiosk) {
          await _openHeadSlot(tester);
        }
        final Set<String> broken = <String>{};
        final Set<String> overlapping = <String>{};
        final Set<String> outside = <String>{};
        await scrollThroughEverything(tester, () {
          broken.addAll(wordsBrokenApart());
          if (screen != MainScreen.kioskBuy) {
            overlapping.addAll(textsOverlapping());
          }
          for (final Control control in controlsWithin(
            tester,
            find.byType(KioskPage),
          )) {
            // Nur die Reiter der Abteilungen rollen zur Seite.
            if (control.rect.right > width + 0.5 &&
                control.data.flagsCollection.isSelected.toString() ==
                    'Tristate.none') {
              outside.add('$control');
            }
          }
        });
        expect(broken, isEmpty);
        expect(overlapping, isEmpty);
        expect(outside, isEmpty);
        expect(tester.takeException(), isNull);
        await leaveMainScreen(tester, app);
      });
    }
  }

  testWidgets('jeder Knopf einer Zeile sagt, für welches Teil er ist, und '
      'steht für sich', (WidgetTester tester) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.kiosk,
      size: const Size(390, 844),
    );
    await _openHeadSlot(tester);
    final List<String> names = <String>[];
    await scrollThroughEverything(tester, () {
      names.addAll(<String>[
        for (final Control control in controlsOnScreen(tester)) control.name,
      ]);
    });
    expect(names, isNot(contains('Kaufen')));
    expect(names, contains('Kaufen, Mütze'));
    // Der Name des Teils steht nicht noch einmal in einem Kasten mit allen
    // anderen.
    expect(find.semantics.byLabel(RegExp('Mütze[^]*Kaufen')), findsNothing);
    await leaveMainScreen(tester, app);
  });

  testWidgets('als Gast ist „Anmelden“ ein eigener Knopf', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.kioskGuest,
      size: const Size(390, 844),
    );
    final Control signIn = controlsOnScreen(
      tester,
    ).singleWhere((Control control) => control.name.contains('Anmelden'));
    expect(signIn.name, 'Anmelden');
    expect(signIn.canBeTriggered, isTrue);
    expect(isHitInTheMiddle(tester, signIn), isTrue);
    await leaveMainScreen(tester, app);
  });
}

Future<void> _openHeadSlot(WidgetTester tester) async {
  final Finder slot = find.text('Kopf');
  await tester.scrollUntilVisible(
    slot,
    120,
    scrollable: find
        .descendant(
          of: find.byType(KioskPage),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await Scrollable.ensureVisible(tester.element(slot), alignment: 0.3);
  await tester.pump();
  await tester.tap(slot);
  await tester.pump(const Duration(milliseconds: 300));
}
