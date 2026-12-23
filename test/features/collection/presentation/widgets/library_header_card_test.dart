import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_header_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/text_layout.dart';

/// Die Kopfkarte, `02_Frontend/app/screen-wallet.jsx:806-902`.
void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpCard(
    WidgetTester tester, {
    int collectedCount = 7,
    int? cityCount = 2,
    int? medalsEarned = 0,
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
              medalsEarned: medalsEarned,
              rank: rank,
              onRankTap: onRankTap,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('die Karte zeigt Zahl, Städte und Medaillen', (tester) async {
    await pumpCard(tester, collectedCount: 7, cityCount: 2, medalsEarned: 1);

    // `wallet.libraryKicker`, „Mein Reisebuch“
    // (`translations.jsx:217`, gelesen in `screen-wallet.jsx:877`).
    expect(find.text('MEIN REISEBUCH'), findsOneWidget);
    expect(find.text('7 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('2 Städte'), findsOneWidget);
    expect(find.text('1 Medaille'), findsOneWidget);
  });

  testWidgets('E-116: eine Stadt heißt Stadt und nicht Städte', (tester) async {
    await pumpCard(tester, cityCount: 1);
    expect(find.text('1 Stadt'), findsOneWidget);
    expect(find.text('0 Medaillen'), findsOneWidget);
  });

  testWidgets('E-330: Unbekanntes zeigt einen Strich, keine Null', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpCard(tester, cityCount: null, medalsEarned: null);
    expect(find.text('– Städte'), findsOneWidget);
    expect(find.text('– Medaillen'), findsOneWidget);
    expect(find.bySemanticsLabel('Städte: noch nicht bekannt'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Medaillen: noch nicht bekannt'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpCard(
      tester,
      cityCount: null,
      medalsEarned: null,
      language: AppLanguage.en,
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Cities: not known yet'), findsOneWidget);
    expect(find.bySemanticsLabel('medals: not known yet'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('E-116: auf Englisch ebenso', (tester) async {
    await pumpCard(
      tester,
      cityCount: 1,
      medalsEarned: 1,
      language: AppLanguage.en,
    );
    expect(find.text('1 City'), findsOneWidget);
    expect(find.text('1 medal'), findsOneWidget);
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
    // Die Rangliste ist gebaut (P10), und die PWA zeigt die Zeile nicht mehr.
    await pumpCard(tester);

    expect(find.textContaining('bald verfügbar'), findsNothing);
  });

  testWidgets('englisch dasselbe', (tester) async {
    await pumpCard(tester, language: AppLanguage.en, cityCount: 3);

    expect(find.text('MY TRAVEL BOOK'), findsOneWidget);
    expect(find.text('3 Cities'), findsOneWidget);
    expect(find.text('0 medals'), findsOneWidget);
  });

  testWidgets('die Karte trägt den dunkleren Rotverlauf (J47)', (tester) async {
    await pumpCard(tester);

    final Container card = tester.widget<Container>(
      find.byKey(LibraryHeaderCard.cardKey),
    );
    final LinearGradient gradient =
        (card.decoration! as BoxDecoration).gradient! as LinearGradient;

    // Die Quelle: `#FF8A55`, `#E8380D` bei 55 %, `#B82707`. Weiß darauf
    // 2,0 bis 3,4 : 1 (P57).
    expect(gradient.colors, <Color>[
      const Color(0xFFB8300A),
      const Color(0xFF8E1E05),
    ]);
    // `135deg` läuft von links oben nach rechts unten.
    expect(gradient.begin, Alignment.topLeft);
    expect(gradient.end, Alignment.bottomRight);
  });

  group('Weiß auf dem Verlauf (J47)', () {
    const white = Color(0xFFFFFFFF);

    for (final Color stop in libraryHeaderColors) {
      test('auf ${stop.toARGB32().toRadixString(16)}: Fläche und Chip', () {
        // Linear zwischen zwei Stützstellen liegt jeder Punkt des Verlaufs
        // zwischen ihren Helligkeiten; die Enden sind die schlechtesten.
        expect(contrastRatioOf(white, stop), greaterThanOrEqualTo(4.5));
        // Chip und Rang-Pille legen Weiß 0x29 darüber, die Schrift darauf
        // ist 11 px, also kleine Schrift.
        expect(
          contrastRatioOf(white, Color.alphaBlend(libraryChipColor, stop)),
          greaterThanOrEqualTo(4.5),
        );
      });
    }

    testWidgets('alle Zahlen und die Kopfzeile sind deckend weiß', (
      tester,
    ) async {
      await pumpCard(tester, rank: 3);

      final List<Color?> colors = <Color?>[
        for (final RenderParagraph paragraph
            in tester.renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byType(LibraryHeaderCard),
                matching: find.byType(RichText),
              ),
            ))
          ...() {
            final found = <Color?>[];
            paragraph.text.visitChildren((InlineSpan span) {
              if (span is TextSpan &&
                  (span.text ?? '').contains(
                    RegExp(r'[\p{L}\p{N}]', unicode: true),
                  )) {
                found.add(span.style?.color);
              }
              return true;
            });
            return found;
          }(),
      ];

      expect(colors, isNotEmpty);
      expect(colors.whereType<Color>().toSet(), <Color>{white});
    });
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

  // P123, E-361: große Schrift zerriss „Geschicht/en“ und „Städte/n“.
  for (final double scale in <double>[1, 2, 2.3, 3]) {
    for (final double width in <double>[390, 320]) {
      for (final int? rank in <int?>[null, 12]) {
        testWidgets('kein Wort bricht, Schrift $scale, $width breit, Platz '
            '$rank', (tester) async {
          await pumpCard(
            tester,
            size: Size(width, 1600),
            textScale: scale,
            rank: rank,
          );
          expect(tester.takeException(), isNull);
          expect(wordsBrokenApart(), isEmpty);
          expect(textsSmallerThan(11), isEmpty);
        });
      }
    }
  }
}
