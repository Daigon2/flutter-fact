import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/profile/domain/imprint_details.dart';
import 'package:fact_app/features/profile/presentation/pages/imprint_page.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';

/// Das Impressum in der App (P83), nach dem Entwurf
/// `docs/legal/impressum.de.md`.
void main() {
  setUpAll(loadAppFonts);

  late int closed;

  Future<void> pumpImprint(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size screen = const Size(390, 844),
    double textScale = 1,
  }) async {
    closed = 0;
    tester.view
      ..physicalSize = screen * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: ImprintPage(onClose: () => closed++),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder textContaining(String part) => find.byWidgetPredicate(
    (Widget widget) =>
        (widget is Text && (widget.data ?? '').contains(part)) ||
        (widget is SelectableText && (widget.data ?? '').contains(part)),
  );

  testWidgets('nennt Betreiber, Anschrift, Kontakt und Kartendaten', (
    WidgetTester tester,
  ) async {
    await pumpImprint(tester);

    expect(find.text('Impressum'), findsOneWidget);
    expect(find.text('Angaben gemäß § 5 DDG'), findsOneWidget);
    expect(textContaining(imprintOperatorName), findsNWidgets(2));
    // Ohne echte Anschrift darf die App nicht in den Store (E-250).
    expect(imprintAddressIsPlaceholder, isFalse);
    expect(textContaining(imprintPostalAddress), findsNWidgets(2));
    expect(find.text('Kontakt'), findsOneWidget);
    expect(textContaining('support@fact-guide.com'), findsOneWidget);
    expect(
      find.text('Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV'),
      findsOneWidget,
    );
    expect(textContaining('© OpenStreetMap-Mitwirkende'), findsOneWidget);
    expect(textContaining('OpenFreeMap'), findsOneWidget);
  });

  testWidgets('auf Englisch steht es auf Englisch', (
    WidgetTester tester,
  ) async {
    await pumpImprint(tester, language: AppLanguage.en);

    expect(find.text('Legal notice'), findsOneWidget);
    expect(find.text('Contact'), findsOneWidget);
    expect(textContaining('Email: $supportEmailAddress'), findsOneWidget);
    expect(textContaining('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('Kontakt'), findsNothing);
    // Straße und Ort bleiben, das Land heißt englisch (P121, E-561).
    expect(textContaining('81539 München\nGermany'), findsNWidgets(2));
    expect(textContaining('Deutschland'), findsNothing);
  });

  testWidgets('der Knopf oben führt zurück', (WidgetTester tester) async {
    await pumpImprint(tester);

    await tester.tap(find.bySemanticsLabel('‹ Profil'));
    await tester.pump();

    expect(closed, 1);
  });

  testWidgets('die Überschrift ist für einen Screenreader eine Überschrift', (
    WidgetTester tester,
  ) async {
    await pumpImprint(tester);

    expect(
      tester.getSemantics(find.text('Impressum')),
      isSemantics(isHeader: true),
    );
  });

  testWidgets('erfüllt die Prüfungen für Barrierefreiheit', (
    WidgetTester tester,
  ) async {
    await pumpImprint(tester);

    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('passt bei 320 px und doppelter Schrift (${language.code})', (
      WidgetTester tester,
    ) async {
      await pumpImprint(
        tester,
        language: language,
        screen: const Size(320, 568),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        textContaining('OpenFreeMap'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
