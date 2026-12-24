import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/main_screens.dart';

/// Karten und Pillen unten auf der Karte sitzen knapp über der Tab-Leiste
/// (E-754). Gemessen in der echten App: Dort ist das untere Padding schon die
/// Höhe der Leiste, und die 70 Punkte des Prototyps kamen noch einmal dazu.
void main() {
  setUpAll(loadAppFonts);

  const List<MainScreen> screens = <MainScreen>[
    MainScreen.mapShowWay,
    MainScreen.mapNextPill,
    // Mit der Geschichte des Tages als Karte.
    MainScreen.mapLocationSearching,
    MainScreen.mapNudge,
    MainScreen.mapHunt,
    MainScreen.mapHuntHint,
    MainScreen.mapHuntDone,
    MainScreen.mapTour,
    MainScreen.mapRound,
    MainScreen.mapLocationQuestion,
  ];

  for (final MainScreen screen in screens) {
    for (final (Size size, double systemBottom, double scale)
        in const <(Size, double, double)>[
          (Size(390, 844), 0, 1),
          (Size(390, 844), 34, 1),
          (Size(320, 568), 0, 1),
          (Size(320, 568), 0, 3),
        ]) {
      testWidgets('${screen.name}: ${size.width.round()} mal '
          '${size.height.round()}, Systemrand ${systemBottom.round()}, '
          'Schrift $scale', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          screen,
          size: size,
          textScale: scale,
          textSize: scale == 1 ? TextSize.normal : TextSize.large,
          systemBottom: systemBottom,
        );
        final double gap =
            tester.getRect(find.byType(FloatingTabBar)).top -
            bottomCardRects(tester).single.bottom;
        expect(gap, moreOrLessEquals(mapCardGap, epsilon: 0.01));
        expect(gap, inInclusiveRange(10, 12));
        expect(tester.takeException(), isNull);
        await leaveMainScreen(tester, app);
      });
    }
  }
}
