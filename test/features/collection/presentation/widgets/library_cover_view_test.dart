import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_illustrations.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/text_layout.dart';
import '../../kiosk_covers.dart';

/// Das Stadt-Cover, `02_Frontend/app/screen-wallet.jsx:460-616`.
void main() {
  setUpAll(loadAppFonts);

  const WalletCityRecord munich = (
    key: 'münchen',
    name: (de: 'München', en: 'Munich'),
    initial: 'M',
    bandNo: 1,
    region: (de: 'Bayern · Hauptstadt', en: 'Bavaria · Capital'),
    color: '#1E5FAD',
    colorDk: '#0D3A6B',
    colorLt: '#3B82F6',
    accent: '#3B82F6',
  );

  LibraryVolume volumeWith({
    String cityKey = 'muenchen',
    String name = 'München',
    int collected = 7,
    int total = 40,
    WalletCityRecord palette = munich,
  }) => LibraryVolume(
    cityKey: cityKey,
    name: name,
    palette: palette,
    hasOwnPalette: palette.key.isNotEmpty,
    collected: collected,
    total: total,
  );

  Future<void> pumpCover(
    WidgetTester tester, {
    required LibraryVolume volume,
    int startedChapters = 3,
    VoidCallback? onBack,
    VoidCallback? onOpenChapters,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool sealed = false,
    VoidCallback? onFindOnMap,
    VoidCallback? onReplayIntro,
    Widget? readSlot,
    String? continueTitle,
    VoidCallback? onContinue,
    double safeTop = 0,
    List<LibrarySticker> stickers = const <LibrarySticker>[],
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..padding = FakeViewPadding(top: safeTop * 3);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          libraryStickersProvider.overrideWithValue(
            <String, List<LibrarySticker>>{volume.cityKey: stickers},
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: LibraryCoverView(
              volume: volume,
              startedChapters: startedChapters,
              onBack: onBack,
              onOpenChapters: onOpenChapters,
              continueTitle: continueTitle,
              onContinue: onContinue,
              sealed: sealed,
              onFindOnMap: onFindOnMap,
              onReplayIntro: onReplayIntro,
              readSlot: readSlot,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('P44d: Einband und Sticker', () {
    testWidgets('Sticker kleben oben rechts und tragen ihren Namen', (
      tester,
    ) async {
      await pumpCover(
        tester,
        volume: volumeWith(),
        stickers: const <LibrarySticker>[
          LibrarySticker(glyph: '⛪', label: 'Sticker Frauenkirche'),
        ],
      );

      expect(find.byKey(LibraryCoverView.stickersKey), findsOneWidget);
      expect(find.bySemanticsLabel('Sticker Frauenkirche'), findsOneWidget);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('ohne Sticker keine Reihe', (tester) async {
      await pumpCover(tester, volume: volumeWith());
      expect(find.byKey(LibraryCoverView.stickersKey), findsNothing);
    });

    for (final (String name, LibraryCover cover) in kioskCovers) {
      testWidgets('Deckel im Einband $name besteht alle vier Prüfungen', (
        tester,
      ) async {
        await pumpCover(
          tester,
          volume: libraryVolumeWithCover(volumeWith(), cover),
          onBack: () {},
          onOpenChapters: () {},
          onReplayIntro: () {},
          continueTitle: 'Der Turm mit acht Uhren',
          onContinue: () {},
          onFindOnMap: () {},
        );
        await expectMeetsGuidelines(tester);
      });
    }
  });

  group('P63', () {
    testWidgets(
      'ein leerer Band zeigt die Lücke mit Weg zur Karte statt der Kapitel',
      (tester) async {
        int taps = 0;
        int chapters = 0;
        await pumpCover(
          tester,
          volume: volumeWith(collected: 0, total: 1),
          startedChapters: 0,
          onFindOnMap: () => taps++,
          onOpenChapters: () => chapters++,
        );

        expect(
          find.text('1 Geschichte in München wartet noch auf dich'),
          findsOneWidget,
        );
        expect(find.byKey(LibraryCoverView.chaptersKey), findsNothing);
        await tester.tap(find.byKey(LibraryGapRow.buttonKey));
        expect(taps, 1);
        expect(chapters, 0, reason: 'der Knopf öffnet nicht den Deckel');
        await expectMeetsGuidelines(tester);
      },
    );

    testWidgets('mit Gesammeltem gehört die Lücke ins Inhaltsverzeichnis', (
      tester,
    ) async {
      await pumpCover(tester, volume: volumeWith(), onFindOnMap: () {});
      expect(find.byKey(LibraryGapRow.rowKey), findsNothing);
      expect(find.byKey(LibraryCoverView.chaptersKey), findsOneWidget);
    });

    testWidgets('Intro erneut ansehen nur mit Intro, deutsch und englisch', (
      tester,
    ) async {
      await pumpCover(tester, volume: volumeWith());
      expect(find.byKey(LibraryCoverView.introKey), findsNothing);

      int intros = 0;
      int chapters = 0;
      await pumpCover(
        tester,
        volume: volumeWith(),
        onReplayIntro: () => intros++,
        onOpenChapters: () => chapters++,
      );
      expect(find.textContaining('Willkommens-Intro ansehen'), findsOneWidget);
      await tester.tap(find.byKey(LibraryCoverView.introKey));
      expect(intros, 1);
      expect(chapters, 0);
      await expectMeetsGuidelines(tester);

      await pumpCover(
        tester,
        volume: volumeWith(),
        onReplayIntro: () {},
        language: AppLanguage.en,
      );
      expect(find.textContaining('Replay welcome intro'), findsOneWidget);
    });

    testWidgets('„Schon gelesen“ kommt von außen und steht unter dem Intro', (
      tester,
    ) async {
      await pumpCover(
        tester,
        volume: volumeWith(),
        onReplayIntro: () {},
        readSlot: const Text('gelesen', key: Key('slot')),
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('slot'))).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(LibraryCoverView.introKey)).dy,
        ),
      );
    });
  });

  testWidgets('der Deckel zeigt Band, Titel und Untertitel', (tester) async {
    await pumpCover(tester, volume: volumeWith());

    expect(find.text('BAND 1 · BAYERN · HAUPTSTADT'), findsOneWidget);
    expect(find.text('München'), findsOneWidget);
    // Seit Oktober ohne Jahr, ohne rotes Schild und ohne Tipp-Pille.
    expect(find.text('MEINE REISE'), findsOneWidget);
    expect(find.textContaining('FACT'), findsNothing);
    expect(find.textContaining('Tippen zum Aufschlagen'), findsNothing);
  });

  testWidgets('mit Stadtsiegel steht der Stempel am Deckel, lesbar (P62)', (
    tester,
  ) async {
    await pumpCover(tester, volume: volumeWith());
    expect(find.byKey(LibraryCoverView.sealKey), findsNothing);

    await pumpCover(tester, volume: volumeWith(), sealed: true);
    expect(find.byKey(LibraryCoverView.sealKey), findsOneWidget);
    // Ab 80 Prozent, darum nicht „Stadt komplett“ (J54).
    expect(find.textContaining('STADTSIEGEL'), findsOneWidget);
    expect(find.textContaining('KOMPLETT'), findsNothing);
    expect(find.bySemanticsLabel('Stadtsiegel'), findsOneWidget);
    await expectMeetsGuidelines(tester);
  });

  testWidgets('auf Englisch stehen Stadt und Region englisch da (E-94)', (
    tester,
  ) async {
    await pumpCover(tester, volume: volumeWith(), language: AppLanguage.en);

    expect(find.text('Munich'), findsOneWidget);
    expect(find.textContaining('BAVARIA · CAPITAL'), findsOneWidget);
    expect(find.text('München'), findsNothing);
    expect(find.textContaining('BAYERN'), findsNothing);
  });

  testWidgets('zwei Kennzahlen stehen da, „seit" fehlt (J114)', (tester) async {
    // Es gibt keinen Leseverlauf mit Zeitstempeln. Eine Kachel mit einem
    // Strich las sich wie ein Fehler (E-335).
    await pumpCover(
      tester,
      volume: volumeWith(collected: 7),
      startedChapters: 4,
    );

    expect(
      find.descendant(
        of: find.byKey(LibraryCoverView.statKey('stories')),
        matching: find.text('7'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(LibraryCoverView.statKey('chapters')),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(LibraryCoverView.statKey('since')), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(find.text('SEIT'), findsNothing);
  });

  testWidgets('ohne Bandnummer bleibt die Zeile beim Gebiet', (tester) async {
    // Die Quelle schriebe hier „BAND 0 · ", weil `bandNo` in der Vorgabe `0`
    // ist und `wltSimpleFormat` die Null einsetzt. Eine Bandnummer null gibt
    // es nicht.
    await pumpCover(
      tester,
      volume: volumeWith(
        cityKey: 'bologna',
        name: 'Bologna',
        palette: (
          key: '',
          name: (de: '?', en: '?'),
          initial: '?',
          bandNo: 0,
          region: (de: 'Emilia-Romagna', en: 'Emilia-Romagna'),
          color: '#5C4A30',
          colorDk: '#3D3020',
          colorLt: '#A08860',
          accent: '#A08860',
        ),
      ),
    );

    expect(find.text('EMILIA-ROMAGNA'), findsOneWidget);
    expect(find.textContaining('BAND 0'), findsNothing);
  });

  testWidgets('ohne Nummer und ohne Gebiet ist die Zeile leer', (tester) async {
    await pumpCover(
      tester,
      volume: volumeWith(
        cityKey: 'bologna',
        name: 'Bologna',
        palette: walletCityDefault,
      ),
    );

    expect(find.textContaining('BAND'), findsNothing);
    expect(find.text('Bologna'), findsOneWidget);
  });

  testWidgets('der Name kommt vom Band und nicht aus der Palette', (
    tester,
  ) async {
    // Bei einer Stadt ohne Palette hieße der Titel sonst „?“, der Vorgabewert
    // von `WalletCityDefault.name`.
    await pumpCover(
      tester,
      volume: volumeWith(
        cityKey: 'goettingen',
        name: 'Göttingen',
        palette: walletCityDefault,
      ),
    );

    expect(find.text('Göttingen'), findsOneWidget);
    expect(find.text('?'), findsNothing);
  });

  testWidgets('der Zurück-Weg trägt die Überschrift der Bibliothek', (
    tester,
  ) async {
    var backs = 0;
    await pumpCover(tester, volume: volumeWith(), onBack: () => backs++);

    // `wallet.libraryKicker`, „Mein Reisebuch“
    // (`translations.jsx:217`, gelesen in `screen-wallet.jsx:510`).
    expect(find.text('‹ Mein Reisebuch'), findsOneWidget);

    await tester.tap(find.byKey(LibraryCoverView.backKey));
    await tester.pump();

    expect(backs, 1);
  });

  for (final (double scale, Size size) in <(double, Size)>[
    (1, const Size(320, 568)),
    (2, const Size(320, 568)),
    (2, const Size(390, 844)),
    (2.3, const Size(320, 640)),
    (3, const Size(320, 568)),
  ]) {
    testWidgets('E-346: beim Blättern liegt der Zurück-Weg auf keinem Text, '
        'Schrift $scale, ${size.width.toInt()} breit', (tester) async {
      await pumpCover(
        tester,
        volume: volumeWith(),
        size: size,
        textScale: scale,
        onReplayIntro: () {},
        sealed: true,
      );
      final Finder back = find.descendant(
        of: find.byKey(LibraryCoverView.backKey),
        matching: find.byType(RichText),
      );
      final RenderBox backText = tester.renderObject(back);
      final ScrollPosition position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(position.maxScrollExtent, greaterThan(0));

      for (double y = 0; y <= position.maxScrollExtent; y += 10) {
        position.jumpTo(y);
        await tester.pump();
        final Rect link = tester.getRect(back);
        for (final Element e in find.byType(RichText).evaluate()) {
          final RenderBox box = e.renderObject! as RenderBox;
          if (box == backText) continue;
          final Rect other = box.localToGlobal(Offset.zero) & box.size;
          expect(
            link.overlaps(other),
            isFalse,
            reason: '$y: ${(box as RenderParagraph).text.toPlainText()}',
          );
        }
      }
    });
  }

  testWidgets('E-349: der Zurück-Weg steht unter der Statusleiste und ist '
      'hoch genug zum Treffen', (tester) async {
    await pumpCover(tester, volume: volumeWith());
    Rect back = tester.getRect(find.byKey(LibraryCoverView.backKey));
    // Zu sehen sind 44 Pixel ab 10, zu treffen 48.
    expect(back.topLeft, const Offset(20, 8));
    expect(back.height, greaterThanOrEqualTo(48));

    await pumpCover(tester, volume: volumeWith(), safeTop: 47);
    back = tester.getRect(find.byKey(LibraryCoverView.backKey));
    expect(back.topLeft, const Offset(20, 51));
    // Die Farbe des Deckels läuft bis unter die Uhr.
    expect(tester.getTopLeft(find.byKey(LibraryCoverView.coverKey)).dy, 0);
  });

  for (final (double scale, Size size) in <(double, Size)>[
    (1, const Size(320, 568)),
    (1, const Size(390, 844)),
    (2, const Size(320, 568)),
    (2.3, const Size(320, 640)),
    (3, const Size(320, 568)),
  ]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('E-348, E-349: kein Wort bricht, nichts liegt übereinander, '
          'Schrift $scale, ${size.width.toInt()} breit, ${language.code}', (
        tester,
      ) async {
        await pumpCover(
          tester,
          volume: volumeWith(),
          size: size,
          textScale: scale,
          language: language,
          sealed: true,
          stickers: const <LibrarySticker>[
            LibrarySticker(glyph: 'A', label: 'a'),
            LibrarySticker(glyph: 'B', label: 'b'),
          ],
          continueTitle: 'Der Turm mit acht Uhren',
          onContinue: () {},
          onReplayIntro: () {},
        );
        expect(wordsBrokenApart(), isEmpty);
        expect(textsOverlapping(), isEmpty);
        expect(textsSmallerThan(11), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('E-348: ein langer Stadtname wird kleiner statt zerrissen', (
    tester,
  ) async {
    await pumpCover(
      tester,
      volume: volumeWith(
        cityKey: 'garmisch',
        name: 'Garmisch-Partenkirchen',
        palette: walletCityDefault,
      ),
      size: const Size(320, 568),
      textScale: 2.3,
    );
    expect(wordsBrokenApart(), isEmpty);
  });

  testWidgets('ein Tipp auf den Zurück-Weg öffnet nicht die Kapitel', (
    tester,
  ) async {
    // In der Quelle braucht das `data-cover-interactive="1"` plus
    // `stopPropagation`. In Flutter gewinnt der innerste Erkenner von selbst,
    // und genau das prüft dieser Test: die Zusicherung hängt nicht an einer
    // Umsetzung, sondern am Verhalten.
    var backs = 0;
    var chapters = 0;
    await pumpCover(
      tester,
      volume: volumeWith(),
      onBack: () => backs++,
      onOpenChapters: () => chapters++,
    );

    await tester.tap(find.byKey(LibraryCoverView.backKey));
    await tester.pump();

    expect(backs, 1);
    expect(chapters, 0);
  });

  testWidgets('nur der Knopf schlägt das Buch auf, nicht der ganze Deckel', (
    tester,
  ) async {
    var chapters = 0;
    await pumpCover(
      tester,
      volume: volumeWith(),
      onOpenChapters: () => chapters++,
    );

    await tester.tap(find.text('München'));
    await tester.pump();
    expect(chapters, 0);

    await tester.tap(find.textContaining('Buch aufschlagen'));
    await tester.pump();
    expect(chapters, 1);
    expect(
      tester.getSize(find.byKey(LibraryCoverView.chaptersKey)).height,
      greaterThanOrEqualTo(52),
    );
  });

  testWidgets('E-80: „Weiterlesen“ steht unter dem Knopf und nur mit einer '
      'gemerkten Stelle', (tester) async {
    await pumpCover(tester, volume: volumeWith());
    expect(find.byKey(LibraryCoverView.continueKey), findsNothing);

    var resumed = 0;
    var chapters = 0;
    await pumpCover(
      tester,
      volume: volumeWith(),
      continueTitle: 'Der Turm mit acht Uhren',
      onContinue: () => resumed++,
      onOpenChapters: () => chapters++,
      onReplayIntro: () {},
    );
    expect(find.text('WEITERLESEN'), findsOneWidget);
    expect(find.text('Der Turm mit acht Uhren'), findsOneWidget);
    double top(Key key) => tester.getTopLeft(find.byKey(key)).dy;
    expect(
      top(LibraryCoverView.continueKey),
      greaterThan(top(LibraryCoverView.chaptersKey)),
    );
    expect(
      top(LibraryCoverView.introKey),
      greaterThan(top(LibraryCoverView.continueKey)),
    );
    await tester.tap(find.byKey(LibraryCoverView.continueKey));
    expect(resumed, 1);
    expect(chapters, 0);
    await expectMeetsGuidelines(tester);
  });

  testWidgets('ohne Ziel tut ein Tipp nichts und wirft nicht', (tester) async {
    // Solange die Kapitelliste fehlt (Schritt 47).
    await pumpCover(tester, volume: volumeWith());

    await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
    await tester.tap(find.byKey(LibraryCoverView.backKey));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'die Illustration steht auf 44 Prozent der Höhe, mindestens 260',
    (tester) async {
      // Gegen die Zahl der Quelle und nicht gegen die eigene Konstante:
      // `height: '44%', minHeight: 260` mal den 844 Pixeln der Testfläche.
      await pumpCover(tester, volume: volumeWith());
      expect(
        tester.getSize(find.byType(LibraryCityIllustration)).height,
        closeTo(371.36, 0.01),
      );

      await pumpCover(tester, volume: volumeWith(), size: const Size(320, 568));
      expect(tester.getSize(find.byType(LibraryCityIllustration)).height, 260);
    },
  );

  testWidgets('die Illustration folgt dem Bandschlüssel', (tester) async {
    await pumpCover(
      tester,
      volume: volumeWith(cityKey: 'rom', name: 'Rom'),
    );

    expect(
      tester
          .widget<LibraryCityIllustration>(find.byType(LibraryCityIllustration))
          .cityKey,
      'rom',
    );
  });

  testWidgets('englisch stehen Band, Untertitel und Knopf übersetzt da', (
    tester,
  ) async {
    await pumpCover(tester, volume: volumeWith(), language: AppLanguage.en);

    expect(find.text('VOL. 1 · BAVARIA · CAPITAL'), findsOneWidget);
    expect(find.text('MY JOURNEY'), findsOneWidget);
    expect(find.textContaining('Open the book'), findsOneWidget);
    expect(find.text('‹ My Travel Book'), findsOneWidget);
  });

  testWidgets('die Vorlesehilfe nennt beide Wege beim Namen', (tester) async {
    await pumpCover(
      tester,
      volume: volumeWith(),
      onBack: () {},
      onOpenChapters: () {},
    );

    for (final (Key key, String label) in <(Key, String)>[
      (LibraryCoverView.backKey, 'Zurück zur Bibliothek'),
      (LibraryCoverView.chaptersKey, 'Buch aufschlagen'),
    ]) {
      expect(
        tester.getSemantics(find.byKey(key)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
        reason: label,
      );
    }
  });

  group('J36: die kleinen Zeilen sind lesbar (E-128)', () {
    /// Die kleinen Zeilen, so wie sie wirklich gezeichnet werden.
    List<Text> smallLines(WidgetTester tester) => <Text>[
      tester.widget<Text>(find.textContaining('BAND ')),
      tester.widget<Text>(find.textContaining('MEINE REISE')),
      for (final String name in <String>['stories', 'chapters'])
        tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(LibraryCoverView.statKey(name)),
                matching: find.byType(Text),
              ),
            )
            .last,
    ];

    Color hex(String value) =>
        Color(0xFF000000 | int.parse(value.substring(1), radix: 16));

    testWidgets('mindestens 4,5 zu 1 auf jedem echten Deckel', (tester) async {
      await pumpCover(tester, volume: volumeWith());
      final List<Text> lines = smallLines(tester);
      expect(lines, hasLength(4));

      final List<(String, String, String)> covers = <(String, String, String)>[
        for (final WalletCityRecord city in walletCityRecords)
          (city.key, city.colorDk, city.colorLt),
        ('Vorgabe', walletCityDefault.colorDk, walletCityDefault.colorLt),
        // P44d: die vier Einbände aus dem Kiosk, wie `wltCity` sie färbt.
        for (final (String name, LibraryCover cover) in kioskCovers)
          () {
            final WalletCityRecord p = libraryPaletteWithCover(munich, cover);
            return (name, p.colorDk, p.colorLt);
          }(),
      ];
      expect(covers.length, greaterThan(10));

      // Die oberste Zeile ragt 24 Pixel in die Illustration. Der Verlauf ist
      // dort auf einem niedrigen Bildschirm zu 90 Prozent deckend, der Rest
      // ist im schlimmsten Fall die hellste Farbe der Stadt.
      const double height = 260;
      const double cover =
          ((1 - LibraryCoverView.textOverlap / height) - 0.25) / 0.75;

      for (final (String city, String dark, String light) in covers) {
        for (final Color ground in <Color>[
          hex(dark),
          Color.lerp(hex(light), hex(dark), cover)!,
        ]) {
          for (final Text line in lines) {
            final Color drawn = Color.alphaBlend(line.style!.color!, ground);
            expect(
              contrastRatio(drawn, ground),
              greaterThanOrEqualTo(4.5),
              reason: '$city: ${line.data}',
            );
          }
        }
      }
    });

    testWidgets('alle vier Zeilen haben 11 Pixel wie die Quelle', (
      tester,
    ) async {
      await pumpCover(tester, volume: volumeWith());

      for (final Text line in smallLines(tester)) {
        expect(line.style!.fontSize, 11, reason: line.data);
      }
    });

    for (final Size size in <Size>[
      const Size(320, 568),
      const Size(390, 844),
    ]) {
      for (final AppLanguage language in AppLanguage.values) {
        for (final double scale in <double>[1, 2, 3]) {
          testWidgets('kein Überlauf auf ${size.width.toInt()} bei Schrift '
              '$scale, ${language.code}', (tester) async {
            await pumpCover(
              tester,
              volume: volumeWith(collected: 128),
              startedChapters: 11,
              size: size,
              textScale: scale,
              language: language,
            );

            expect(tester.takeException(), isNull);
            for (final String name in <String>['stories', 'chapters']) {
              final Rect stat = tester.getRect(
                find.byKey(LibraryCoverView.statKey(name)),
              );
              expect(stat.right, lessThanOrEqualTo(size.width), reason: name);
            }
          });
        }
      }
    }
  });
}
