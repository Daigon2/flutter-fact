import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_story_image.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/text_layout.dart';

/// Das Bild zur Geschichte im Lesemodus (P123, J131).
///
/// Bilder kommen hier aus dem Zwischenspeicher von Flutter, in den [serve] sie
/// vorher legt. Alles andere beantwortet der Testrahmen mit einem Fehler, das
/// ist der Fall ohne Netz.
void main() {
  setUpAll(loadAppFonts);

  const String small = 'https://example.invalid/klein.jpg';
  const String full = 'https://example.invalid/voll.jpg';
  const FactMedia media = FactMedia(
    imageUrl: full,
    thumbnailUrl: small,
    caption: 'Der Turm um 1900',
    sourceUrl: 'https://example.invalid/seite',
    attribution: 'Sebastian Obermayr-Wittelsbacher',
    license: 'CC BY-SA 4.0',
  );
  const String credit =
      'Der Turm um 1900 · Sebastian Obermayr-Wittelsbacher · CC BY-SA 4.0';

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

  const String second = 'Ein zweiter Absatz mit genug Text darin.';

  Fact factWith(int id, FactMedia? media) => Fact(
    id: FactId(id),
    categoryId: 'hist',
    content: FactText(
      title: 'Der Turm',
      body: 'Ein Turm stand hier.',
      bodyExtra: second,
    ),
    media: media,
    city: FactCity('München'),
  );

  /// Legt ein Bild unter [address] ab, fertig oder erst mit [ready].
  Future<void> serve(
    WidgetTester tester,
    String address, {
    Completer<void>? ready,
  }) async {
    final ui.Image image = (await tester.runAsync(
      () => createTestImage(width: 40, height: 30),
    ))!;
    imageCache.putIfAbsent(
      NetworkImage(address),
      () => OneFrameImageStreamCompleter(
        ready == null
            ? Future<ImageInfo>.value(ImageInfo(image: image))
            : ready.future.then((_) => ImageInfo(image: image)),
      ),
    );
    addTearDown(() {
      imageCache
        ..clear()
        ..clearLiveImages();
    });
  }

  late List<FactId> opened;
  setUp(() => opened = <FactId>[]);

  Future<void> pumpReader(
    WidgetTester tester, {
    FactMedia? media = media,
    FactMedia? neighbour,
    AppLanguage language = AppLanguage.de,
    Brightness brightness = Brightness.light,
    Size size = const Size(390, 1200),
    double textScale = 1,
    bool settle = true,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp.router(
          theme: brightness == Brightness.light
              ? FactTheme.light()
              : FactTheme.dark(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (_, _) => Scaffold(
                  body: LibraryReaderView(
                    volume: munich,
                    page: LibraryReaderPage(
                      fact: factWith(2, media),
                      number: 2,
                      count: 3,
                      previous: factWith(1, neighbour),
                      next: factWith(3, neighbour),
                    ),
                    onBack: () {},
                    onOpenFact: opened.add,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  final Finder frame = find.byKey(LibraryStoryImage.frameKey);
  final Finder creditLine = find.byKey(LibraryStoryImage.creditKey);

  testWidgets('steht mit Rahmen und Nachweis zwischen erstem und zweitem '
      'Absatz', (tester) async {
    await serve(tester, small);
    await pumpReader(tester);

    expect(tester.widget<Container>(frame).constraints!.maxHeight, 220);
    expect(
      (tester
                  .widget<Image>(
                    find.descendant(of: frame, matching: find.byType(Image)),
                  )
                  .image
              as NetworkImage)
          .url,
      small,
    );
    expect(tester.widget<Text>(creditLine).data, credit);
    expect(tester.widget<Text>(creditLine).style!.fontSize, 12);
    final double bodyEnd = tester
        .getBottomLeft(find.byKey(LibraryReaderView.bodyKey))
        .dy;
    expect(tester.getTopLeft(frame).dy, closeTo(bodyEnd + 18, 2));
    expect(
      tester.getTopLeft(find.text(second)).dy,
      greaterThan(tester.getBottomLeft(creditLine).dy),
    );
  });

  group('ohne Bild sieht die Seite aus wie vorher', () {
    Future<double> gap(WidgetTester tester) async =>
        tester.getTopLeft(find.text(second)).dy -
        tester.getBottomLeft(find.byKey(LibraryReaderView.bodyKey)).dy;

    testWidgets('kein Bild am Fakt', (tester) async {
      await pumpReader(tester, media: null);
      expect(find.byType(Image), findsNothing);
      expect(await gap(tester), 14);
    });

    testWidgets('nur ein Nachweis ohne Bild', (tester) async {
      await pumpReader(tester, media: const FactMedia(attribution: 'Jemand'));
      expect(creditLine, findsNothing);
      expect(await gap(tester), 14);
    });

    testWidgets('kein Netz: weder Rahmen noch Nachweis', (tester) async {
      await pumpReader(tester);
      expect(frame, findsNothing);
      expect(creditLine, findsNothing);
      expect(await gap(tester), 14);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('fehlt die Vorschau, kommt das Original', (tester) async {
    await serve(tester, full);
    await pumpReader(tester);

    final Image image = tester.widget<Image>(
      find.descendant(of: frame, matching: find.byType(Image)),
    );
    expect((image.image as NetworkImage).url, full);
    expect(tester.widget<Text>(creditLine).data, credit);
  });

  testWidgets('das Bild blendet ein, bei reduzierter Bewegung nicht', (
    tester,
  ) async {
    final Completer<void> ready = Completer<void>();
    await serve(tester, small, ready: ready);
    await pumpReader(tester);
    AnimatedOpacity fade() => tester.widget<AnimatedOpacity>(
      find.descendant(of: frame, matching: find.byType(AnimatedOpacity)),
    );
    expect(fade().opacity, 0);
    expect(fade().duration, const Duration(milliseconds: 250));

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    expect(fade().duration, Duration.zero);

    ready.complete();
    await tester.pumpAndSettle();
    expect(fade().opacity, 1);
  });

  group('große Ansicht', () {
    final Finder zoom = find.byKey(LibraryStoryImage.zoomKey);

    testWidgets('ein Tipp öffnet sie, ✕ und ein Tipp daneben schließen', (
      tester,
    ) async {
      await serve(tester, small);
      await serve(tester, full);
      await pumpReader(tester);

      // Links außen: dort blättert die Seite sonst zurück.
      await tester.tapAt(tester.getTopLeft(frame) + const Offset(20, 100));
      await tester.pumpAndSettle();
      expect(zoom, findsOneWidget);
      expect(
        (tester
                    .widget<Image>(
                      find.descendant(of: zoom, matching: find.byType(Image)),
                    )
                    .image
                as NetworkImage)
            .url,
        full,
      );
      await expectMeetsGuidelines(tester);

      await tester.tap(find.byKey(LibraryStoryImage.zoomCloseKey));
      await tester.pumpAndSettle();
      expect(zoom, findsNothing);

      await tester.tap(frame);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(30, 1100));
      await tester.pumpAndSettle();
      expect(zoom, findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('lädt das große Bild nicht, steht die Vorschau da', (
      tester,
    ) async {
      await serve(tester, small);
      await pumpReader(tester);
      await tester.tap(frame);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: zoom, matching: find.byType(RawImage)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('ein Tipp auf den Nachweis blättert nicht, er öffnet den ganzen '
      'mit den Links', (tester) async {
    await serve(tester, small);
    await pumpReader(tester);
    await tester.tapAt(tester.getTopLeft(creditLine) + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    final PictureCredit shown = tester
        .widget<PictureAttribution>(find.byType(PictureAttribution))
        .credit;
    expect(
      '${shown.licenseUrl}',
      'https://creativecommons.org/licenses/by-sa/4.0/',
    );
    expect('${shown.sourceUrl}', media.sourceUrl);
    expect(shown.changes, 'Ausschnitt, verkleinert');
    await expectMeetsGuidelines(tester);
  });

  testWidgets('auch das große Bild trägt den Nachweis', (tester) async {
    await serve(tester, small);
    await serve(tester, full);
    await pumpReader(tester);
    await tester.tap(frame);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(LibraryStoryImage.zoomKey),
        matching: find.text('Sebastian Obermayr-Wittelsbacher · CC BY-SA 4.0'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('die Bilder der Nachbarseiten laden schon', (tester) async {
    final _OfflineClient client = _OfflineClient();
    debugNetworkImageHttpClientProvider = () => client;
    try {
      await pumpReader(
        tester,
        media: null,
        neighbour: const FactMedia(thumbnailUrl: small),
      );
    } finally {
      debugNetworkImageHttpClientProvider = null;
    }
    expect(client.asked.toSet(), <String>{small});
    expect(tester.takeException(), isNull);
  });

  testWidgets('auf Englisch sagt der Bildschirmleser, was zu sehen ist '
      '(E-542)', (tester) async {
    await serve(tester, small);
    await serve(tester, full);
    await pumpReader(
      tester,
      language: AppLanguage.en,
      media: media.copyWith(
        texts: const <String, PlacePictureText>{
          'de': PlacePictureText(altText: 'Ein Turm', caption: 'Das Tor'),
          'en': PlacePictureText(altText: 'A tower', caption: 'The tower'),
        },
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('View image full size')),
      isSemantics(value: 'A tower', isButton: true),
    );
    expect(find.textContaining('The tower · Sebastian'), findsOneWidget);
    expect(find.textContaining('Das Tor'), findsNothing);
    await tester.tap(find.byKey(LibraryStoryImage.frameKey));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('A tower'), findsOneWidget);
  });

  for (final (AppLanguage language, String label) in <(AppLanguage, String)>[
    (AppLanguage.de, 'Bild groß ansehen'),
    (AppLanguage.en, 'View image full size'),
  ]) {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('Barrierefreiheit, ${language.code}, ${brightness.name}', (
        tester,
      ) async {
        await serve(tester, small);
        await pumpReader(tester, language: language, brightness: brightness);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        await expectMeetsGuidelines(tester);
      });
    }
  }

  for (final double scale in <double>[1, 2, 3]) {
    testWidgets('Schrift $scale auf 320: nichts bricht', (tester) async {
      await serve(tester, small);
      await pumpReader(tester, size: const Size(320, 2400), textScale: scale);
      expect(creditLine, findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(wordsBrokenApart(), isEmpty);
      expect(textsOverlapping(), isEmpty);
      for (final RenderParagraph text in paragraphsWithText()) {
        expect(text.didExceedMaxLines, isFalse);
      }
    });
  }

  test('der Nachweis nennt, was da ist, und erfindet nichts', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    String? line(FactMedia media) => libraryStoryImageCredit(
      media,
      const PlacePictureText(),
      de,
    )?.shortLine(de);

    expect(
      line(const FactMedia(attribution: 'Jemand', license: 'unknown')),
      '© Jemand',
    );
    // Hier stand „© Wikimedia“, dabei hat Wikimedia es nicht aufgenommen.
    expect(
      line(const FactMedia(sourceUrl: 'https://example.invalid/seite')),
      'Urheber unbekannt',
    );
    // Und hier „© Jemand, gemeinfrei“, ein Widerspruch.
    expect(
      line(const FactMedia(attribution: 'Jemand', license: 'Public domain')),
      'Jemand · gemeinfrei',
    );
    expect(line(const FactMedia(attribution: '')), isNull);
  });
}

/// Kein Netz, aber es merkt sich, wonach gefragt wurde.
class _OfflineClient implements HttpClient {
  final List<String> asked = <String>[];

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    asked.add('$url');
    return Future<HttpClientRequest>.error(const SocketException('offline'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
