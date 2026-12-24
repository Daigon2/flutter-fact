import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_footer.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/text_layout.dart';
import '../../kiosk_covers.dart';

/// Die Buchseite, `02_Frontend/app/screen-wallet.jsx:1413-1824`.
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
    collected: 3,
    total: 20,
  );

  Fact factWith({
    required int id,
    String title = 'Der Alte Peter',
    String? body,
    String? bodyExtra,
    String? bodyBackground,
    String? bodyToday,
    String category = 'hist',
    String? authorName,
  }) => Fact(
    id: FactId(id),
    authorName: authorName,
    categoryId: category,
    content: FactText(
      title: title,
      body: body,
      bodyExtra: bodyExtra,
      bodyBackground: bodyBackground,
      bodyToday: bodyToday,
    ),
    city: FactCity('München'),
  );

  late RecordingSpeechService speech;

  setUp(() => speech = RecordingSpeechService());
  tearDown(() => speech.close());

  Future<void> pumpReader(
    WidgetTester tester, {
    required LibraryReaderPage page,
    VoidCallback? onBack,
    void Function(FactId)? onOpenFact,
    AppLanguage language = AppLanguage.de,
    Brightness brightness = Brightness.light,
    double bottomBar = 0,
    LibraryVolume? volume,
    Widget? Function(Fact fact)? moderation,
    Size size = const Size(390, 1200),
    double textScale = 1,
    double initialOffset = 0,
    ValueChanged<double>? onScrolled,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view
      ..physicalSize = size * 3
      ..padding = FakeViewPadding(bottom: bottomBar * 3)
      ..viewPadding = FakeViewPadding(bottom: bottomBar * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          speechServiceProvider.overrideWithValue(speech),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light
              ? FactTheme.light()
              : FactTheme.dark(),
          home: Scaffold(
            body: LibraryReaderView(
              volume: volume ?? munich,
              page: page,
              onBack: onBack,
              onOpenFact: onOpenFact ?? (FactId _) {},
              moderation: moderation,
              initialOffset: initialOffset,
              onScrolled: onScrolled,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Eine Seite mit [fact] als einziger, also ohne Nachbarn.
  LibraryReaderPage single(Fact fact) =>
      LibraryReaderPage(fact: fact, number: 1, count: 1);

  /// Ein Band in der Palette [record].
  LibraryVolume volumeOf(WalletCityRecord record) => LibraryVolume(
    cityKey: record.key,
    name: record.name.de,
    palette: record,
    hasOwnPalette: record.key.isNotEmpty,
    collected: 3,
    total: 20,
  );

  /// Prüft die ganze Seite: mittlere Seite (beide Blätter-Knöpfe aktiv), alle
  /// vier Absätze, also Initiale, Kategorie, Titel, Fußleiste.
  Future<void> expectReadable(
    WidgetTester tester, {
    required Brightness brightness,
    required LibraryVolume volume,
  }) async {
    await pumpReader(
      tester,
      page: LibraryReaderPage(
        fact: factWith(
          id: 2,
          title: 'Der Alte Peter',
          body: 'Erster Absatz.',
          bodyExtra:
              'Zweiter Absatz mit genug Wörtern, um als Fließtext zu '
              'gelten, und noch ein paar mehr dazu.',
          bodyBackground: 'Hintergrund.',
          bodyToday: 'Heute.',
        ),
        number: 2,
        count: 3,
        previous: factWith(id: 1),
        next: factWith(id: 3),
      ),
      brightness: brightness,
      volume: volume,
    );
    final Evaluation result = await specifiedTextContrastGuideline.evaluate(
      tester,
    );
    expect(result.passed, isTrue, reason: result.reason);
  }

  // P67, E-190: der Leser hatte bis P44d keine Kontrastprüfung und verfehlte
  // sie schon in Stadtfarbe. Geprüft wird jede Palette aus den Daten (alle
  // Städte und die Vorgabe) und jeder Einband des Kiosks, hell und dunkel.
  testWidgets('wer die Geschichte erzählt hat, steht dabei, sonst nichts '
      '(P111)', (tester) async {
    for (final (AppLanguage language, String line) in <(AppLanguage, String)>[
      (AppLanguage.de, 'Erzählt von anna_9'),
      (AppLanguage.en, 'Told by anna_9'),
    ]) {
      await pumpReader(
        tester,
        page: single(factWith(id: 1, authorName: 'anna_9')),
        language: language,
      );
      expect(find.text(line), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
    await pumpReader(tester, page: single(factWith(id: 1)));
    expect(find.byKey(LibraryReaderView.authorKey), findsNothing);
  });

  group('P67: der Leser besteht die Kontrastprüfung', () {
    for (final WalletCityRecord record in <WalletCityRecord>[
      ...walletCityRecords,
      walletCityDefault,
    ]) {
      for (final Brightness brightness in Brightness.values) {
        final String name = record.key.isEmpty ? 'Vorgabe' : record.key;
        testWidgets('$name, ${brightness.name}', (tester) async {
          await expectReadable(
            tester,
            brightness: brightness,
            volume: volumeOf(record),
          );
        });
      }
    }
    for (final (String name, LibraryCover cover) in kioskCovers) {
      for (final Brightness brightness in Brightness.values) {
        testWidgets('$name, ${brightness.name}', (tester) async {
          await expectReadable(
            tester,
            brightness: brightness,
            volume: libraryVolumeWithCover(munich, cover),
          );
        });
      }
    }
  });

  group('Inhalt', () {
    testWidgets('der Titel steht da', (tester) async {
      await pumpReader(
        tester,
        page: single(factWith(id: 1, title: 'Der Alte Peter')),
      );

      expect(find.text('Der Alte Peter'), findsOneWidget);
    });

    testWidgets('die Initiale ist der erste Buchstabe in 52 Punkt', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(
          factWith(
            id: 1,
            body: 'Ein Turm stand hier seit dem zwölften Jahrhundert.',
          ),
        ),
      );

      final Text initial = tester.widget<Text>(
        find.byKey(LibraryReaderView.initialKey),
      );

      expect(initial.data, 'E');
      // Ausgeschrieben und nicht aus der Konstante gelesen: siehe den Kopf von
      // `library_reader_test.dart`.
      expect(initial.style!.fontSize, 52);
      expect(
        find.text('in Turm stand hier seit dem zwölften Jahrhundert.'),
        findsOneWidget,
        reason: 'Der Rest fängt nach dem ersten Zeichen an.',
      );
    });

    testWidgets('sie reicht über zwei Zeilen, der Rest läuft darunter weiter '
        '(P121, Fund 25)', (tester) async {
      const String body =
          'Die Ecke des Neuen Rathauses zur Weinstraße heißt Wurmeck. Dort '
          'oben hängt ein Lindwurm, ein Drache aus der Sage, der die Pest '
          'über München ausgehaucht haben soll. Der Überlieferung nach '
          'erledigte ihn ein Schuss aus einer der Kanonen.';
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpReader(tester, page: single(factWith(id: 1, body: body)));

      final Finder initial = find.byKey(LibraryReaderView.initialKey);
      final Finder beside = find.byKey(LibraryReaderView.besideInitialKey);
      final Finder below = find.byKey(LibraryReaderView.belowInitialKey);
      final RenderParagraph besideText = tester.renderObject<RenderParagraph>(
        find.descendant(of: beside, matching: find.byType(RichText)),
      );
      final RenderParagraph initialText = tester.renderObject<RenderParagraph>(
        find.descendant(of: initial, matching: find.byType(RichText)),
      );

      // Kein Wort geht verloren und keines steht doppelt.
      expect(
        'D${tester.widget<Text>(beside).data} '
        '${tester.widget<Text>(below).data}',
        body,
      );
      // Genau zwei Zeilen daneben, der Rest beginnt wieder am Rand.
      expect(besideText.size.height, closeTo(2 * 16 * 1.65, 3));
      expect(
        tester.getTopLeft(below).dx,
        lessThan(tester.getTopLeft(beside).dx - 20),
      );
      expect(
        tester.getTopLeft(below).dy,
        closeTo(tester.getBottomLeft(beside).dy, 1),
      );
      // Der Buchstabe steht auf der zweiten Zeile, nicht auf der ersten.
      double baseline(RenderParagraph text) =>
          text.localToGlobal(Offset.zero).dy +
          text.getDryBaseline(text.constraints, TextBaseline.alphabetic)!;
      expect(
        baseline(initialText) - baseline(besideText),
        closeTo(16 * 1.65, 1.5),
      );
      // Vorgelesen bleibt es ein Satz.
      expect(
        tester.getSemantics(find.byKey(LibraryReaderView.bodyKey)),
        isSemantics(label: body),
      );
      semantics.dispose();
    });

    testWidgets('die Zitat-Hochziffern fallen aus dem Fließtext', (
      tester,
    ) async {
      // Auf der Buchseite gibt es keine Quellenliste, auf die sie zeigen
      // könnten. Gemessener Defekt der Quelle, siehe `fact_prose.dart`.
      await pumpReader(
        tester,
        page: single(
          factWith(
            id: 1,
            body: 'Der Turm [3] wurde 1180 zum ersten Mal erwähnt [12].',
          ),
        ),
      );

      expect(
        find.text('er Turm wurde 1180 zum ersten Mal erwähnt.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(LibraryReaderView.bodyKey),
          matching: find.textContaining('['),
        ),
        findsNothing,
      );
    });

    testWidgets('ein Fakt ohne Fließtext zeigt keinen ersten Absatz', (
      tester,
    ) async {
      await pumpReader(tester, page: single(factWith(id: 1)));

      expect(find.byKey(LibraryReaderView.bodyKey), findsNothing);
      expect(find.text('Der Alte Peter'), findsOneWidget);
    });

    testWidgets('der zweite Absatz braucht Fließtext und kein Emotion-Tag', (
      tester,
    ) async {
      // Der Anlass des Filters: `text2` trug in vielen Weimar-Fakten nur ein
      // internes Stichwort. `isRealProse` verlangt mehr als 25 Zeichen **und**
      // ein Leerzeichen.
      await pumpReader(
        tester,
        page: single(
          factWith(id: 1, body: 'Ein Satz.', bodyExtra: 'Nachdenklichkeit'),
        ),
      );

      expect(find.byKey(LibraryReaderView.paragraphKey(2)), findsNothing);
      expect(find.text('Nachdenklichkeit'), findsNothing);
    });

    testWidgets('der zweite Absatz steht da, wenn er echter Fließtext ist', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(
          factWith(
            id: 1,
            body: 'Ein Satz.',
            bodyExtra: 'Ein zweiter Absatz mit genug Text darin.',
          ),
        ),
      );

      expect(find.byKey(LibraryReaderView.paragraphKey(2)), findsOneWidget);
      expect(
        find.text('Ein zweiter Absatz mit genug Text darin.'),
        findsOneWidget,
      );
    });

    testWidgets('der dritte Absatz ist kursiv und deckend', (tester) async {
      await pumpReader(
        tester,
        page: single(
          factWith(id: 1, body: 'Ein Satz.', bodyBackground: 'Hintergrund.'),
        ),
      );

      final Finder paragraph = find.byKey(LibraryReaderView.paragraphKey(3));
      expect(paragraph, findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Hintergrund.')).style!.fontStyle,
        FontStyle.italic,
      );
      expect(
        find.descendant(of: paragraph, matching: find.byType(Opacity)),
        findsNothing,
      );
    });

    testWidgets('der dritte Absatz nimmt jeden Text, nicht nur Fließtext', (
      tester,
    ) async {
      // Die Quelle prüft nur `text2` auf Fließtext (`:1653`) und `text3` bloß
      // auf Vorhandensein (`:1658`). Übernommen, weil der Anlass des Filters
      // für `text3` nicht gemessen ist.
      await pumpReader(
        tester,
        page: single(
          factWith(id: 1, body: 'Ein Satz.', bodyBackground: 'Kurz'),
        ),
      );

      expect(find.text('Kurz'), findsOneWidget);
    });

    testWidgets('der vierte Absatz bekommt einen Balken in der Stadtfarbe', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(
          factWith(id: 1, body: 'Ein Satz.', bodyToday: 'Heute steht hier.'),
        ),
      );

      final Finder paragraph = find.byKey(LibraryReaderView.paragraphKey(4));
      final DecoratedBox box = tester.widget<DecoratedBox>(
        find.descendant(of: paragraph, matching: find.byType(DecoratedBox)),
      );
      final Border border = (box.decoration as BoxDecoration).border! as Border;

      expect(border.left.color, const Color(0xFF1E5FAD));
      expect(border.left.width, 3);
    });

    testWidgets('die Kategorie-Pille zeigt Zeichen und Namen in Großschrift', (
      tester,
    ) async {
      await pumpReader(tester, page: single(factWith(id: 1, category: 'hist')));

      // Dasselbe Zeichen wie auf der Karte. Die Quelle nahm im Buch andere
      // (P140).
      final Finder pill = find.byKey(LibraryReaderView.categoryKey);
      expect(
        find.descendant(of: pill, matching: findSymbol(AppSymbols.column)),
        findsOneWidget,
      );
      expect(find.text('HISTORISCH'), findsOneWidget);
    });

    testWidgets('E-121: die Kategorie-Pille sitzt rechts und bricht nicht ab, '
        'solange Platz ist', (tester) async {
      // Am Emulator gesehen (P46): „PERSÖNLIC…“ neben leerem Raum, und auf
      // Englisch eine Pille, die nicht am Rand saß.
      await pumpReader(
        tester,
        page: single(factWith(id: 10, category: 'pers')),
      );

      final Finder pill = find.byKey(LibraryReaderView.categoryKey);
      expect(tester.getTopRight(pill).dx, 390 - libraryReaderPagePadding.right);
      final RenderParagraph text = tester.renderObject<RenderParagraph>(
        find.descendant(of: pill, matching: find.byType(RichText)),
      );
      expect(text.didExceedMaxLines, isFalse);
      expect(
        text.size.width,
        greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - 0.5),
      );
    });

    testWidgets('eine unbekannte Kategorie heißt wie auf dem Server', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(
          factWith(id: 1, category: 'raumfahrt').copyWith(
            content: const FactText(title: 'x', category: 'Raumfahrt'),
          ),
        ),
      );

      expect(find.text('RAUMFAHRT'), findsOneWidget);
      expect(findSymbol(AppSymbols.signpost), findsOneWidget);
    });

    testWidgets('auf Englisch steht der englische Kategoriename da', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(factWith(id: 1)),
        language: AppLanguage.en,
      );

      expect(find.text('HISTORY'), findsOneWidget);
    });
  });

  // P123: Größen und Farben nach dem Oktober-Prototyp.
  group('wie im Prototyp (P123)', () {
    LibraryReaderPage middle({String? body}) => LibraryReaderPage(
      fact: factWith(
        id: 2,
        title: 'Persönlichkeiten am Marienplatz',
        category: 'pers',
        body: body ?? 'Ein Turm stand hier.',
        bodyExtra: 'Ein zweiter Absatz mit genug Text darin.',
        bodyBackground: 'Hintergrund.',
        bodyToday: 'Heute steht er noch.',
      ),
      number: 12,
      count: 23,
      previous: factWith(id: 1),
      next: factWith(id: 3),
    );

    double sizeOf(WidgetTester tester, Finder text) =>
        tester.widget<Text>(text).style!.fontSize!;

    for (final Brightness brightness in Brightness.values) {
      testWidgets('Barrierefreiheit, ${brightness.name}', (tester) async {
        await pumpReader(
          tester,
          page: middle(),
          onBack: () {},
          brightness: brightness,
        );
        await expectMeetsGuidelines(tester);
      });
    }

    testWidgets('die Größen stimmen', (tester) async {
      await pumpReader(tester, page: middle());

      for (final String text in <String>[
        'Ein zweiter Absatz mit genug Text darin.',
        'Hintergrund.',
        'Heute steht er noch.',
      ]) {
        expect(sizeOf(tester, find.text(text)), 16, reason: text);
      }
      expect(
        sizeOf(tester, find.byKey(LibraryReaderView.besideInitialKey)),
        16,
      );
      expect(sizeOf(tester, find.byKey(LibraryReaderView.titleKey)), 27);
      expect(sizeOf(tester, find.text('ZURÜCK')), 13);
      expect(sizeOf(tester, find.text('Vorherige')), 13);
      expect(sizeOf(tester, find.text('S. 12 / 23')), 12);
      expect(sizeOf(tester, find.textContaining('PERSÖNLICHKEITEN')), 12);
    });

    testWidgets('dunkel stehen Titel und Initiale im hellen Ton der Stadt', (
      tester,
    ) async {
      await pumpReader(tester, page: middle(), brightness: Brightness.dark);

      expect(
        tester
            .widget<Text>(find.byKey(LibraryReaderView.titleKey))
            .style!
            .color,
        const Color(0xFF3B82F6),
      );
      expect(
        tester
            .widget<Text>(find.byKey(LibraryReaderView.initialKey))
            .style!
            .color,
        const Color(0xFF3B82F6),
      );
    });

    testWidgets('die Fußleiste endet am Bildschirmrand', (tester) async {
      await pumpReader(tester, page: middle());
      expect(tester.getSize(find.byType(LibraryReaderFooter)).height, 78);
    });

    for (final double scale in <double>[1, 2, 2.3, 3]) {
      for (final Size size in const <Size>[Size(390, 844), Size(320, 640)]) {
        testWidgets('E-360: Schrift $scale auf ${size.width}: nichts bricht, '
            'nichts liegt übereinander', (tester) async {
          await pumpReader(
            tester,
            page: middle(
              body: 'Sehenswürdigkeiten gibt es hier seit Jahrhunderten.',
            ),
            size: size,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(wordsBrokenApart(), isEmpty);
          expect(textsSmallerThan(11), isEmpty);
          expect(find.textContaining('PERSÖNLICHKEITEN'), findsOneWidget);
          for (final RenderParagraph text in paragraphsWithText()) {
            expect(text.didExceedMaxLines, isFalse);
          }
        });
      }
    }
  });

  group('Stelle auf der Seite (P123)', () {
    LibraryReaderPage pageOf(int id) => single(
      factWith(id: id, body: 'Ein sehr langer Absatz über den Turm. ' * 80),
    );
    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(LibraryReaderView.scrollKey),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;

    testWidgets('E-363: die nächste Seite beginnt oben', (tester) async {
      await pumpReader(tester, page: pageOf(1), size: const Size(390, 640));
      await tester.drag(
        find.byKey(LibraryReaderView.scrollKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(offset(tester), greaterThan(200));

      await pumpReader(tester, page: pageOf(2), size: const Size(390, 640));
      expect(offset(tester), 0);
    });

    testWidgets('sie schlägt an der gemerkten Stelle auf und meldet jede '
        'neue', (tester) async {
      final List<double> reported = <double>[];
      await pumpReader(
        tester,
        page: pageOf(1),
        size: const Size(390, 640),
        initialOffset: 250,
        onScrolled: reported.add,
      );
      expect(offset(tester), 250);

      await tester.drag(
        find.byKey(LibraryReaderView.scrollKey),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(reported.last, offset(tester));
      expect(reported.last, greaterThan(350));
    });
  });

  group('Blättern', () {
    LibraryReaderPage middle() => LibraryReaderPage(
      fact: factWith(id: 20, title: 'Mitte'),
      previous: factWith(id: 10),
      next: factWith(id: 30),
      number: 2,
      count: 3,
    );

    testWidgets('die Seitenzahl nennt Stand und Umfang', (tester) async {
      await pumpReader(tester, page: middle());

      expect(find.text('S. 2 / 3'), findsOneWidget);
    });

    testWidgets('E-118: die Blätter-Knöpfe stehen über der Tab-Leiste', (
      tester,
    ) async {
      // Am Emulator gesehen (P46): die Seite liegt mit `extendBody` unter der
      // schwebenden Leiste, und die verdeckte beide Knöpfe und die Seitenzahl
      // ganz. Die Höhe der Leiste kommt als unterer Rand in der MediaQuery an.
      await pumpReader(tester, page: middle(), bottomBar: 100);

      for (final Key key in <Key>[
        LibraryReaderFooter.previousKey,
        LibraryReaderFooter.nextKey,
        LibraryReaderFooter.counterKey,
      ]) {
        expect(
          tester.getBottomLeft(find.byKey(key)).dy,
          lessThanOrEqualTo(1200 - 100),
        );
      }
    });

    testWidgets('der Weiter-Knopf öffnet den Nachfolger', (tester) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tap(find.byKey(LibraryReaderFooter.nextKey));
      await tester.pump();

      expect(geoeffnet, <int>[30]);
    });

    testWidgets('der Zurück-Knopf öffnet den Vorgänger', (tester) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tap(find.byKey(LibraryReaderFooter.previousKey));
      await tester.pump();

      expect(geoeffnet, <int>[10]);
    });

    testWidgets('am Anfang der Folge ist der Zurück-Knopf blass und stumm', (
      tester,
    ) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: LibraryReaderPage(
          fact: factWith(id: 10),
          next: factWith(id: 20),
          number: 1,
          count: 2,
        ),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tap(find.byKey(LibraryReaderFooter.previousKey));
      await tester.pump();

      expect(geoeffnet, isEmpty);
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(
                of: find.byKey(LibraryReaderFooter.previousKey),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        0.3,
        reason: 'Der Knopf verschwindet nicht, er wird blass.',
      );
    });

    testWidgets('am Ende der Folge ist der Weiter-Knopf blass und stumm', (
      tester,
    ) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: LibraryReaderPage(
          fact: factWith(id: 20),
          previous: factWith(id: 10),
          number: 2,
          count: 2,
        ),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tap(find.byKey(LibraryReaderFooter.nextKey));
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('Wischen nach links blättert vorwärts', (tester) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.fling(
        find.byKey(LibraryReaderView.titleKey),
        const Offset(-200, 0),
        800,
      );
      await tester.pump();

      expect(geoeffnet, <int>[30]);
    });

    testWidgets('Wischen nach rechts blättert zurück', (tester) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.fling(
        find.byKey(LibraryReaderView.titleKey),
        const Offset(200, 0),
        800,
      );
      await tester.pump();

      expect(geoeffnet, <int>[10]);
    });

    testWidgets('ein Tipp auf das linke Seitendrittel blättert zurück', (
      tester,
    ) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      // 390 Pixel breit, 20 Prozent davon sind 78. Die Grenze liegt bei 28
      // Prozent.
      await tester.tapAt(const Offset(78, 600));
      await tester.pump();

      expect(geoeffnet, <int>[10]);
    });

    testWidgets('ein Tipp auf das rechte Seitendrittel blättert vorwärts', (
      tester,
    ) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      // 90 Prozent von 390 sind 351, die Grenze liegt bei 72 Prozent.
      await tester.tapAt(const Offset(351, 600));
      await tester.pump();

      expect(geoeffnet, <int>[30]);
    });

    testWidgets('ein Tipp in die Mitte blättert nicht', (tester) async {
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      // 50 Prozent von 390 sind 195, also zwischen beiden Grenzen.
      await tester.tapAt(const Offset(195, 600));
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('knapp rechts der linken Grenze blättert nicht', (
      tester,
    ) async {
      // 35 Prozent von 390 sind 136,5. Die Grenze liegt bei 28 Prozent, also
      // bei 109. Ohne diesen Test bliebe eine Grenze bei 50 Prozent
      // unentdeckt.
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tapAt(const Offset(137, 600));
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('knapp links der rechten Grenze blättert nicht', (
      tester,
    ) async {
      // 65 Prozent von 390 sind 253,5. Die Grenze liegt bei 72 Prozent, also
      // bei 281.
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tapAt(const Offset(253, 600));
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('ein kurzer Zug ist kein Blättern', (tester) async {
      // Die Quelle verwirft unter 50 Pixeln (`:1537`). 30 sind zu wenig.
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.drag(
        find.byKey(LibraryReaderView.titleKey),
        const Offset(-30, 0),
      );
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('ein langsamer, langer Zug blättert trotzdem', (tester) async {
      // Entschieden wird über die **Strecke** und nicht über die
      // Geschwindigkeit: `drag` legt die Strecke ohne Schwung zurück.
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: middle(),
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.drag(
        find.byKey(LibraryReaderView.titleKey),
        const Offset(-80, 0),
      );
      await tester.pump();

      expect(geoeffnet, <int>[30]);
    });

    testWidgets('der Fortschrittsbalken zeigt den Anteil der Seite', (
      tester,
    ) async {
      await pumpReader(tester, page: middle());

      expect(
        tester
            .widget<FractionallySizedBox>(
              find.descendant(
                of: find.byKey(LibraryReaderFooter.progressKey),
                matching: find.byType(FractionallySizedBox),
              ),
            )
            .widthFactor,
        closeTo(0.6667, 0.0001),
        reason: 'Seite 2 von 3.',
      );
    });
  });

  group('Kopfreihe', () {
    testWidgets('der Zurück-Weg meldet sich', (tester) async {
      var zurueck = 0;
      await pumpReader(
        tester,
        page: single(factWith(id: 1)),
        onBack: () => zurueck++,
      );

      await tester.tap(find.byKey(LibraryReaderView.backKey));
      await tester.pump();

      expect(zurueck, 1);
    });

    testWidgets('der Zurück-Weg blättert nicht mit', (tester) async {
      // Der Knopf sitzt im linken Seitendrittel. Ohne die Gesten-Arena wäre
      // ein Tipp darauf gleichzeitig ein Zurückblättern.
      final List<int> geoeffnet = <int>[];
      await pumpReader(
        tester,
        page: LibraryReaderPage(
          fact: factWith(id: 20),
          previous: factWith(id: 10),
          number: 2,
          count: 2,
        ),
        onBack: () {},
        onOpenFact: (FactId id) => geoeffnet.add(id.value),
      );

      await tester.tap(find.byKey(LibraryReaderView.backKey));
      await tester.pump();

      expect(geoeffnet, isEmpty);
    });

    testWidgets('der Vorlese-Knopf schickt den Text ohne Hochziffern', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(
          factWith(
            id: 1,
            title: 'Der Alte Peter',
            body: 'Der Turm [3] wurde 1180 erwähnt.',
          ),
        ),
      );

      await tester.tap(find.byKey(LibraryReaderView.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>[
        'Der Alte Peter. Der Turm wurde 1180 erwähnt.|de-DE',
      ]);
    });

    testWidgets('ein deutscher Fakt in der englischen App: deutsche Stimme', (
      tester,
    ) async {
      // P39, dieselbe Regel wie in der Akte (`spokenFactVersion`).
      await pumpReader(
        tester,
        language: AppLanguage.en,
        page: single(
          factWith(id: 1, title: 'Der Alte Peter', body: 'Ein Turm.'),
        ),
      );

      await tester.tap(find.byKey(LibraryReaderView.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>['Der Alte Peter. Ein Turm.|de-DE']);
    });
  });

  group('Papier', () {
    testWidgets('hell ist Buchpapier und nicht die Flächenfarbe des Themes', (
      tester,
    ) async {
      await pumpReader(tester, page: single(factWith(id: 1)));

      expect(
        tester
            .widget<ColoredBox>(
              find
                  .descendant(
                    of: find.byType(LibraryReaderView),
                    matching: find.byType(ColoredBox),
                  )
                  .first,
            )
            .color,
        const Color(0xFFF7F1E6),
      );
    });

    testWidgets('dunkel ist die Seite dunkelbraun und die Schrift hell', (
      tester,
    ) async {
      await pumpReader(
        tester,
        page: single(factWith(id: 1, body: 'Ein Satz über den Turm hier.')),
        brightness: Brightness.dark,
      );

      expect(
        tester
            .widget<ColoredBox>(
              find
                  .descendant(
                    of: find.byType(LibraryReaderView),
                    matching: find.byType(ColoredBox),
                  )
                  .first,
            )
            .color,
        const Color(0xFF1C1712),
      );
      expect(
        tester
            .widget<Text>(find.byKey(LibraryReaderView.besideInitialKey))
            .style!
            .color,
        const Color(0xFFC8B898),
      );
    });

    testWidgets('die Palette kennt genau zwei Fassungen', (tester) async {
      expect(
        LibraryReaderPalette.of(Brightness.light),
        same(LibraryReaderPalette.light),
      );
      expect(
        LibraryReaderPalette.of(Brightness.dark),
        same(LibraryReaderPalette.dark),
      );
    });
  });

  // P97 (E-259): Melden und Blockieren auch im Leser, nicht nur in der Akte.
  // Die Knöpfe gehören `moderation`; der Leser bekommt sie von außen, wie die
  // Akte (`FactPage.moderation`), und zeigt sie unter dem letzten Absatz.
  group('Melden und Blockieren (P97)', () {
    const Key slotKey = Key('test-moderation-slot');

    testWidgets('steht unter dem Text und bekommt den Fakt dieser Seite', (
      tester,
    ) async {
      final List<FactId> asked = <FactId>[];
      final Fact story = factWith(
        id: 7,
        body: 'Erster Absatz.',
        bodyToday: 'Heute steht er noch.',
      ).copyWith(isUserCreated: true);
      await pumpReader(
        tester,
        page: single(story),
        moderation: (Fact fact) {
          asked.add(fact.id);
          return const SizedBox(key: slotKey, height: 48);
        },
      );

      expect(find.byKey(slotKey), findsOneWidget);
      expect(asked, everyElement(const FactId(7)));
      expect(
        find.descendant(
          of: find.byKey(LibraryReaderView.scrollKey),
          matching: find.byKey(slotKey),
        ),
        findsOneWidget,
        reason: 'die Knöpfe laufen mit dem Text, nicht über der Fußleiste',
      );
      expect(
        tester.getTopLeft(find.byKey(slotKey)).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(LibraryReaderView.paragraphKey(4)))
              .dy,
        ),
      );
    });

    testWidgets('an einem archivierten Fakt nicht, wie in der Akte', (
      tester,
    ) async {
      final List<FactId> asked = <FactId>[];
      await pumpReader(
        tester,
        page: single(factWith(id: 8, body: 'Text.').copyWith(isArchived: true)),
        moderation: (Fact fact) {
          asked.add(fact.id);
          return const SizedBox(key: slotKey, height: 48);
        },
      );

      expect(find.byKey(slotKey), findsNothing);
      expect(asked, isEmpty);
    });

    testWidgets('ein Tipp auf die Knöpfe blättert nicht', (tester) async {
      final Fact middle = factWith(id: 2, body: 'Text.');
      final List<FactId> opened = <FactId>[];
      int taps = 0;
      await pumpReader(
        tester,
        page: LibraryReaderPage(
          fact: middle,
          number: 2,
          count: 3,
          previous: factWith(id: 1),
          next: factWith(id: 3),
        ),
        onOpenFact: opened.add,
        moderation: (Fact fact) => Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: slotKey,
            onPressed: () => taps++,
            child: const Text('Melden'),
          ),
        ),
      );

      // Rechts liegt das Drittel, das vorwärts blättert. Der Knopf gewinnt.
      await tester.tap(find.byKey(slotKey));
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(opened, isEmpty);
    });
  });
}

/// Ein Sprachdienst, der nur mitschreibt.
class RecordingSpeechService implements SpeechService {
  final StreamController<SpeechState> _states =
      StreamController<SpeechState>.broadcast();

  /// Jeder Vortrag als `Text|Sprache`.
  final List<String> spoken = <String>[];

  /// Schließt den Strom.
  void close() => _states.close();

  @override
  Stream<SpeechState> stateUpdates() => _states.stream;

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) async => spoken.add('$text|$languageTag');

  @override
  Future<List<SpeechVoice>> voices() async => const <SpeechVoice>[];

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}
