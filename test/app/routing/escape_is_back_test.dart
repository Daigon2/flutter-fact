import 'dart:async';

import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/escape_is_back.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:fact_app/features/settings/presentation/widgets/audio_activation_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';
import '../../support/main_screens.dart';

/// J339: Esc ist die Zurück-Geste.
void main() {
  setUpAll(loadAppFonts);

  Future<void> settle(WidgetTester tester) async {
    for (int frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> escape(WidgetTester tester) async {
    expect(
      await tester.sendKeyEvent(LogicalKeyboardKey.escape),
      isTrue,
      reason: 'Sonst machte Android selbst ein Zurück daraus.',
    );
    await settle(tester);
  }

  group('in der App', () {
    final List<String> calls = <String>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            calls.add(call.method);
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    String pathOf(ProviderContainer app) =>
        app.read(appRouterProvider).state.uri.path;

    for (final MainScreen screen in <MainScreen>[
      MainScreen.story,
      MainScreen.imprint,
    ]) {
      testWidgets('$screen geht zu', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(tester, screen);
        final String before = pathOf(app);
        await escape(tester);
        expect(before, startsWith('${pathOf(app)}/'));
        await leaveMainScreen(tester, app);
      });
    }

    for (final MainScreen screen in <MainScreen>[
      MainScreen.mapDaily,
      MainScreen.travelBook,
      MainScreen.huntSetup,
      MainScreen.profile,
      MainScreen.splash,
    ]) {
      testWidgets('$screen bleibt stehen', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(tester, screen);
        final String before = pathOf(app);
        await escape(tester);
        expect(pathOf(app), before);
        expect(calls, isNot(contains('SystemNavigator.pop')));
        await leaveMainScreen(tester, app);
      });
    }

    testWidgets('Im Reisebuch eine Stufe nach der anderen, nie zur Karte', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.bookReader,
      );
      expect(find.byType(LibraryReaderView), findsOneWidget);
      await escape(tester);
      expect(find.byType(LibraryReaderView), findsNothing);
      expect(find.byType(LibraryChaptersView), findsOneWidget);
      await escape(tester);
      expect(find.byType(LibraryCoverView), findsOneWidget);
      await escape(tester);
      expect(find.byType(LibraryBookSpine), findsWidgets);
      await escape(tester);
      expect(find.byType(LibraryBookSpine), findsWidgets);
      expect(pathOf(app), '/collection');
      await leaveMainScreen(tester, app);
    });

    testWidgets('Ein Blatt oder Dialog geht allein zu', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.kiosk,
      );
      final BuildContext page = tester.element(find.byType(KioskPage));
      unawaited(showLevelPathSheet(page));
      await settle(tester);
      expect(find.byType(LevelPathSheet), findsOneWidget);
      await escape(tester);
      expect(find.byType(LevelPathSheet), findsNothing);
      expect(find.byType(KioskPage), findsOneWidget);

      unawaited(showAudioActivationDialog(page));
      await settle(tester);
      expect(find.byType(AudioActivationDialog), findsOneWidget);
      await escape(tester);
      expect(find.byType(AudioActivationDialog), findsNothing);
      expect(find.byType(KioskPage), findsOneWidget);
      await leaveMainScreen(tester, app);
    });

    testWidgets('Ein Schritt zurück, aber nicht aus dem Textfeld', (
      WidgetTester tester,
    ) async {
      final ProviderContainer app = await showMainScreen(
        tester,
        MainScreen.creatorTitle,
      );
      await tester.tap(find.byKey(CreatorName.titleKey));
      await settle(tester);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await escape(tester);
      expect(find.byKey(CreatorName.titleKey), findsOneWidget);

      FocusManager.instance.primaryFocus!.unfocus();
      await settle(tester);
      await escape(tester);
      expect(find.byKey(CreatorName.titleKey), findsNothing);
      expect(find.byKey(CreatorWrite.bodyKey), findsOneWidget);
      await leaveMainScreen(tester, app);
    });
  });

  testWidgets('Die Rückfrage kommt wie bei der Geste, gedrückt halten zählt '
      'einmal', (WidgetTester tester) async {
    int questions = 0;
    final GoRouter router = GoRouter(
      initialLocation: '/a/b/c',
      routes: <RouteBase>[
        GoRoute(
          path: '/a',
          builder: (_, _) => const Text('A'),
          routes: <RouteBase>[
            GoRoute(
              path: 'b',
              builder: (_, _) => PopScope<Object?>(
                canPop: false,
                onPopInvokedWithResult: (_, _) => questions++,
                child: const Text('B'),
              ),
              routes: <RouteBase>[
                GoRoute(path: 'c', builder: (_, _) => const Text('C')),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        builder: (_, Widget? child) =>
            EscapeIsBack(router: router, child: child!),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    expect(questions, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(questions, 1);
    expect(find.text('B'), findsOneWidget);
  });
}
