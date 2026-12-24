import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/text_layout.dart';
import '../../kiosk_covers.dart';

/// Das Inhaltsverzeichnis, `02_Frontend/app/screen-wallet.jsx:617-780`.
void main() {
  setUpAll(loadAppFonts);

  final LibraryVolume munich = LibraryVolume(
    cityKey: 'muenchen',
    name: 'München',
    palette: (
      key: 'münchen',
      name: (de: 'München', en: 'Munich'),
      initial: 'M',
      bandNo: 1,
      region: (de: 'Bayern · Hauptstadt', en: 'Bavaria · Capital'),
      color: '#1E5FAD',
      colorDk: '#0D3A6B',
      colorLt: '#3B82F6',
      accent: '#3B82F6',
    ),
    hasOwnPalette: true,
    collected: 5,
    total: 20,
  );

  LibraryVolume volumeOf({required int collected, required int total}) =>
      LibraryVolume(
        cityKey: munich.cityKey,
        name: munich.name,
        palette: munich.palette,
        hasOwnPalette: true,
        collected: collected,
        total: total,
      );

  /// Alle elf Kapitel aus zwei Listen: gesammelt und gesamt.
  ///
  /// **Kürzere Listen werden mit Nullen aufgefüllt.** Ein Test nennt nur die
  /// Kapitel, um die es ihm geht, und die Zahl elf steht an einer Stelle statt
  /// in jedem Aufruf. Als die Kapitel mit E-78 von sechs auf elf wuchsen, war
  /// das der Unterschied zwischen einer geänderten Zeile und zwanzig.
  List<LibraryChapter> chaptersOf(List<int> collected, List<int> total) =>
      <LibraryChapter>[
        for (int i = 0; i < libraryCategoryOrder.length; i++)
          LibraryChapter(
            categoryKey: libraryCategoryOrder[i],
            collected: i < collected.length ? collected[i] : 0,
            total: i < total.length ? total[i] : 0,
          ),
      ];

  Future<void> pumpChapters(
    WidgetTester tester, {
    required List<LibraryChapter> chapters,
    VoidCallback? onBack,
    void Function(String)? onOpenChapter,
    VoidCallback? onFindOnMap,
    LibraryVolume? volume,
    ThemeData? theme,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 1400),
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
          theme: theme ?? FactTheme.light(),
          home: Scaffold(
            body: LibraryChaptersView(
              volume: volume ?? munich,
              chapters: chapters,
              onBack: onBack,
              onOpenChapter: onOpenChapter,
              onFindOnMap: onFindOnMap,
            ),
          ),
        ),
      ),
    );
    // Nicht nur `pump`: das Theme wechselt über 200 ms. Mit einem einzigen
    // Bild prüften die dunklen Fälle in Wahrheit die hellen Farben.
    await tester.pumpAndSettle();
  }

  testWidgets('E-916: der Pfeil klebt nicht am Kapitelnamen', (tester) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[3], <int>[10]),
      size: const Size(320, 1400),
      textScale: 1.5,
    );
    final Finder row = find.byKey(
      LibraryChaptersView.chapterKey(libraryCategoryOrder.first),
    );
    final Rect arrow = tester.getRect(
      find.descendant(of: row, matching: find.text('›')),
    );
    final Rect texts = tester.getRect(
      find.descendant(of: row, matching: find.byType(Expanded)).first,
    );
    expect(arrow.left - texts.right, greaterThanOrEqualTo(8));
  });

  testWidgets(
    'die Kopfkarte zeigt Stadt, Geschichten, Kapitel und Gesamtzahl',
    (tester) async {
      await pumpChapters(
        tester,
        chapters: chaptersOf(<int>[3, 2, 0, 0, 0, 0], <int>[10, 5, 4, 0, 0, 0]),
      );

      expect(find.text('München'), findsOneWidget);
      expect(find.text('5 Geschichten'), findsOneWidget);
      expect(find.text('2 Kapitel'), findsOneWidget);
      // P63: `wallet.totalInCity` wie die PWA vom 25.10.2026 (`:679`), die
      // Zahl aller Geschichten der Stadt (`cityFacts.length`). Vorher
      // `~{total} gesamt` mit einer Tilde vor einer genauen Zahl.
      expect(find.text('20 in der Stadt'), findsOneWidget);
      expect(find.textContaining('~'), findsNothing);
    },
  );

  group('Lücken-Zeile (P63)', () {
    testWidgets('mit Lücke: Satz in Einzahl und Knopf zur Karte', (
      tester,
    ) async {
      int taps = 0;
      await pumpChapters(
        tester,
        chapters: chaptersOf(<int>[3], <int>[4]),
        volume: volumeOf(collected: 19, total: 20),
        onFindOnMap: () => taps++,
      );

      expect(
        find.text('1 Geschichte in München wartet noch auf dich'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(LibraryGapRow.buttonKey));
      expect(taps, 1);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('Mehrzahl, englisch, hell und dunkel lesbar', (tester) async {
      for (final ThemeData theme in <ThemeData>[
        FactTheme.light(),
        FactTheme.dark(),
      ]) {
        await pumpChapters(
          tester,
          chapters: chaptersOf(<int>[3], <int>[4]),
          onFindOnMap: () {},
          language: AppLanguage.en,
          theme: theme,
        );
        expect(
          find.text('15 stories in Munich are still waiting for you'),
          findsOneWidget,
        );
        expect(find.textContaining('Find them on the map'), findsOneWidget);
        await expectMeetsGuidelines(tester);
      }
    });

    for (final (String name, LibraryCover cover) in kioskCovers) {
      testWidgets('P44d: im Einband $name hell und dunkel lesbar', (
        tester,
      ) async {
        for (final ThemeData theme in <ThemeData>[
          FactTheme.light(),
          FactTheme.dark(),
        ]) {
          await pumpChapters(
            tester,
            chapters: chaptersOf(<int>[3, 1], <int>[4, 2]),
            volume: libraryVolumeWithCover(munich, cover),
            onFindOnMap: () {},
            onBack: () {},
            onOpenChapter: (_) {},
            theme: theme,
          );
          await expectMeetsGuidelines(tester);
        }
      });
    }

    testWidgets('ohne Lücke oder ohne Weg zur Karte keine Zeile', (
      tester,
    ) async {
      await pumpChapters(
        tester,
        chapters: chaptersOf(<int>[3], <int>[3]),
        volume: volumeOf(collected: 20, total: 20),
        onFindOnMap: () {},
      );
      expect(find.byKey(LibraryGapRow.rowKey), findsNothing);

      await pumpChapters(tester, chapters: chaptersOf(<int>[3], <int>[4]));
      expect(find.byKey(LibraryGapRow.rowKey), findsNothing);
    });
  });

  testWidgets('auf Englisch steht die Stadt englisch in der Kopfkarte', (
    tester,
  ) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[3], <int>[10]),
      language: AppLanguage.en,
    );

    expect(find.text('Munich'), findsOneWidget);
    expect(find.text('München'), findsNothing);
  });

  testWidgets('der Fortschrittsbalken erscheint erst mit dem ersten Fakt', (
    tester,
  ) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[0, 0, 0, 0, 0, 0], <int>[10, 5, 0, 0, 0, 0]),
    );
    expect(find.byKey(LibraryChaptersView.progressKey), findsNothing);

    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0, 0, 0, 0], <int>[10, 5, 0, 0, 0, 0]),
    );
    expect(find.byKey(LibraryChaptersView.progressKey), findsOneWidget);
  });

  testWidgets('ein Kapitel ohne Fakten der Stadt fehlt ganz', (tester) async {
    // Der Unterschied, auf den es ankommt: „gibt es hier nicht" ist nicht
    // dasselbe wie „hast du noch nicht".
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0, 0, 0, 0], <int>[3, 2, 0, 0, 0, 0]),
    );

    expect(find.byKey(LibraryChaptersView.chapterKey('hist')), findsOneWidget);
    expect(find.byKey(LibraryChaptersView.chapterKey('arch')), findsOneWidget);
    expect(find.byKey(LibraryChaptersView.chapterKey('myth')), findsNothing);
    expect(find.byKey(LibraryChaptersView.chapterKey('heute')), findsNothing);
  });

  testWidgets('ein verschlossenes Kapitel trägt seinen Namen und sagt, was '
      'noch wartet', (tester) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0], <int>[3, 2, 1]),
    );

    // Das offene Kapitel trägt seinen Namen und seine Seitenzahl.
    expect(find.text('Historisch'), findsOneWidget);
    expect(find.text('1 Geschichte · S. 1'), findsOneWidget);
    expect(find.text('Architektur'), findsOneWidget);
    expect(
      find.text('Noch nicht entdeckt · 2 Geschichten warten'),
      findsOneWidget,
    );
    expect(
      find.text('Noch nicht entdeckt · 1 Geschichte wartet'),
      findsOneWidget,
    );
    expect(find.text('noch nicht entdeckt'), findsNothing);
  });

  testWidgets('ein verschlossenes Kapitel ist gestrichelt statt blass, hell '
      'und dunkel lesbar', (tester) async {
    for (final ThemeData theme in <ThemeData>[
      FactTheme.light(),
      FactTheme.dark(),
    ]) {
      await pumpChapters(
        tester,
        chapters: chaptersOf(<int>[1, 0], <int>[3, 2]),
        theme: theme,
      );
      bool dashed(String key) => tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byKey(LibraryChaptersView.chapterKey(key)),
              matching: find.byType(CustomPaint),
              matchRoot: true,
            ),
          )
          .any((CustomPaint p) => p.painter is DashedBorderPainter);
      expect(dashed('arch'), isTrue);
      expect(dashed('hist'), isFalse);
      expect(
        find.ancestor(
          of: find.text('Architektur'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      await expectMeetsGuidelines(tester);
    }
  });

  testWidgets('„Inhaltsverzeichnis“ ist im dunklen Theme zu lesen', (
    tester,
  ) async {
    for (final LibraryVolume volume in <LibraryVolume>[
      munich,
      for (final (_, LibraryCover cover) in kioskCovers)
        libraryVolumeWithCover(munich, cover),
    ]) {
      await pumpChapters(
        tester,
        chapters: chaptersOf(<int>[1], <int>[3]),
        volume: volume,
        theme: FactTheme.dark(),
      );
      final Color ink = tester
          .widget<Text>(find.textContaining('INHALTSVERZEICHNIS'))
          .style!
          .color!;
      expect(
        contrastRatioOf(ink, const Color(0xFF13100E)),
        greaterThan(7),
        reason: volume.palette.color,
      );
    }
  });

  for (final (double scale, double width) in <(double, double)>[
    (1, 320),
    (1, 390),
    (2, 390),
    (2.3, 320),
    (3, 320),
  ]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('kein Wort bricht, nichts unter 11 Pixeln, Schrift $scale, '
          '${width.toInt()} breit, ${language.code}', (tester) async {
        await pumpChapters(
          tester,
          chapters: chaptersOf(<int>[1, 0, 0, 1], <int>[3, 2, 1, 1]),
          onFindOnMap: () {},
          size: Size(width, 640),
          textScale: scale,
          language: language,
        );
        expect(tester.takeException(), isNull);
        expect(wordsBrokenApart(), isEmpty);
        expect(textsOverlapping(), isEmpty);
        expect(textsSmallerThan(11), isEmpty);
      });
    }
  }

  testWidgets('fehlt ein Kapitel, zählen die Zahlen trotzdem durch (P121, '
      'Fund 25)', (tester) async {
    // Vorher sprang das Verzeichnis von IV auf VI.
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 1, 1, 1, 0, 1], <int>[2, 2, 2, 2, 0, 2]),
    );
    await tester.scrollUntilVisible(find.text('V'), 200);

    expect(find.text('V'), findsOneWidget);
    expect(find.text('VI'), findsNothing);
  });

  testWidgets('ein einziges Kapitel ist Kapitel I', (tester) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[0, 0, 2, 0, 0, 0], <int>[0, 0, 4, 0, 0, 0]),
    );

    expect(find.byKey(LibraryChaptersView.chapterKey('myth')), findsOneWidget);
    expect(find.text('I'), findsOneWidget);
    expect(find.text('III'), findsNothing);
  });

  testWidgets('die Seitenzahlen laufen über die gesammelten Fakten', (
    tester,
  ) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[3, 2, 4, 0, 0, 0], <int>[5, 5, 5, 0, 0, 0]),
    );

    expect(find.text('3 Geschichten · S. 1'), findsOneWidget);
    expect(find.text('2 Geschichten · S. 4'), findsOneWidget);
    expect(find.text('4 Geschichten · S. 6'), findsOneWidget);
  });

  testWidgets('ein Tipp auf ein offenes Kapitel meldet seinen Schlüssel', (
    tester,
  ) async {
    final List<String> opened = <String>[];
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 1, 0, 0, 0, 0], <int>[3, 2, 0, 0, 0, 0]),
      onOpenChapter: opened.add,
    );

    await tester.tap(find.byKey(LibraryChaptersView.chapterKey('arch')));
    await tester.pump();

    expect(opened, <String>['arch']);
  });

  testWidgets('ein verschlossenes Kapitel nimmt keinen Tipp an', (
    tester,
  ) async {
    final List<String> opened = <String>[];
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0, 0, 0, 0], <int>[3, 2, 0, 0, 0, 0]),
      onOpenChapter: opened.add,
    );

    await tester.tap(
      find.byKey(LibraryChaptersView.chapterKey('arch')),
      warnIfMissed: false,
    );
    await tester.pump();

    expect(opened, isEmpty);
  });

  testWidgets('der Zurück-Weg nennt die Stadt, auf deren Deckel er führt', (
    tester,
  ) async {
    var backs = 0;
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0, 0, 0, 0], <int>[3, 0, 0, 0, 0, 0]),
      onBack: () => backs++,
    );

    expect(find.text('‹ München'), findsOneWidget);
    final Finder back = find.byKey(LibraryChaptersView.backKey);
    expect(tester.getSize(back).height, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(back),
      isSemantics(label: 'Zurück', isButton: true, hasTapAction: true),
    );

    await tester.tap(back);
    await tester.pump();

    expect(backs, 1);
  });

  testWidgets('die Kopfkarte trägt den Verlauf der Stadt', (tester) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[1, 0, 0, 0, 0, 0], <int>[3, 0, 0, 0, 0, 0]),
    );

    final Container header = tester.widget<Container>(
      find.byKey(LibraryChaptersView.headerKey),
    );
    final LinearGradient gradient =
        (header.decoration! as BoxDecoration).gradient! as LinearGradient;

    // `linear-gradient(135deg, ${city.color} 0%, ${city.colorDk} 100%)`, und
    // nicht der Orange-Verlauf der Bibliothek: der Deckel und die Kapitel
    // gehören der Stadt.
    expect(gradient.colors, <Color>[
      const Color(0xFF1E5FAD),
      const Color(0xFF0D3A6B),
    ]);
  });

  testWidgets('englisch stehen Kapitelnamen und Chips übersetzt da', (
    tester,
  ) async {
    await pumpChapters(
      tester,
      chapters: chaptersOf(<int>[2, 0, 0, 0, 0, 0], <int>[4, 3, 0, 0, 0, 0]),
      language: AppLanguage.en,
    );

    expect(find.text('History'), findsOneWidget);
    expect(find.text('2 Stories'), findsOneWidget);
    expect(find.text('20 in this city'), findsOneWidget);
    expect(find.text('‹ Munich'), findsOneWidget);
  });
}
