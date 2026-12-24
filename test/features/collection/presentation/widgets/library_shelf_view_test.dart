import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_more_cities.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_shelf_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/text_layout.dart';

/// Das Bücherregal, `02_Frontend/app/screen-wallet.jsx:914-1031`.
void main() {
  setUpAll(loadAppFonts);

  LibraryVolume volumeWith({
    required String cityKey,
    String? name,
    int collected = 1,
    int total = 10,
    bool ownPalette = true,
  }) => LibraryVolume(
    cityKey: cityKey,
    name: name ?? cityKey,
    palette: ownPalette
        ? (
            key: cityKey,
            name: (de: name ?? cityKey, en: name ?? cityKey),
            initial: 'X',
            bandNo: 7,
            region: (de: '', en: ''),
            color: '#1E5FAD',
            colorDk: '#0D3A6B',
            colorLt: '#3B82F6',
            accent: '#3B82F6',
          )
        : walletCityDefault,
    hasOwnPalette: ownPalette,
    collected: collected,
    total: total,
  );

  Future<void> pumpShelf(
    WidgetTester tester, {
    required List<LibraryVolume> volumes,
    void Function(LibraryVolume)? onOpenVolume,
    AppLanguage language = AppLanguage.de,
    double width = 390,
    double textScale = 1,
    List<LibraryVolume> more = const <LibraryVolume>[],
    ThemeData? theme,
    bool reducedMotion = false,
  }) async {
    tester.view
      ..physicalSize = Size(width, 1600) * 3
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
          home: MediaQuery.fromView(
            view: tester.view,
            child: Builder(
              builder: (BuildContext context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: reducedMotion,
                  textScaler: TextScaler.linear(textScale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: LibraryShelfView(
                      volumes: volumes,
                      moreVolumes: more,
                      onOpenVolume: onOpenVolume,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('die Überschrift zählt die Bände und nicht die Leerplätze', (
    tester,
  ) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        volumeWith(cityKey: 'muenchen'),
        volumeWith(cityKey: 'rom'),
      ],
    );

    expect(find.text('BÜCHERREGAL'), findsOneWidget);
    // Zwei Bände, obwohl vier Plätze auf dem Regal stehen. Die Zahl steht
    // wie in der Quelle nicht in Großbuchstaben.
    expect(find.text('2 Bände'), findsOneWidget);
  });

  testWidgets('E-116: ein Band heißt Band und nicht Bände', (tester) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[volumeWith(cityKey: 'muenchen')],
    );

    expect(find.text('1 Band'), findsOneWidget);
  });

  testWidgets('jeder Band bekommt einen Rücken', (tester) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        volumeWith(cityKey: 'muenchen', name: 'München'),
        volumeWith(cityKey: 'rom', name: 'Rom'),
      ],
    );

    expect(find.byType(LibraryBookSpine), findsNWidgets(2));
    expect(find.byKey(LibraryBookSpine.spineKey('muenchen')), findsOneWidget);
    expect(find.byKey(LibraryBookSpine.spineKey('rom')), findsOneWidget);
  });

  testWidgets('ein leeres Regal zeigt eine Reihe mit vier Leerplätzen', (
    tester,
  ) async {
    await pumpShelf(tester, volumes: <LibraryVolume>[]);

    expect(find.byType(LibraryBookSpine), findsNothing);
    for (var column = 0; column < 4; column++) {
      expect(
        find.byKey(LibraryShelfView.emptySlotKey(0, column)),
        findsOneWidget,
        reason: 'Leerplatz $column fehlt',
      );
    }
    expect(find.byKey(LibraryShelfView.emptySlotKey(1, 0)), findsNothing);
  });

  testWidgets('ein Band lässt drei Leerplätze stehen', (tester) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[volumeWith(cityKey: 'muenchen')],
    );

    expect(find.byType(LibraryBookSpine), findsOneWidget);
    expect(find.byKey(LibraryShelfView.emptySlotKey(0, 0)), findsNothing);
    expect(find.byKey(LibraryShelfView.emptySlotKey(0, 3)), findsOneWidget);
    expect(find.byKey(LibraryShelfView.emptySlotKey(1, 0)), findsNothing);
  });

  testWidgets('ein Leerplatz trägt den gestrichelten Rahmen der Quelle', (
    tester,
  ) async {
    await pumpShelf(tester, volumes: <LibraryVolume>[]);

    final CustomPaint paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byKey(LibraryShelfView.emptySlotKey(0, 0)),
        matching: find.byType(CustomPaint),
      ),
    );
    final DashedBorderPainter painter = paint.painter! as DashedBorderPainter;

    // `2px dashed rgba(255,200,120,0.22)`.
    expect(painter.strokeWidth, 2);
    expect(painter.color, const Color(0x38FFC878));
    // Dieselben ungleichen Ecken wie ein Buchrücken.
    expect(painter.borderRadius, libraryBookRadius);
  });

  testWidgets('unter jeder Reihe liegt ein Holzbrett', (tester) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        for (var i = 0; i < 5; i++) volumeWith(cityKey: 'stadt$i'),
      ],
    );

    // Fünf Bände sind zwei Reihen, also zwei Bretter.
    final Iterable<Positioned> boards = tester
        .widgetList<Positioned>(find.byType(Positioned))
        .where((Positioned p) => p.height == libraryShelfBoardHeight);

    expect(boards.length, 2);
    for (final Positioned board in boards) {
      // Links und rechts über die Bücher hinaus, `left: -8, right: -8`.
      expect(board.left, -libraryShelfBoardOverhang);
      expect(board.right, -libraryShelfBoardOverhang);
    }
  });

  group('E-337: auf dem Rücken ist alles zu lesen', () {
    for (final double width in <double>[320, 390]) {
      for (final double scale in <double>[1, 1.3, 2, 3]) {
        testWidgets('Breite ${width.toInt()}, Schrift $scale', (tester) async {
          await pumpShelf(
            tester,
            volumes: <LibraryVolume>[
              volumeWith(cityKey: 'goettingen', name: 'Göttingen', total: 263),
              volumeWith(
                cityKey: 'muenchen',
                name: 'München',
                collected: 128,
                total: 1263,
              ),
            ],
            width: width,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);

          final double boardTop = tester
              .getTopLeft(
                find
                    .byWidgetPredicate(
                      (Widget w) =>
                          w is Positioned &&
                          w.height == libraryShelfBoardHeight,
                    )
                    .first,
              )
              .dy;
          for (final (String key, String name, String count)
              in <(String, String, String)>[
                ('goettingen', 'GÖTTINGEN', '1/263'),
                ('muenchen', 'MÜNCHEN', '128/1263'),
              ]) {
            final Finder spine = find.byKey(LibraryBookSpine.spineKey(key));
            final Rect book = tester.getRect(spine);
            // Das Buch steht auf dem Brett, nicht dahinter.
            expect(book.bottom, boardTop, reason: key);
            for (final String text in <String>[name, count, '№ 7']) {
              final Finder line = find.descendant(
                of: spine,
                matching: find.text(text),
              );
              final Rect drawn = tester.getRect(line);
              final RenderParagraph paragraph = tester.renderObject(
                find.descendant(of: line, matching: find.byType(RichText)),
              );
              expect(paragraph.didExceedMaxLines, isFalse, reason: text);
              // № und Zahl haben verschiedene Schriften und damit nicht
              // dieselbe Oberkante.
              final List<TextBox> boxes = paragraph.getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              );
              expect(
                boxes.map((TextBox box) => box.top).reduce(math.max),
                lessThan(
                  boxes.map((TextBox box) => box.bottom).reduce(math.min),
                ),
                reason: '$text bricht nicht um',
              );
              expect(
                book.contains(drawn.topLeft) &&
                    book.contains(drawn.bottomRight),
                isTrue,
                reason: '$text $drawn in $book',
              );
            }
          }
        });
      }
    }

    testWidgets('die größte Schrift macht auch den Rücken größer', (
      tester,
    ) async {
      final Finder name = find.text('ROM');
      Future<double> length(double scale) async {
        await pumpShelf(
          tester,
          volumes: <LibraryVolume>[volumeWith(cityKey: 'rom', name: 'Rom')],
          textScale: scale,
        );
        return tester.getRect(name).height;
      }

      expect(await length(3), greaterThan(await length(1) * 1.4));
    });
  });

  testWidgets('ein Tipp auf einen Rücken meldet den richtigen Band', (
    tester,
  ) async {
    final List<String> opened = <String>[];
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        volumeWith(cityKey: 'muenchen'),
        volumeWith(cityKey: 'rom'),
      ],
      onOpenVolume: (LibraryVolume volume) => opened.add(volume.cityKey),
    );

    await tester.tap(find.byKey(LibraryBookSpine.spineKey('rom')));
    await tester.pump();

    expect(opened, <String>['rom']);
  });

  testWidgets('die Bandnummer einer Stadt ohne Palette folgt der Position', (
    tester,
  ) async {
    // Der Fund aus E-75, hier im Widget nachgeprüft: derselbe Band bekommt
    // eine andere Nummer, sobald eine Stadt vor ihm steht.
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        volumeWith(cityKey: 'bologna', ownPalette: false),
      ],
    );
    expect(find.text('№ 1'), findsOneWidget);

    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[
        volumeWith(cityKey: 'muenchen'),
        volumeWith(cityKey: 'bologna', ownPalette: false),
      ],
    );
    // München trägt die 7 aus seiner Palette, Bologna die Position 2.
    expect(find.text('№ 7'), findsOneWidget);
    expect(find.text('№ 2'), findsOneWidget);
  });

  testWidgets('der Hinweis zum Antippen folgt der Sprache', (tester) async {
    await pumpShelf(
      tester,
      volumes: <LibraryVolume>[],
      language: AppLanguage.en,
    );

    // `wallet.shelfTap`, ein ganzer Satz
    // (`translations.jsx:1652`, gelesen in `screen-wallet.jsx:1067`).
    expect(find.text('Tap a spine to open that volume.'), findsOneWidget);
    expect(find.text('0 vols.'), findsOneWidget);
    expect(find.text('NEXT CITY…'), findsWidgets);
  });

  group('„Weitere Städte entdecken“ (P123)', () {
    final List<LibraryVolume> more = <LibraryVolume>[
      volumeWith(cityKey: 'rom', name: 'Rom', collected: 0, total: 212),
      volumeWith(cityKey: 'weimar', name: 'Weimar', collected: 0, total: 1),
    ];

    testWidgets('ohne weitere Stadt fehlt die Zeile', (tester) async {
      await pumpShelf(tester, volumes: <LibraryVolume>[]);
      expect(find.byKey(LibraryMoreCities.toggleKey), findsNothing);
    });

    testWidgets('sie klappt auf und zu, und ein Tipp öffnet den Band', (
      tester,
    ) async {
      final List<String> opened = <String>[];
      await pumpShelf(
        tester,
        volumes: <LibraryVolume>[volumeWith(cityKey: 'muenchen')],
        more: more,
        onOpenVolume: (LibraryVolume volume) => opened.add(volume.cityKey),
      );
      final Finder toggle = find.byKey(LibraryMoreCities.toggleKey);
      final Finder rome = find.byKey(LibraryMoreCities.cityKey('rom'));
      expect(find.text('2 weitere Städte entdecken'), findsOneWidget);
      expect(rome, findsNothing);
      expect(
        tester.getSemantics(toggle),
        isSemantics(
          label: '2 weitere Städte entdecken',
          isButton: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(rome, findsOneWidget);
      expect(find.text('· 212'), findsOneWidget);
      expect(tester.getSize(rome).height, greaterThanOrEqualTo(44));
      await expectMeetsGuidelines(tester);

      await tester.tap(rome);
      expect(opened, <String>['rom']);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(rome, findsNothing);
    });

    testWidgets('eine Stadt steht in der Einzahl, auch auf Englisch', (
      tester,
    ) async {
      await pumpShelf(
        tester,
        volumes: <LibraryVolume>[],
        more: more.sublist(1),
        language: AppLanguage.en,
      );
      expect(find.text('Discover 1 more city'), findsOneWidget);
    });

    double turns(WidgetTester tester) => tester
        .widget<RotationTransition>(
          find.descendant(
            of: find.byKey(LibraryMoreCities.toggleKey),
            matching: find.byType(RotationTransition),
          ),
        )
        .turns
        .value;

    testWidgets('der Pfeil dreht sich in 200 ms', (tester) async {
      await pumpShelf(tester, volumes: <LibraryVolume>[], more: more);
      await tester.tap(find.byKey(LibraryMoreCities.toggleKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(turns(tester), inExclusiveRange(0, 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(turns(tester), 0.5);
    });

    testWidgets('mit reduzierter Bewegung springt er', (tester) async {
      await pumpShelf(
        tester,
        volumes: <LibraryVolume>[],
        more: more,
        reducedMotion: true,
      );
      await tester.tap(find.byKey(LibraryMoreCities.toggleKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(turns(tester), 0.5);
    });

    for (final double scale in <double>[1, 2, 2.3]) {
      testWidgets('kein Wort bricht, nichts unter 11 Pixeln, Schrift $scale, '
          '320 breit, dunkel', (tester) async {
        await pumpShelf(
          tester,
          volumes: <LibraryVolume>[volumeWith(cityKey: 'muenchen')],
          more: more,
          width: 320,
          textScale: scale,
          theme: FactTheme.dark(),
        );
        await tester.tap(find.byKey(LibraryMoreCities.toggleKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(wordsBrokenApart(), isEmpty);
        expect(textsSmallerThan(11), isEmpty);
      });
    }
  });
}
