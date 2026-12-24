import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_credit.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_circle.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';
import '../tours/tour_map_harness.dart';

/// Der Kartennachweis (E-612, P121, E-754): er muss immer zu lesen und
/// anzutippen sein, und er darf auf nichts liegen und unter nichts.
void main() {
  setUpAll(loadAppFonts);

  const List<(Size, double, TextSize)> sizes = <(Size, double, TextSize)>[
    (Size(390, 844), 1, TextSize.normal),
    (Size(390, 700), 1, TextSize.normal),
    (Size(320, 700), 1, TextSize.normal),
    (Size(320, 700), 1.3, TextSize.normal),
    (Size(320, 700), 2, TextSize.large),
    (Size(390, 700), 2, TextSize.large),
    (Size(320, 700), 3, TextSize.large),
    (Size(390, 700), 3, TextSize.large),
    (Size(320, 568), 1, TextSize.normal),
    (Size(320, 568), 3, TextSize.large),
    // Geteilter Bildschirm.
    (Size(411, 430), 1, TextSize.normal),
  ];
  final MapDailyInvite daily = MapDailyInvite(
    headline: 'T',
    day: DateTime.utc(2026, 12, 24),
  );

  for (final MainScreen screen in MainScreen.values.where(
    (MainScreen screen) => screen.isMap,
  )) {
    for (final (Size size, double scale, TextSize textSize) in sizes) {
      for (final WayRouteKind? way in <WayRouteKind?>[
        null,
        WayRouteKind.onFoot,
      ]) {
        testWidgets('${screen.name}: der Nachweis liegt frei bei '
            '${size.width.round()} mal ${size.height.round()} und $scale '
            '${textSize.name}${way == null ? '' : ', mit Fußweg'}', (
          WidgetTester tester,
        ) async {
          final ProviderContainer app = await showMainScreen(
            tester,
            screen,
            size: size,
            textScale: scale,
            textSize: textSize,
            language: AppLanguage.en,
            dailyInvite: (_) => daily,
            wayRoute: way == null ? null : WayRoute(way),
          );
          expect(
            find.textContaining(MapAttribution.dataCredit).evaluate().length +
                find.byIcon(Icons.info_outline_rounded).evaluate().length,
            1,
          );
          _expectNothingOver(tester);
          await _expectFree(tester);
          if (way != null) {
            expect(find.textContaining('openrouteservice'), findsOneWidget);
          }
          await leaveMainScreen(tester, app);
        });
      }
    }
  }

  testWidgets('über einer Karte 4 darüber, neben der Pille unten', (
    WidgetTester tester,
  ) async {
    for (final MainScreen screen in <MainScreen>[
      MainScreen.mapShowWay,
      MainScreen.mapNudge,
      MainScreen.mapHunt,
      MainScreen.mapTour,
      MainScreen.mapRound,
      MainScreen.mapLocationSearching,
      MainScreen.mapLocationQuestion,
    ]) {
      final ProviderContainer app = await showMainScreen(tester, screen);
      expect(
        bottomCardRects(tester).single.top - tester.getRect(_visible).bottom,
        moreOrLessEquals(MapCredit.gap, epsilon: 0.01),
        reason: screen.name,
      );
      await leaveMainScreen(tester, app);
    }
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapNextPill,
      wayRoute: const WayRoute(WayRouteKind.onFoot),
    );
    final Rect pill = bottomCardRects(tester).single;
    final double bar = tester.getRect(find.byType(FloatingTabBar)).top;
    final Rect long = tester.getRect(_visible);
    expect(long.top, lessThan(pill.bottom));
    expect(long.right, lessThanOrEqualTo(pill.left - MapCredit.sideGap));
    expect(bar - long.bottom, MapCredit.gap);
    // Und als „i“ springt er nicht.
    await tester.pump(MapAttribution.readingTime);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(_visible).bottom, long.bottom);
    await leaveMainScreen(tester, app);
  });

  testWidgets('rückt in 200 ms über die Karte und zurück', (
    WidgetTester tester,
  ) async {
    final TourMapHarness phone = TourMapHarness();
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    double foot() => tester.getRect(_visible).bottom;
    final double low = foot();
    expect(low, 844 - 83 - MapCredit.gap);
    await tester.tap(find.byType(FactNextPill));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final double half = foot();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(half, allOf(lessThan(low), greaterThan(foot())));
    expect(
      tester.getRect(find.byType(FactTeaserCard)).top - foot(),
      moreOrLessEquals(MapCredit.gap, epsilon: 0.5),
    );
    await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(foot(), low);
  });

  testWidgets('mit reduzierter Bewegung sofort', (WidgetTester tester) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapNextPill,
    );
    await tester.tap(find.byType(FactNextPill));
    for (int frame = 0; frame < 4; frame++) {
      await tester.pump();
    }
    expect(
      tester.getRect(find.byType(FactTeaserCard)).top -
          tester.getRect(_visible).bottom,
      moreOrLessEquals(MapCredit.gap, epsilon: 0.01),
    );
    await leaveMainScreen(tester, app);
  });
}

