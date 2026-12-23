import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';

/// Der Bildnachweis für alle Bilder, mit der Zurückhaltung für Rätsel (F1).
void main() {
  setUpAll(loadAppFonts);

  final PictureCredit credit = PictureCredit(
    title: 'Marienplatz mit Fischbrunnen',
    author: 'Erika Beispiel',
    licenseName: 'CC BY-SA 4.0',
    licenseUrl: Uri.parse('https://creativecommons.org/licenses/by-sa/4.0/'),
    sourceLabel: 'Quelle: Wikimedia Commons',
    sourceUrl: Uri.parse('https://commons.wikimedia.org/wiki/File:X.jpg'),
    changes: 'Ausschnitt',
  );

  final List<Uri> opened = <Uri>[];
  setUp(opened.clear);

  Future<void> pump(
    WidgetTester tester, {
    PictureCredit? shown,
    bool holdBack = false,
    bool opens = true,
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: Center(
              child: PictureCreditBadge(
                credit: shown ?? credit,
                holdsBackSource: holdBack,
                onOpenLink: (Uri address) async {
                  opened.add(address);
                  return opens;
                },
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(PictureCreditBadge));
    await tester.pumpAndSettle();
  }

  testWidgets('am Bild stehen Urheber und Lizenz, ohne ©', (tester) async {
    await pump(tester);
    expect(find.text('Erika Beispiel · CC BY-SA 4.0'), findsOneWidget);
    expect(find.textContaining('©'), findsNothing);
  });

  testWidgets('ein Tipp zeigt Titel, Änderungen, Quelle und Lizenz mit Link', (
    tester,
  ) async {
    await pump(tester);
    await openSheet(tester);
    expect(
      find.text('„Marienplatz mit Fischbrunnen“ von Erika Beispiel'),
      findsOneWidget,
    );
    expect(find.text('Ausschnitt'), findsOneWidget);
    await tester.tap(find.text('Quelle: Wikimedia Commons'));
    await tester.tap(find.text('Lizenz: CC BY-SA 4.0'));
    await tester.pumpAndSettle();
    expect(opened, <Uri?>[credit.sourceUrl, credit.licenseUrl]);
  });

  testWidgets('vor dem Lösen warnt ein Satz, und der Titel bleibt verdeckt', (
    tester,
  ) async {
    await pump(tester, holdBack: true);
    await openSheet(tester);
    expect(find.text('Die Quelle kann die Lösung verraten.'), findsOneWidget);
    expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('Urheber: Erika Beispiel'), findsOneWidget);
    expect(find.textContaining('Fischbrunnen'), findsNothing);
    expect(find.text('Quelle: Wikimedia Commons'), findsNothing);

    await tester.tap(find.text('Trotzdem zeigen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fischbrunnen'), findsOneWidget);
    expect(find.text('Quelle: Wikimedia Commons'), findsOneWidget);
    expect(find.text('Die Quelle kann die Lösung verraten.'), findsNothing);
  });

  testWidgets('fehlt der Urheber, wird keiner erfunden', (tester) async {
    await pump(
      tester,
      shown: PictureCredit(
        sourceLabel: 'Quelle: Wikimedia Commons',
        sourceUrl: credit.sourceUrl,
      ),
    );
    expect(find.text('Urheber unbekannt'), findsOneWidget);
    await openSheet(tester);
    expect(find.text('Urheber unbekannt'), findsNWidgets(2));
    expect(find.text('Lizenz nicht angegeben'), findsOneWidget);
  });

  testWidgets('N2: gemeinfrei ohne Urheber', (tester) async {
    await pump(
      tester,
      shown: const PictureCredit(title: 'Ansicht', licenseName: 'gemeinfrei'),
    );
    expect(find.text('Urheber unbekannt · gemeinfrei'), findsOneWidget);
    await openSheet(tester);
    expect(find.text('„Ansicht“, Urheber unbekannt'), findsOneWidget);
    expect(find.text('Lizenz: gemeinfrei'), findsOneWidget);
  });

  testWidgets('© steht nur ohne freie Lizenz, und nie ohne Urheber', (
    tester,
  ) async {
    await pump(tester, shown: const PictureCredit(author: 'Erika Beispiel'));
    expect(find.text('© Erika Beispiel'), findsOneWidget);
  });

  testWidgets('N4: geht kein Browser auf, steht die Adresse da', (
    tester,
  ) async {
    await pump(tester, opens: false);
    await openSheet(tester);
    await tester.tap(find.text('Quelle: Wikimedia Commons'));
    await tester.pumpAndSettle();
    expect(find.textContaining('${credit.sourceUrl}'), findsOneWidget);
  });

  testWidgets('auf Englisch steht nichts Deutsches', (tester) async {
    await pump(tester, holdBack: true, language: AppLanguage.en);
    await openSheet(tester);
    expect(find.text('The source may give the answer away.'), findsOneWidget);
    expect(find.text('Licence: CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('Show it anyway'), findsOneWidget);
  });

  testWidgets('hell und dunkel, 320 breit, Schrift 3.0: lesbar und tippbar', (
    tester,
  ) async {
    for (final ThemeData theme in <ThemeData>[
      FactTheme.light(),
      FactTheme.dark(),
    ]) {
      for (final double scale in <double>[1, 3]) {
        await pump(
          tester,
          holdBack: true,
          theme: theme,
          size: const Size(320, 568),
          textScale: scale,
        );
        await openSheet(tester);
        expect(tester.takeException(), isNull);
        await expectMeetsGuidelines(tester);
      }
    }
  });
}
