import 'package:fact_app/app/puzzles/fact_puzzle_page.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/main_screens.dart';

/// P121, E-697: Android räumt die App aus dem Speicher, und beim Wiederkommen
/// steht die Seite da, die offen war.
void main() {
  late ProviderContainer container;

  String location() => container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  /// Öffnet [screen], räumt die App ab und startet sie neu, auf Wunsch als
  /// jemand anderes ([then]).
  Future<void> killAndReturn(
    WidgetTester tester,
    MainScreen screen, {
    MainScreen? then,
    Future<void> Function()? before,
  }) async {
    container = await showMainScreen(tester, screen);
    await before?.call();
    await tester.pump();
    final TestRestorationData data = await tester.getRestorationData();
    await leaveMainScreen(tester, container);
    container = await showMainScreen(tester, then ?? screen, restored: data);
  }

  testWidgets('die Geschichte', (WidgetTester tester) async {
    await killAndReturn(tester, MainScreen.story);
    expect(find.byType(FactPage), findsOneWidget);
    await leaveMainScreen(tester, container);
  });

  testWidgets('das Rätsel', (WidgetTester tester) async {
    await killAndReturn(tester, MainScreen.puzzle);
    expect(find.byType(FactPuzzlePage), findsOneWidget);
    await leaveMainScreen(tester, container);
  });

  testWidgets('der Kiosk, aber kein angefangener Kauf', (tester) async {
    await killAndReturn(tester, MainScreen.kioskBuy);
    expect(find.byType(KioskPage), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    await leaveMainScreen(tester, container);
  });

  testWidgets('die Buchseite, und Zurück führt wie vorher ins Verzeichnis', (
    WidgetTester tester,
  ) async {
    late int page;
    await killAndReturn(
      tester,
      MainScreen.bookReader,
      before: () async => page = tester
          .widget<LibraryReaderView>(find.byType(LibraryReaderView))
          .page
          .fact
          .id
          .value,
    );
    expect(
      tester
          .widget<LibraryReaderView>(find.byType(LibraryReaderView))
          .page
          .fact
          .id
          .value,
      page,
    );
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LibraryReaderView), findsNothing);
    expect(find.byType(CollectionPage), findsOneWidget);
    await leaveMainScreen(tester, container);
  });

  testWidgets('Deckel und Verzeichnis', (WidgetTester tester) async {
    await killAndReturn(tester, MainScreen.bookCover);
    expect(find.byType(LibraryCoverView), findsOneWidget);
    await leaveMainScreen(tester, container);
    await killAndReturn(tester, MainScreen.bookChapters);
    expect(find.byType(LibraryChaptersView), findsOneWidget);
    await leaveMainScreen(tester, container);
  });

  List<String> typed(WidgetTester tester) => <String>[
    for (final EditableText field in tester.widgetList<EditableText>(
      find.byType(EditableText),
    ))
      field.controller.text,
  ];

  testWidgets('die Registrierung ohne Passwort und ohne Häkchen', (
    WidgetTester tester,
  ) async {
    await killAndReturn(
      tester,
      MainScreen.signup,
      before: () async {
        await tester.enterText(find.byType(EditableText).at(0), 'anna_9');
        await tester.enterText(find.byType(EditableText).at(1), 'a@b.de');
        await tester.enterText(find.byType(EditableText).at(2), 'geheim1');
        for (final Key box in const <Key>[
          SignupPage.privacyConsentKey,
          SignupPage.ageConfirmationKey,
        ]) {
          await tester.ensureVisible(find.byKey(box));
          await tester.tap(find.byKey(box));
        }
        await tester.pump(const Duration(seconds: 2));
      },
    );
    expect(find.byType(SignupPage), findsOneWidget);
    expect(typed(tester).take(3), <String>['anna_9', 'a@b.de', '']);
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((Semantics box) => box.properties.checked ?? false),
      isEmpty,
    );
    // Der Name wird wieder geprüft, sonst fehlte sein Zeichen am Feld.
    await tester.pump(const Duration(seconds: 2));
    await leaveMainScreen(tester, container);
  });

  for (final MainScreen screen in const <MainScreen>[
    MainScreen.login,
    MainScreen.daily,
    MainScreen.creatorWrite,
    MainScreen.creatorPreview,
    MainScreen.myStory,
    MainScreen.imprint,
  ]) {
    testWidgets('nicht: ${screen.name}', (WidgetTester tester) async {
      await killAndReturn(tester, screen);
      expect(location(), anyOf('/map', '/splash'));
      await leaveMainScreen(tester, container);
    });
  }

  // Beim An- und Abmelden liest go_router seinen eigenen aufgehobenen Stand
  // noch einmal ein. Das ist kein Neustart.
  testWidgets('in der laufenden App bleibt jede Seite stehen, wenn sich die '
      'Anmeldung ändert', (WidgetTester tester) async {
    for (final (MainScreen screen, String path) in const <(MainScreen, String)>[
      (MainScreen.creatorWrite, '/creator'),
      (MainScreen.imprint, '/profile/imprint'),
      (MainScreen.login, '/login'),
    ]) {
      container = await showMainScreen(tester, screen);
      expect(location(), path);
      container.read(appRouterProvider).refresh();
      await tester.pump(const Duration(seconds: 1));
      expect(location(), path);
      await leaveMainScreen(tester, container);
    }
  });

  testWidgets('was unter einem Konto offen war, sieht ein Gast nicht', (
    WidgetTester tester,
  ) async {
    await killAndReturn(
      tester,
      MainScreen.bookReader,
      then: MainScreen.kioskGuest,
    );
    expect(location(), '/map');
    container.read(appRouterProvider).go('/collection');
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(CollectionPage), findsOneWidget);
    expect(find.byType(LibraryReaderView), findsNothing);
    expect(find.byType(LibraryChaptersView), findsNothing);
    expect(find.byType(LibraryCoverView), findsNothing);
    await leaveMainScreen(tester, container);
  });

  testWidgets('und umgekehrt', (WidgetTester tester) async {
    await killAndReturn(tester, MainScreen.kioskGuest, then: MainScreen.kiosk);
    expect(location(), '/map');
    await leaveMainScreen(tester, container);
  });
}
