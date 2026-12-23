import 'dart:async';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/sheet_transition_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  const Key pageKey = Key('page');
  const Size screen = Size(390, 844);

  Future<GlobalKey<NavigatorState>> open(
    WidgetTester tester,
    SheetEntrance entrance, {
    bool reducesMotion = false,
  }) async {
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    final GoRouter router = GoRouter(
      navigatorKey: navigator,
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => const Text('unten'),
          routes: <RouteBase>[
            GoRoute(
              path: 'sheet',
              pageBuilder: (BuildContext context, GoRouterState state) =>
                  sheetTransitionPage(
                    context: context,
                    state: state,
                    entrance: entrance,
                    child: const ColoredBox(
                      key: pageKey,
                      color: Color(0xFFFFFFFF),
                    ),
                  ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: screen, disableAnimations: reducesMotion),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    unawaited(router.push<void>('/sheet'));
    await tester.pump();
    await tester.pump();
    return navigator;
  }

  double topOf(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(pageKey)).dy;

  testWidgets('das Rätsel fährt in 320 ms von unten herein', (tester) async {
    await open(tester, SheetEntrance.puzzle);
    expect(topOf(tester), closeTo(1.05 * 844, 1));
    await tester.pump(const Duration(milliseconds: 160));
    // `ease` hat nach der halben Zeit rund 80 % des Wegs.
    expect(topOf(tester), closeTo(0.198 * 1.05 * 844, 4));
    await tester.pump(const Duration(milliseconds: 165));
    expect(topOf(tester), 0);
  });

  testWidgets('die Fakt-Seite fliegt in 550 ms hoch und wird dabei groß', (
    tester,
  ) async {
    await open(tester, SheetEntrance.fact);
    expect(topOf(tester), greaterThan(844));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getRect(find.byKey(pageKey)).width, lessThan(390));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getRect(find.byKey(pageKey)), Offset.zero & screen);
  });

  testWidgets('die Geschichte des Tages steigt 16 Pixel auf, in 340 ms', (
    tester,
  ) async {
    await open(tester, SheetEntrance.daily);
    expect(topOf(tester), closeTo(16 + 0.015 * 844, 0.5));
    await tester.pump(const Duration(milliseconds: 345));
    expect(tester.getRect(find.byKey(pageKey)), Offset.zero & screen);
  });

  for (final SheetEntrance entrance in SheetEntrance.values) {
    testWidgets('Bewegung reduzieren: ${entrance.name} ist sofort da', (
      tester,
    ) async {
      final GlobalKey<NavigatorState> navigator = await open(
        tester,
        entrance,
        reducesMotion: true,
      );
      expect(tester.getRect(find.byKey(pageKey)), Offset.zero & screen);
      expect(tester.hasRunningAnimations, isFalse);

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(pageKey), findsNothing);
    });

    testWidgets('${entrance.name}: schließen räumt die Seite weg', (
      tester,
    ) async {
      final GlobalKey<NavigatorState> navigator = await open(tester, entrance);
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(pageKey), findsNothing);
      expect(find.text('unten'), findsOneWidget);
    });
  }

  testWidgets('Fakt, Rätsel und Geschichte des Tages benutzen sie', (
    tester,
  ) async {
    final Map<String, Page<void>> pages = <String, Page<void>>{};
    final Map<String, GoRouteData> routes = <String, GoRouteData>{
      'fact': const FactRoute(factId: 1),
      'puzzle': const FactPuzzleRoute(factId: 1, puzzleId: 'a'),
      'hunt': const HuntPuzzleRoute(stopIndex: 0),
      'daily': const DailyRoute(),
    };
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) {
            routes.forEach((String name, GoRouteData route) {
              pages[name] = route.buildPage(context, state);
            });
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    int millisecondsOf(String name) =>
        (pages[name]! as CustomTransitionPage<void>)
            .transitionDuration
            .inMilliseconds;
    expect(millisecondsOf('fact'), 550);
    expect(millisecondsOf('puzzle'), 320);
    expect(millisecondsOf('hunt'), 320);
    expect(millisecondsOf('daily'), 340);
  });
}