/// Was vom Nachweis zu sehen ist.
final Finder _visible = find.descendant(
  of: find.byType(MapAttribution),
  matching: find.byType(DecoratedBox),
);

/// Erst das „i“, dann der Text, den ein Tipp darauf aufklappt.
Future<void> _expectFree(WidgetTester tester) async {
  final Finder info = find.descendant(
    of: find.byType(MapAttribution),
    matching: find.byType(Icon),
  );
  await tester.pump(MapAttribution.readingTime);
  await tester.pump();
  // Jetzt ist auch Platz für die Blase des Tageskreises.
  await tester.pump(mapDailyBubbleDelay);
  await tester.pump(const Duration(milliseconds: 300));
  _expectNothingOver(tester);
  await tester.tap(info);
  for (int frame = 0; frame < 3; frame++) {
    await tester.pump();
  }
  expect(info, findsNothing);
  _expectNothingOver(tester);
}

void _expectNothingOver(WidgetTester tester) {
  final Rect attribution = tester.getRect(_visible);
  expect(attribution.top, greaterThanOrEqualTo(24), reason: 'unter der Uhr');
  expect(
    attribution.bottom,
    lessThanOrEqualTo(tester.getRect(find.byType(FloatingTabBar)).top),
  );

  final List<Control> controls = controlsOnScreen(tester);
  final Control itself = controls.singleWhere(
    (Control control) =>
        control.name.contains('OpenMapTiles') ||
        control.name == 'Show map sources' ||
        control.name == 'Kartenquellen anzeigen',
  );
  expect(isHitInTheMiddle(tester, itself), isTrue, reason: 'nicht zu treffen');
  // Figur, Ballons und der Stift hängen an ihrem Ort in der Karte und laufen
  // unter allem durch, was fest steht. Fünf Sekunden darf der Text darüber
  // stehen, das „i“ nicht.
  final bool isInfo = find
      .byIcon(Icons.info_outline_rounded)
      .evaluate()
      .isNotEmpty;
  bool isOnTheMap(Control control) =>
      control.name.startsWith('Story: ') ||
      control.name == 'Make your avatar cheer' ||
      control.name == 'Write a story about the middle of the map';
  expect(<Control>[
    for (final Control control in controls)
      if (control != itself &&
          control.rect.overlaps(attribution) &&
          (isInfo || !isOnTheMap(control)))
        control,
  ], isEmpty);

  // Auch auf und unter nichts, was kein Knopf ist.
  final Rect circle = tester
      .widgetList(find.byKey(MapDailyCircle.circleKey))
      .fold(
        Rect.zero,
        (_, _) => tester
            .getRect(find.byKey(MapDailyCircle.circleKey))
            .inflate(MapDailyCircle.outline),
      );
  for (final (String name, Rect rect) in <(String, Rect)>[
    for (final Rect card in bottomCardRects(tester)) ('Karte', card),
    ('Tageskreis', circle),
    for (final Element bubble
        in find.byKey(MapDailyCircle.bubbleKey).evaluate())
      ('Blase', tester.getRect(find.byElementPredicate((it) => it == bubble))),
    for (final Element status in find.byType(GpsStatusPill).evaluate())
      (
        'Standort',
        tester.getRect(find.byElementPredicate((it) => it == status)),
      ),
  ]) {
    expect(
      rect.overlaps(attribution),
      isFalse,
      reason: '$name $rect und Nachweis $attribution',
    );
  }
}
