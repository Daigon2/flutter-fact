import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/progression/presentation/widgets/kiosk_nudge_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';
import '../../support/text_layout.dart';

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
    MainScreen.mapNudge,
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
            greaterThan(cityPillBottom + 80),
          );

          final Finder card = find.byWidgetPredicate(
            (Widget widget) =>
                widget is HuntPill ||
                widget is TourWalkCard ||
                widget is OwnRoundPill ||
                widget is KioskNudgeCard,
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

  // Halber Bildschirm (E-682): die Karte reicht bis zum Standortknopf hinauf.
  for (final MainScreen screen in const <MainScreen>[
    MainScreen.mapCollect,
    MainScreen.mapDaily,
    MainScreen.mapHunt,
    MainScreen.mapNudge,
  ]) {
    testWidgets('${screen.name}: auf einem geteilten Bildschirm liegt der '
        'Standortknopf nicht auf der Karte', (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        screen,
        size: const Size(411, 430),
      );
      final Rect button = tester.getRect(find.byType(MapCompassButton));
      expect(bottomCardRects(tester).single.overlaps(button), isFalse);
      expect(tester.takeException(), isNull);
      await leaveMainScreen(tester, app);
    });
  }

  testWidgets(
    '„Rätsel öffnen“ ist auch bei dreifacher Schrift ohne Rollen da',
    (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapHunt,
        size: const Size(390, 844),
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

  for (final double scale in const <double>[1, 2, 3]) {
    testWidgets('die Blase am Tagesballon bleibt bei $scale unter Stadt und '
        'Coins, und kein Wort bricht', (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapDaily,
        size: const Size(320, 700),
        textScale: scale,
        textSize: scale == 1 ? TextSize.normal : TextSize.large,
      );
      final Finder said = find.textContaining('Jeden Morgen');
      expect(wordsBrokenApart(), isEmpty);
      expect(tester.getRect(said).top, greaterThan(cityPillBottom - 10));
      expect(tester.getRect(said).left, greaterThan(0));
      // Bei normaler Schrift berühren sie sich wie bisher.
      if (scale > 1) {
        expect(
          tester
              .getRect(said)
              .overlaps(tester.getRect(find.byType(MapCompassButton))),
          isFalse,
        );
      }
      await leaveMainScreen(tester, app);
    });

    testWidgets('„Standort wird gesucht“ liegt bei $scale nicht auf dem '
        'Kompass und nicht auf der Karte unten', (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.mapLocationSearching,
        size: const Size(320, 700),
        textScale: scale,
        textSize: scale == 1 ? TextSize.normal : TextSize.large,
      );
      final Rect pill = tester
          .getRect(find.textContaining('Standort wird'))
          .inflate(9);
      expect(
        pill.overlaps(tester.getRect(find.byType(MapCompassButton))),
        isFalse,
      );
      expect(pill.bottom, lessThan(bottomCardRects(tester).single.top));
      await leaveMainScreen(tester, app);
    });
  }
}
