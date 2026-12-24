import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/features/discovery/presentation/map_credit.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/presentation/avatar/user_marker_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_fonts.dart';
import '../support/controls.dart';
import '../support/main_screen_findings.dart';
import '../support/main_screens.dart';

/// Die App auf Tablets und in geteilten Fenstern (P143).
void main() {
  setUpAll(loadAppFonts);

  String named(Size size) => '${size.width.round()} mal ${size.height.round()}';

  for (final (Size size, double scale) in const <(Size, double)>[
    (Size(600, 960), 1),
    (Size(800, 1280), 1),
    (Size(1280, 800), 1),
    (Size(1366, 1024), 1),
    (Size(507, 1024), 1),
    (Size(400, 800), 1),
    // Die Schrift des Systems und „Groß“ kommen zur Tabletschrift dazu.
    (Size(960, 600), 2),
  ]) {
    group('${named(size)}, Schrift ${(scale * 100).round()} %: alles ist zu '
        'lesen und zu treffen:', () {
      for (final MainScreen screen in MainScreen.values) {
        testWidgets(screen.name, (WidgetTester tester) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: size,
            textScale: scale,
            textSize: scale == 1 ? TextSize.normal : TextSize.large,
          );
          final MainScreenFindings found = MainScreenFindings(screen);
          await scrollThroughEverything(tester, () => found.look(tester));
          expect(found.problems, isEmpty);
          await leaveMainScreen(tester, app);
        });
      }
    });
  }

  testWidgets('kurze Meldungen unten sind auch in der App schmal (E-849)', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.profile,
      size: const Size(800, 1280),
    );
    ScaffoldMessenger.of(
      tester.element(find.byType(ProfilePage)),
    ).showSnackBar(const SnackBar(content: Text('Gemerkt')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final Finder notice = find.descendant(
      of: find.byType(SnackBar),
      matching: find.byType(Material),
    );
    expect(tester.getSize(notice.first).width, 520);
    await tester.pump(const Duration(seconds: 5));
    await leaveMainScreen(tester, app);
  });

  group('auf der Karte', () {
    const List<MainScreen> withCard = <MainScreen>[
      MainScreen.mapCollect,
      MainScreen.mapShowWay,
      MainScreen.mapNudge,
      MainScreen.mapHunt,
      MainScreen.mapHuntHint,
      MainScreen.mapHuntDone,
      MainScreen.mapTour,
      MainScreen.mapRound,
    ];
    for (final MainScreen screen in withCard) {
      for (final Size size in const <Size>[
        Size(800, 1280),
        Size(1280, 800),
        Size(1366, 1024),
      ]) {
        testWidgets('${screen.name}, ${named(size)}: Die Karte unten lässt '
            'Figur, Leiste und Nachweis frei', (WidgetTester tester) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: size,
          );
          await tester.pump(const Duration(seconds: 6));
          await tester.pump(const Duration(seconds: 1));
          final Rect card = bottomCardRects(tester).single;
          expect(card.width, lessThanOrEqualTo(mapCardMaxWidth));
          expect(
            card.overlaps(
              tester.getRect(find.byKey(UserMarkerOverlay.markerKey)),
            ),
            isFalse,
          );
          expect(
            card.overlaps(tester.getRect(find.byType(FloatingTabBar))),
            isFalse,
          );
          final Rect credit = tester.getRect(
            find.descendant(
              of: find.byType(MapCredit),
              matching: find.byType(MapAttribution),
            ),
          );
          expect(credit.overlaps(card), isFalse, reason: '$credit auf $card');
          await leaveMainScreen(tester, app);
        });
      }
    }
  });

  group('Drehen mittendrin:', () {
    Future<void> turn(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }

    for (final MainScreen screen in MainScreen.values) {
      testWidgets('${screen.name} hin und zurück', (tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          screen,
          size: const Size(1280, 800),
        );
        await turn(tester, const Size(800, 1280));
        await turn(tester, const Size(1280, 800));
        // Und ein zweites Fenster daneben.
        await turn(tester, const Size(507, 800));
        await leaveMainScreen(tester, app);
      });
    }

    testWidgets('eine Geschichte bleibt, wo man war', (tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.story,
        size: const Size(960, 600),
      );
      final Finder list = find
          .descendant(
            of: find.byType(PageColumn).hitTestable(),
            matching: find.byType(Scrollable),
          )
          .first;
      final ScrollPosition before = tester
          .state<ScrollableState>(list)
          .position;
      before.jumpTo(90);
      await tester.pump();
      await turn(tester, const Size(600, 960));
      final ScrollPosition after = tester.state<ScrollableState>(list).position;
      expect(after.pixels, before.maxScrollExtent < 90 ? isPositive : 90);
      await leaveMainScreen(tester, app);
    });

    testWidgets('eine angetippte Antwort im Rätsel bleibt', (tester) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.puzzle,
        size: const Size(800, 1280),
      );
      bool canAnswer() => !controlsOnScreen(tester)
          .singleWhere((Control control) => control.name == 'Antworten')
          .isDisabled;
      expect(canAnswer(), isFalse);
      await tester.tap(find.text('Der Südturm'));
      await tester.pump();
      expect(canAnswer(), isTrue);
      await turn(tester, const Size(1280, 800));
      expect(canAnswer(), isTrue);
      await leaveMainScreen(tester, app);
    });
  });
}
