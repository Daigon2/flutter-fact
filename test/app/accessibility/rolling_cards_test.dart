import 'package:fact_app/app/onboarding/widgets/tutorial_bubble.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Karten, die bei großer Schrift rollen, müssen es auch zeigen, und das
/// Wichtigste steht da, ohne dass man rollt (E-623, P121).
void main() {
  setUpAll(loadAppFonts);

  Future<ProviderContainer> show(WidgetTester tester, MainScreen screen) =>
      showMainScreen(
        tester,
        screen,
        size: const Size(320, 711),
        textScale: 2,
        textSize: TextSize.large,
      );

  for (final MainScreen screen in <MainScreen>[
    MainScreen.tutorial,
    MainScreen.mapTour,
    MainScreen.mapNudge,
    MainScreen.mapHunt,
    MainScreen.audioDialog,
  ]) {
    testWidgets('ein Balken zeigt, dass es weitergeht: ${screen.name}', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await show(tester, screen);
      final Iterable<RawScrollbar> bars = tester
          .widgetList<RawScrollbar>(find.byType(RawScrollbar))
          .where(
            (RawScrollbar bar) =>
                (bar.thumbVisibility ?? false) &&
                (bar.controller?.hasClients ?? false) &&
                bar.controller!.position.maxScrollExtent > 0,
          );
      expect(bars, isNotEmpty);
      await leaveMainScreen(tester, app);
    });
  }

  testWidgets('im Tutorial steht der Anfang der Erklärung schon da', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await show(tester, MainScreen.tutorial);
    final Finder body = find.textContaining('Die Figur steht da');
    final Rect seen = tester.getRect(
      find.ancestor(of: body, matching: find.byType(Scrollable)).first,
    );
    // Eine Zeile: 15 Punkte, 1,45 hoch, zweimal und „Groß“.
    const double line = 15 * 1.45 * 2 * 1.15;
    expect(tester.getRect(body).top + line, lessThan(seen.bottom));
    expect(find.byKey(TutorialBubble.nextKey).hitTestable(), findsOneWidget);
    await leaveMainScreen(tester, app);
  });

  testWidgets('„Weg zeigen“ ist im Rundgang ohne Rollen zu treffen', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await show(tester, MainScreen.mapTour);
    final Control way = controlsOnScreen(
      tester,
    ).singleWhere((Control control) => control.name == 'Weg zeigen');
    expect(isHitInTheMiddle(tester, way), isTrue);
    await leaveMainScreen(tester, app);
  });
}
