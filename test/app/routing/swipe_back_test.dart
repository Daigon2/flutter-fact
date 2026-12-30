import 'dart:async';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/sheet_transition_page.dart';
import 'package:fact_app/app/routing/swipe_back.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/profile/presentation/pages/imprint_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// P169: Zurück geht überall auch per Wischen vom linken Rand (E-1024).
void main() {
  const Key pageKey = Key('page');
  const Size screen = Size(390, 844);
  final TargetPlatformVariant ios = TargetPlatformVariant.only(
    TargetPlatform.iOS,
  );
  final TargetPlatformVariant android = TargetPlatformVariant.only(
    TargetPlatform.android,
  );

  /// Eine kleine App mit [page] über „unten“. Ohne [entrance] eine
  /// [NormalPage], sonst die Seite, die von unten kommt.
  Future<GoRouter> open(
    WidgetTester tester, {
    SheetEntrance? entrance,
    Widget page = const SizedBox.expand(key: pageKey),
    bool reducesMotion = false,
    TextDirection direction = TextDirection.ltr,
    bool settles = true,
  }) async {
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('unten')),
          routes: <RouteBase>[
            GoRoute(
              path: 'page',
              pageBuilder: (BuildContext context, GoRouterState state) =>
                  entrance == null
                  ? NormalPage(
                      key: state.pageKey,
                      isStill: MediaQuery.disableAnimationsOf(context),
                      child: page,
                    )
                  : sheetTransitionPage(
                      context: context,
                      state: state,
                      entrance: entrance,
                      child: page,
                    ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: FactTheme.light(),
        routerConfig: router,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reducesMotion),
          child: Directionality(textDirection: direction, child: child!),
        ),
      ),
    );
    unawaited(router.push<void>('/page'));
    if (settles) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
    return router;
  }

  Future<void> swipe(WidgetTester tester) async {
    await tester.flingFrom(const Offset(5, 400), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'das Impressum lässt sich auf iOS vom linken Rand zurückwischen',
    (tester) async {
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('unten')),
            routes: <RouteBase>[
              GoRouteData.$route(
                path: 'imprint',
                factory: (_) => const ImprintRoute(),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(),
            ),
          ],
          child: MaterialApp.router(
            theme: FactTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      unawaited(router.push<void>('/imprint'));
      await tester.pumpAndSettle();
      expect(find.byType(ImprintPage), findsOneWidget);

      await tester.flingFrom(const Offset(5, 400), const Offset(500, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.byType(ImprintPage), findsNothing);
    },
    variant: ios,
  );

  group('normale Seite', () {
    testWidgets('läuft auf iOS mit dem Finger mit', (tester) async {
      await open(tester);
      final TestGesture finger = await tester.startGesture(
        const Offset(5, 400),
      );
      await finger.moveBy(const Offset(40, 0));
      await finger.moveBy(const Offset(100, 0));
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(pageKey)).dx, greaterThan(50));
      expect(find.text('unten'), findsOneWidget);
      await finger.up();
      await tester.pumpAndSettle();
    }, variant: ios);

    testWidgets('hat einen eigenen Hintergrund', (tester) async {
      await open(tester);

      final Material background = tester.widget<Material>(
        find
            .ancestor(of: find.byKey(pageKey), matching: find.byType(Material))
            .first,
      );
      expect(background.type, MaterialType.canvas);
      expect(background.color, FactTheme.light().scaffoldBackgroundColor);
    });

    testWidgets('Android: die Zurück-Geste des Systems schließt', (
      tester,
    ) async {
      await open(tester);
      await swipe(tester);
      expect(find.byKey(pageKey), findsOneWidget, reason: 'kein eigener Rand');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(pageKey), findsNothing);
    }, variant: android);

    testWidgets('Bewegung reduzieren: sofort da, sofort weg', (tester) async {
      final GoRouter router = await open(
        tester,
        reducesMotion: true,
        settles: false,
      );
      expect(tester.getRect(find.byKey(pageKey)), Offset.zero & screen);
      expect(tester.hasRunningAnimations, isFalse);

      router.pop();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(pageKey), findsNothing);
    });

    testWidgets('Bewegung reduzieren: Wischen schließt trotzdem', (
      tester,
    ) async {
      await open(tester, reducesMotion: true);
      await swipe(tester);

      expect(find.byKey(pageKey), findsNothing);
    }, variant: ios);
  });

  for (final SheetEntrance? entrance in <SheetEntrance?>[
    null,
    ...SheetEntrance.values,
  ]) {
    final String name = entrance?.name ?? 'normal';

    testWidgets('$name: wer gerade nicht gehen darf, bleibt und erfährt es', (
      tester,
    ) async {
      int asked = 0;
      await open(
        tester,
        entrance: entrance,
        page: PopScope<Object?>(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, _) {
            if (!didPop) {
              asked++;
            }
          },
          child: const SizedBox.expand(key: pageKey),
        ),
      );
      await swipe(tester);

      expect(find.byKey(pageKey), findsOneWidget);
      expect(asked, 1);
    }, variant: ios);
  }

  for (final SheetEntrance entrance in SheetEntrance.values) {
    testWidgets('${entrance.name}: Wischen vom Rand schließt', (tester) async {
      await open(tester, entrance: entrance);
      await swipe(tester);

      expect(find.byKey(pageKey), findsNothing);
      expect(find.text('unten'), findsOneWidget);
    }, variant: ios);
  }

  group('Streifen', () {
    testWidgets('langsam weit genug schließt, kurz nicht', (tester) async {
      await open(tester, entrance: SheetEntrance.fact);
      await tester.timedDragFrom(
        const Offset(5, 400),
        const Offset(60, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(pageKey), findsOneWidget);

      await tester.timedDragFrom(
        const Offset(5, 400),
        const Offset(200, 0),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(pageKey), findsNothing);
    }, variant: ios);

    testWidgets('neben dem Rand passiert nichts', (tester) async {
      await open(tester, entrance: SheetEntrance.fact);
      await tester.flingFrom(const Offset(60, 400), const Offset(250, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.byKey(pageKey), findsOneWidget);
    }, variant: ios);

    testWidgets('bei Schrift von rechts liegt er rechts', (tester) async {
      await open(
        tester,
        entrance: SheetEntrance.fact,
        direction: TextDirection.rtl,
      );
      await swipe(tester);
      expect(find.byKey(pageKey), findsOneWidget);

      await tester.flingFrom(
        const Offset(385, 400),
        const Offset(-200, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(pageKey), findsNothing);
    }, variant: ios);

    testWidgets('Tippen und senkrechtes Rollen kommen am Rand an', (
      tester,
    ) async {
      int taps = 0;
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await open(
        tester,
        entrance: SheetEntrance.fact,
        page: ListView(
          controller: scroll,
          children: <Widget>[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(key: pageKey, height: 2000),
            ),
          ],
        ),
      );
      await tester.tapAt(const Offset(5, 400));
      await tester.dragFrom(const Offset(5, 400), const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(scroll.offset, greaterThan(100));
      expect(find.byKey(pageKey), findsOneWidget);
    }, variant: ios);
  });

  testWidgets('jede Seite im Routenbaum hat einen Übergang und ein Zurück', (
    tester,
  ) async {
    // Bewusst ohne: Hier liegt nichts darunter, wohin man zurückkönnte, und
    // beim Reiterwechsel und beim Start soll sich nichts bewegen.
    const Map<String, String> without = <String, String>{
      '/map': 'Wurzel eines Reiters',
      '/collection': 'Wurzel eines Reiters',
      '/challenges': 'Wurzel eines Reiters',
      '/profile': 'Wurzel eines Reiters',
      '/discover': 'leitet nur um',
      '/discover/:kind/:id': 'leitet nur um',
      '/splash': 'Startbildschirm',
    };
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext inner) {
            context = inner;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final GoRouter router = GoRouter(routes: $appRoutes);
    addTearDown(router.dispose);

    final Map<String, GoRoute> routes = <String, GoRoute>{};
    void collect(List<RouteBase> list, String above) {
      for (final RouteBase route in list) {
        if (route is GoRoute) {
          final String path = route.path.startsWith('/')
              ? route.path
              : '$above/${route.path}';
          routes[path] = route;
          collect(route.routes, path);
        } else {
          collect(route.routes, above);
        }
      }
    }

    collect($appRoutes, '');
    expect(routes.keys, containsAll(without.keys));

    final List<String> wrong = <String>[];
    routes.forEach((String path, GoRoute route) {
      final Map<String, String> parameters = <String, String>{
        for (final RegExpMatch name in RegExp(r':(\w+)').allMatches(path))
          name[1]!: '1',
      };
      final String location = path.replaceAll(RegExp(r':\w+'), '1');
      final Page<dynamic>? page = route.pageBuilder?.call(
        context,
        GoRouterState(
          router.configuration,
          uri: Uri.parse(location),
          matchedLocation: location,
          fullPath: path,
          pathParameters: parameters,
          pageKey: ValueKey<String>(path),
        ),
      );
      final bool swipes =
          page is NormalPage ||
          (page is CustomTransitionPage<void> &&
              page is! NoTransitionPage<void> &&
              page.child is SwipeBack);
      if (swipes == without.containsKey(path)) {
        wrong.add('$path: ${page.runtimeType}');
      }
    });

    expect(
      wrong,
      isEmpty,
      reason:
          'Neue Unterseiten brauchen `SwipeBackRoute` oder '
          '`sheetTransitionPage`, Ausnahmen stehen oben mit Grund.',
    );
  });
}
