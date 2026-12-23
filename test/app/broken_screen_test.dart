import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/broken_screen.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/accessibility.dart';
import '../support/app_fonts.dart';

/// Die Ersatzseite für einen Bildschirm, der beim Bauen scheitert (P131d).
void main() {
  setUpAll(loadAppFonts);

  const String deTitle = 'Hier ist etwas schiefgegangen';
  const String note = 'Dieser Teil lässt sich gerade nicht anzeigen.';

  /// Der Testrahmen prüft am Ende jedes Tests, ob [ErrorWidget.builder]
  /// unverändert ist, also im Rumpf zurück und nicht in `addTearDown`.
  Future<void> withBrokenScreen(Future<void> Function() body) async {
    final ErrorWidgetBuilder before = ErrorWidget.builder;
    installBrokenScreen(debugBuild: false);
    try {
      await body();
    } finally {
      ErrorWidget.builder = before;
    }
  }

  Widget host(
    Widget child, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    double textScale = 1,
  }) => ProviderScope(
    overrides: [
      languagePreferenceStoreProvider.overrideWithValue(
        InMemoryLanguagePreferenceStore(language),
      ),
    ],
    child: MaterialApp(
      theme: theme ?? FactTheme.light(),
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: textScale,
        maxScaleFactor: textScale,
        child: child,
      ),
    ),
  );

  test('in der Entwicklung bleibt Flutters rote Fläche', () {
    final ErrorWidgetBuilder before = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = before);

    installBrokenScreen(debugBuild: true);
    expect(ErrorWidget.builder, same(before));

    installBrokenScreen(debugBuild: false);
    expect(ErrorWidget.builder, same(brokenScreenBuilder));
  });

  for (final (AppLanguage language, String title, String button)
      in <(AppLanguage, String, String)>[
        (AppLanguage.de, deTitle, 'Zur Karte'),
        (AppLanguage.en, 'Something went wrong here', 'To the map'),
      ]) {
    testWidgets('ganze Seite, ohne technische Meldung (${language.code})', (
      tester,
    ) async {
      await withBrokenScreen(() async {
        await tester.pumpWidget(host(const _Broken(), language: language));

        // Gemeldet wird der Fehler weiter, nur der Nutzer liest ihn nicht.
        expect(tester.takeException(), isA<StateError>());
        expect(find.text(title), findsOneWidget);
        expect(find.text(button), findsOneWidget);
        expect(find.textContaining('geheim'), findsNothing);
        expect(find.byType(ErrorWidget), findsNothing);
      });
    });
  }

  testWidgets('in einer Liste nur eine Zeile, der Rest bleibt stehen', (
    tester,
  ) async {
    await withBrokenScreen(() async {
      await tester.pumpWidget(
        host(
          Material(
            child: ListView(
              children: const <Widget>[
                Text('davor'),
                _Broken(),
                Text('danach'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isA<StateError>());

      expect(find.text('davor'), findsOneWidget);
      expect(find.text('danach'), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      expect(find.text(deTitle), findsNothing);
    });
  });

  testWidgets('wo kein Satz hinpasst, bleibt die Stelle leer', (tester) async {
    await withBrokenScreen(() async {
      await tester.pumpWidget(
        host(
          const Center(
            child: SizedBox(width: 24, height: 24, child: _Broken()),
          ),
        ),
      );
      expect(tester.takeException(), isA<StateError>());
      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);
    });
  });

  testWidgets('ohne Theme, Leserichtung und Container', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('en');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tester.pumpWidget(const BrokenScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('Something went wrong here'), findsOneWidget);
    // Ohne App gibt es keine Karte, zu der man könnte.
    expect(find.byKey(BrokenScreen.toMapKey), findsNothing);
    expect(find.textContaining('open it again'), findsOneWidget);
  });

  testWidgets('320 breit, Schrift 3.0, dunkel: lesbar und bedienbar', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final SemanticsHandle semantics = tester.ensureSemantics();
    for (final ThemeData theme in <ThemeData>[
      FactTheme.light(),
      FactTheme.dark(),
    ]) {
      await tester.pumpWidget(
        host(const BrokenScreen(), theme: theme, textScale: 3),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(BrokenScreen.toMapKey));
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester);
    }
    semantics.dispose();
  });

  testWidgets('„Zur Karte“ führt aus einem kaputten Reiter heraus, und der '
      'Reiter baut sich danach neu', (tester) async {
    bool broken = true;
    await withBrokenScreen(() async {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
            firstLaunchStoreProvider.overrideWithValue(
              InMemoryFirstLaunchStore(hasLaunched: true),
            ),
            tutorialStoreProvider.overrideWithValue(
              InMemoryTutorialStore(hasSeenTutorial: true),
            ),
            allFactsProvider.overrideWith((ref) async => const <Fact>[]),
            earnedMedalCountProvider.overrideWith(
              (ref) => broken ? throw StateError('geheim') : 0,
            ),
          ],
          child: const FactApp(),
        ),
      );
      await tester.pumpAndSettle();

      Finder tab(String text) => find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text(text),
      );
      await tester.tap(tab('Reisebuch'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNotNull);
      expect(find.text(deTitle), findsOneWidget);
      // Die Reiter bleiben: kaputt ist nur diese Seite.
      expect(tab('Profil'), findsOneWidget);

      broken = false;
      await tester.tap(find.byKey(BrokenScreen.toMapKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.text(deTitle), findsNothing);

      await tester.tap(tab('Reisebuch'));
      await tester.pumpAndSettle();
      expect(find.byType(CollectionPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Broken extends StatelessWidget {
  const _Broken();

  @override
  Widget build(BuildContext context) => throw StateError('geheim');
}
