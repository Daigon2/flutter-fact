import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Pillen und Karten unten auf der Karte (E-613, P121): bei großer Schrift
/// wuchs die Jagd-Pille oben aus dem Bildschirm, und ihre Knöpfe mit ihr.
void main() {
  setUpAll(loadAppFonts);

  const List<MainScreen> screens = <MainScreen>[
    MainScreen.mapHunt,
    MainScreen.mapHuntHint,
    MainScreen.mapHuntDone,
    MainScreen.mapTour,
    MainScreen.mapRound,
  ];

  /// Darunter beginnt der freie Streifen der Karte: Stadt und Coins stehen
  /// darüber.
  const double cityPillBottom = 150;

  for (final MainScreen screen in screens) {
    for (final Size size in const <Size>[Size(320, 568), Size(390, 844)]) {
      for (final double scale in const <double>[1, 2, 3]) {
        testWidgets('${screen.name}: auf ${size.width.round()} mal '
            '${size.height.round()} bei $scale bleibt ein Stück Karte frei, '
            'und jeder Knopf ist zu erreichen', (WidgetTester tester) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: size,
            textScale: scale,
            textSize: scale == 1 ? TextSize.normal : TextSize.large,
          );
          expect(
            bottomCardRects(tester).single.top,
            greaterThan(cityPillBottom + 40),
          );

          final Finder card = find.byWidgetPredicate(
            (Widget widget) =>
                widget is HuntPill ||
                widget is TourWalkCard ||
                widget is OwnRoundPill,
          );
          final Set<String> seen = <String>{};
          final Set<String> reached = <String>{};
          await scrollThroughEverything(tester, () {
            for (final Control control in controlsWithin(tester, card)) {
              seen.add(control.name);
              if (isHitInTheMiddle(tester, control)) reached.add(control.name);
            }
          });
          expect(seen, isNotEmpty);
          expect(seen.difference(reached), isEmpty);
          expect(tester.takeException(), isNull);
          await leaveMainScreen(tester, app);
        });
      }
    }
  }

  testWidgets(
    '„Rätsel öffnen“ ist auch bei dreifacher Schrift ohne Rollen da',
    (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapHunt,
        size: const Size(320, 568),
        textScale: 3,
        textSize: TextSize.large,
      );
      final Rect card = bottomCardRects(tester).single;
      final Rect button = tester.getRect(find.byKey(HuntPill.openPuzzleKey));
      expect(card.contains(button.topLeft), isTrue);
      expect(card.contains(button.bottomRight), isTrue);
      await leaveMainScreen(tester, app);
    },
  );
}
