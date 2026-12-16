import 'package:fact_app/app/localization/app_language.dart';
import 'package:fact_app/app/localization/language_preference_store.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/app/theme/fact_theme.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_header_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';

/// Die Kopfkarte, `02_Frontend/app/screen-wallet.jsx:806-902`.
void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpCard(
    WidgetTester tester, {
    int collectedCount = 7,
    int cityCount = 2,
    int trophiesEarned = 0,
    int? rank,
    VoidCallback? onRankTap,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: LibraryHeaderCard(
              collectedCount: collectedCount,
              cityCount: cityCount,
              trophiesEarned: trophiesEarned,
              rank: rank,
              onRankTap: onRankTap,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('die Karte zeigt Zahl, Städte und Trophäen', (tester) async {
    await pumpCard(tester, collectedCount: 7, cityCount: 2, trophiesEarned: 1);

    // `wallet.libraryKicker`, seit P37 „Mein Reisebuch“
    // (`translations.jsx:217`, gelesen in `screen-wallet.jsx:877`).
    expect(find.text('MEIN REISEBUCH'), findsOneWidget);
    expect(find.text('7 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('2 Städte'), findsOneWidget);
    expect(find.text('1 Trophäe'), findsOneWidget);
  });

  testWidgets('E-116: eine Stadt heißt Stadt und nicht Städte', (tester) async {
    await pumpCard(tester, cityCount: 1);
    expect(find.text('1 Stadt'), findsOneWidget);
    expect(find.text('0 Trophäen'), findsOneWidget);
  });

  testWidgets('E-116: auf Englisch ebenso', (tester) async {
    await pumpCard(
      tester,
      cityCount: 1,
      trophiesEarned: 1,
      language: AppLanguage.en,
    );
    expect(find.text('1 City'), findsOneWidget);
    expect(find.text('1 Trophy'), findsOneWidget);
  });

  testWidgets('die Zahl zählt Fakten und nicht Einträge einer Menge', (
    tester,
  ) async {
    // **Die Wache zu E-74.** Die Quelle legt jede Kennung zweimal in eine
    // `Set` (`42` und `'42'`) und zeigt danach `collectedSet.size`, also das
    // Doppelte. Hier ist die Zahl der Parameter, und dieser Test hält fest,
    // dass sie unverändert auf dem Bildschirm landet.
    await pumpCard(tester, collectedCount: 3);

    expect(find.text('3 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('6 Geschichten\naus deinen Städten'), findsNothing);
  });

  testWidgets('die Rang-Pille fehlt, solange es keinen Rang gibt', (
    tester,
  ) async {
    await pumpCard(tester);

    expect(find.byKey(LibraryHeaderCard.rankKey), findsNothing);
  });

  testWidgets('mit Rang erscheint die Pille und ein Tipp kommt an', (
    tester,
  ) async {
    var taps = 0;
    await pumpCard(tester, rank: 12, onRankTap: () => taps++);

    expect(find.byKey(LibraryHeaderCard.rankKey), findsOneWidget);
    expect(find.text('#12'), findsOneWidget);

    await tester.tap(find.byKey(LibraryHeaderCard.rankKey));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('die Pille ist 44 hoch und sagt dem Screenreader den Platz', (
    tester,
  ) async {
    await pumpCard(tester, rank: 12, onRankTap: () {});

    expect(
      tester.getSize(find.byKey(LibraryHeaderCard.rankKey)).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Dein Rang: Platz 12. Zur Rangliste im Profil'),
      ),
      isSemantics(isButton: true, hasTapAction: true),
    );
  });

  testWidgets('320 px und Schrift 2.0 mit fünfstelligem Platz', (tester) async {
    // Ein Überlauf ist im Test eine Ausnahme und lässt ihn scheitern.
    await pumpCard(
      tester,
      rank: 12345,
      onRankTap: () {},
      size: const Size(320, 900),
      textScale: 2,
    );

    expect(find.text('#12345'), findsOneWidget);
    // Ein Umbruch mitten im Wort ist kein Überlauf: die Pille steht deshalb
    // unter dem Titel und nicht daneben.
    expect(
      tester.getTopLeft(find.byKey(LibraryHeaderCard.rankKey)).dy,
      greaterThan(
        tester.getBottomLeft(find.textContaining('aus deinen Städten')).dy,
      ),
    );
  });

  testWidgets('„bald verfügbar“ steht nicht mehr da', (tester) async {
    // Die Rangliste gibt es seit P10, und die PWA zeigt die Zeile seit
    // Oktober nicht mehr.
    await pumpCard(tester);

    expect(find.textContaining('bald verfügbar'), findsNothing);
  });

  testWidgets('englisch dasselbe', (tester) async {
    await pumpCard(tester, language: AppLanguage.en, cityCount: 3);

    expect(find.text('MY TRAVEL BOOK'), findsOneWidget);
    expect(find.text('3 Cities'), findsOneWidget);
    expect(find.text('0 Trophies'), findsOneWidget);
  });

  testWidgets('die Karte trägt den orangen Verlauf der Quelle', (tester) async {
    await pumpCard(tester);

    final Container card = tester.widget<Container>(
      find.byKey(LibraryHeaderCard.cardKey),
    );
    final LinearGradient gradient =
        (card.decoration! as BoxDecoration).gradient! as LinearGradient;

    expect(gradient.colors, <Color>[
      const Color(0xFFFF8A55),
      const Color(0xFFE8380D),
      const Color(0xFFB82707),
    ]);
    // `135deg` läuft von links oben nach rechts unten, und die mittlere
    // Stützstelle sitzt bei 55 Prozent.
    expect(gradient.stops, <double>[0, 0.55, 1]);
    expect(gradient.begin, Alignment.topLeft);
    expect(gradient.end, Alignment.bottomRight);
  });

  testWidgets('die Deko-Kreise werden an der runden Ecke abgeschnitten', (
    tester,
  ) async {
    // `overflow: 'hidden'` am Kasten. Ohne den Schnitt stünden zwei Kugeln
    // neben der Karte, weil sie mit negativem Abstand außen sitzen.
    await pumpCard(tester);

    expect(
      find.ancestor(
        of: find.byKey(LibraryHeaderCard.cardKey),
        matching: find.byType(ClipRRect),
      ),
      findsOneWidget,
    );
  });
}
