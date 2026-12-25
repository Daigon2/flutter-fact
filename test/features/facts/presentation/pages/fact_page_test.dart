import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_reveal.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_sheet_parts.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../services/share/fake_link_sharer.dart';
import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/unbroken_words.dart';
import '../../fake_saved_facts_repository.dart';

/// Die Fakt-Akte, `02_Frontend/app/screen-fact.jsx`.
///
/// ## Der Rahmen bildet die Kette der App nach
///
/// `MaterialApp` mit `FactTheme`, darunter ein `Scaffold`, und das ist Teil
/// des Prüfgegenstands (E-40): ohne beides erben die Texte Flutters
/// `_errorTextStyle` statt `theme.textTheme.bodyMedium`, und jede Maßzahl wäre
/// belegt, grün und trotzdem nicht das, was der Nutzer sieht. In der App liegt
/// das `Scaffold` in `app/shell/app_shell.dart`.
///
/// ## Der Provider wird überschrieben
///
/// Hier geht es um die Anzeige. Wie der Fakt ankommt, mit und ohne Netz,
/// prüft `fact_page_offline_test.dart` mit den echten Providern.
void main() {
  setUpAll(loadAppFonts);

  // Ein `tap()`, das danebengeht, schreibt sonst nur eine Warnung und lässt
  // den Test grün weiterlaufen. Genau so hat die Skalierungsschleife lange
  // nur die eingeklappte Akte vermessen. Hier ist der Fehlgriff ein Fehler.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  /// Das Rahmenmaß der PWA, `chrome.jsx:134-135`.
  void useSurface(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  void useTextScale(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// Eine Systemleiste wie auf einem echten Gerät.
  ///
  /// Ohne sie hat der Testrahmen gar keine, und dass etwas unter der Uhr
  /// liegt, fiele nie auf.
  void useStatusBar(WidgetTester tester, {double top = 47}) {
    tester.view.padding = FakeViewPadding(
      top: top * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.reset);
  }

  const FactId factId = FactId(1);

  /// Absichtlich nicht 50 und 10: der Test soll sehen, dass die Akte die
  /// Zahl **durchreicht** und keine eigene kennt. Dass der Adapter die Regel
  /// des Servers hineinreicht, prüft `fact_detail_composition_test.dart`.
  const FactCollectReward testReward = FactCollectReward(coins: 37, xp: 7);

  Fact factFixture({
    String title = 'Die Glyptothek',
    // Die redaktionelle Nummer, `facts.nr`. Die Akte zeigt sie nicht (J172).
    String? number,
    String? body = 'Die Aegineten haetten eigentlich Napoleon gehoert.[1]',
    String? bodyExtra,
    String? bodyBackground,
    String? bodyToday,
    String category = 'arch',
    String? place = 'Glyptothek · Koenigsplatz',
    String? source = 'Wikipedia · Stadtarchiv Muenchen',
    String? caption,
    FactCoordinates? coordinates,
    List<String> heroColors = const <String>['#2C1810', '#0E0A06'],
    FactMedia? media,
    String? authorName,
  }) {
    return Fact(
      id: factId,
      categoryId: category,
      number: number,
      content: FactText(
        title: title,
        body: body,
        bodyExtra: bodyExtra,
        bodyBackground: bodyBackground,
        bodyToday: bodyToday,
        place: place,
        source: source,
        caption: caption,
      ),
      coordinates: coordinates,
      heroColors: heroColors,
      media: media,
      authorName: authorName,
    );
  }

  /// Baut die Seite in einem Router, der dem echten Baum entspricht: die Akte
  /// liegt **unter** `/map`, damit `context.pop()` ein Ziel hat.
  Future<GoRouter> pumpFact(
    WidgetTester tester, {
    Fact? fact,
    bool loading = false,
    DevicePosition? userPosition,
    Size size = const Size(390, 844),
    AppLanguage language = AppLanguage.de,
    bool settle = true,
    RecordingSpeechService? speech,
    bool audioMode = false,
    bool asyncFact = false,
    // **Gesammelt ist der Normalfall**: der einzige Weg in die Akte führt
    // heute über das Sammeln auf der Karte, und das trägt den Fakt sofort in
    // die lokale Sammlung ein (`map_page.dart`, `_onFactCollected`).
    bool collected = true,
    FactCollectGate gate = FactCollectGate.noLocation,
    VoidCallback? onCollect,
    FactCollectReward reward = testReward,
    bool collectWithoutCoins = false,
    Widget? puzzles,
    Widget? Function(Fact fact)? moderation,
    // Gesetzt heißt: angemeldet, und dieser Server antwortet.
    FakeSavedFactsRepository? savedOnServer,
    ThemeData? theme,
    FakeLinkSharer? sharer,
    // Was der Gast schon gemerkt hat.
    List<FactId> saved = const <FactId>[],
    FactCityPicture? cityPicture,
    bool readableAnywhere = false,
    Widget? Function(Fact fact)? conversation,
  }) async {
    useSurface(tester, size: size);
    final GoRouter router = GoRouter(
      initialLocation: '/map/fact/1',
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Center(child: Text('KARTE'))),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: FactPage(
                  factId: factId,
                  userPosition: userPosition,
                  collectGate: gate,
                  collectReward: reward,
                  collectWithoutCoins: collectWithoutCoins,
                  onCollect: onCollect ?? () {},
                  puzzles: puzzles,
                  moderation: moderation,
                  cityPicture: (_) => cityPicture,
                  readableAnywhere: readableAnywhere,
                  conversation: conversation,
                ),
              ),
            ),
          ],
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
          factByIdProvider(factId).overrideWith((Ref ref) {
            if (loading) {
              return Completer<Fact?>().future;
            }
            // **Mit `asyncFact` kommt der Fakt wie am Gerät**, also
            // erst `AsyncLoading` und dann Daten. Ohne den Schalter
            // liefert der Override synchron, und dann gibt es genau
            // eine Meldung; ein Test, der das Verhalten bei einer
            // **zweiten** Meldung prüfen will, kann es damit nicht.
            return asyncFact ? Future<Fact?>.value(fact) : fact;
          }),
          // **Ohne diesen Override spricht der untätige Standard**, und der
          // sagt nichts. Für den Knopf reicht das nicht: geprüft wird, dass
          // er den Befehl **abgibt**.
          if (speech != null) speechServiceProvider.overrideWithValue(speech),
          if (sharer != null) linkSharerProvider.overrideWithValue(sharer),
          if (savedOnServer != null) ...[
            savedFactsRepositoryProvider.overrideWithValue(savedOnServer),
            collectedFactsAccountProvider.overrideWithValue('anna'),
          ],
          audioModeStoreProvider.overrideWithValue(
            InMemoryAudioModeStore(enabled: audioMode),
          ),
          if (saved.isNotEmpty)
            savedFactsStoreForAccountProvider(
              null,
            ).overrideWithValue(InMemoryCollectedFactsStore(saved)),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(
              collected ? const <FactId>[factId] : const <FactId>[],
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    // Der Ladekreis dreht sich endlos, `pumpAndSettle` käme dort nie zur Ruhe.
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return router;
  }

  AppStrings stringsOf([AppLanguage language = AppLanguage.de]) =>
      AppStrings.of(language);

  Finder inBody(Finder matching) =>
      find.descendant(of: find.byKey(FactPage.bodyKey), matching: matching);

  /// Klappt die Akte auf.
  ///
  /// Der Knopf rutscht mit wachsender Systemschrift unter das Sichtfeld, und
  /// `tap()` warnt dann nur in die Ausgabe statt zu scheitern. Deshalb erst
  /// scrollen, dann tippen.
  Future<void> tapShowMore(WidgetTester tester) async {
    final Finder finder = find.text(stringsOf().text('fact.showMore'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Alle gezeichneten Absätze der Seite mit ihrem Rechteck.
  ///
  /// Über den Renderbaum und nicht über einen Finder: `SelectableText` und
  /// `EditableText` tauchen in `find.byType(RichText)` gar nicht auf, und wer
  /// Texte über Finder einsammelt, übersieht sie (E-40, zweiter Fund).
  ///
  /// Der Durchlauf beginnt an der Seite und nicht an der Wurzel: der Navigator
  /// hält die Karte darunter im Overlay, deren Absätze sind nicht vermessen,
  /// und `size` würde dort mit "RenderBox was not laid out" scheitern.
  List<(RenderParagraph, Rect)> paragraphs(WidgetTester tester) {
    final List<(RenderParagraph, Rect)> found = <(RenderParagraph, Rect)>[];
    void visit(RenderObject object) {
      if (object is RenderParagraph && object.hasSize) {
        found.add((object, object.localToGlobal(Offset.zero) & object.size));
      }
      object.visitChildren(visit);
    }

    visit(tester.renderObject(find.byType(FactPage)));
    return found;
  }

  /// Ein Test, in dem Bilder aus dem Netz laden, ohne anzukommen. Sonst
  /// beantwortet der Testrahmen jede Anfrage mit 400, und der Kopf hat dann
  /// kein eigenes Bild mehr.
  void testWithPicture(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(description, (WidgetTester tester) async {
    debugNetworkImageHttpClientProvider = _PendingClient.new;
    try {
      await body(tester);
    } finally {
      debugNetworkImageHttpClientProvider = null;
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    }
  });
  const FactMedia ownPicture = FactMedia(
    thumbnailUrl: 'https://example.invalid/k.jpg',
  );

  group('Der Kopf einer Geschichte (J172)', () {
    late ui.Image pixels;
    setUpAll(() async {
      // Reinweiß: der hellste Himmel, den es geben kann.
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(const Color(0xFFFFFFFF), BlendMode.src);
      pixels = await recorder.endRecording().toImage(300, 120);
    });

    FactCityPicture cityPictureFrom(ImageProvider<Object> image) =>
        FactCityPicture(
          image: image,
          caption: 'Blick über München',
          credit: const PictureCredit(
            author: 'Erika Beispiel',
            licenseName: 'CC BY 2.0',
          ),
        );
    FactCityPicture works() => cityPictureFrom(_ReadyImage(pixels));

    const String place = 'Glyptothek · Koenigsplatz';
    final Finder city = find.byKey(FactStoryHead.cityImageKey);
    final Finder flat = find.byKey(FactStoryHead.flatKey);

    void expectFlat() {
      expect(flat, findsOneWidget);
      // Ein Zeichen der App auf der Münze, kein Emoji (E11).
      expect(
        find.descendant(
          of: find.byKey(FactStoryHead.coinKey),
          matching: findSymbol(AppSymbols.gate),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(FactStoryHead.coinKey),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(find.text(place), findsOneWidget);
      expect(find.text('Blick über München'), findsNothing);
      expect(find.byType(PictureCreditBadge), findsNothing);
    }

    testWidgets('ohne eigenes Bild: das Stadtbild, der Ort und was zu sehen '
        'ist', (tester) async {
      await pumpFact(tester, fact: factFixture(), cityPicture: works());

      expect(city, findsOneWidget);
      expect(flat, findsNothing);
      // Der Ort steht einmal, auf dem Bild.
      expect(find.text(place), findsOneWidget);
      expect(find.byKey(FactStoryHead.placeKey), findsOneWidget);
      expect(findSymbol(AppSymbols.pin), findsNothing);
      expect(find.text('Blick über München'), findsOneWidget);
      // Der Nachweis lässt sich öffnen, wie es die Lizenz verlangt.
      await tester.tap(find.text('Erika Beispiel · CC BY 2.0'));
      await tester.pumpAndSettle();
      expect(find.text('Lizenz: CC BY 2.0'), findsOneWidget);
    });

    testWidgets('niemand liest mehr „Akte #1“', (tester) async {
      for (final AppLanguage language in AppLanguage.values) {
        await pumpFact(
          tester,
          fact: factFixture(number: 'MUC_004'),
          language: language,
        );
        expect(find.textContaining('MUC_004'), findsNothing);
        expect(find.textContaining('#'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('hat die Stadt kein Bild, steht das Farbband mit der Münze', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture());
      expect(city, findsNothing);
      expectFlat();
    });

    testWidgets('lässt sich das Stadtbild nicht laden, ebenso', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(),
        cityPicture: cityPictureFrom(const _BrokenImage()),
      );
      expect(tester.takeException(), isNull);
      expect(city, findsNothing);
      expectFlat();
    });

    testWidgets('kommt das eigene Bild nicht an, springt das Stadtbild ein', (
      tester,
    ) async {
      // Der Testrahmen beantwortet jede Netzanfrage mit 400.
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            thumbnailUrl: 'https://example.invalid/k.jpg',
            caption: 'Glyptothek um 1900',
            attribution: 'Fremder Name',
          ),
        ),
        cityPicture: works(),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(FactPage.heroImageKey), findsNothing);
      expect(city, findsOneWidget);
      // Unterschrift und Nachweis des fehlenden Bildes gehen mit.
      expect(find.textContaining('1900'), findsNothing);
      expect(find.textContaining('Fremder Name'), findsNothing);
    });

    testWidgets('ohne Ort bleibt die Zeile zum Bild', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(place: null),
        cityPicture: works(),
      );
      expect(find.byKey(FactStoryHead.placeKey), findsNothing);
      expect(find.text('Blick über München'), findsOneWidget);
    });

    for (final Size size in <Size>[
      const Size(390, 844),
      const Size(360, 640),
      const Size(320, 568),
    ]) {
      testWidgets('Titel und erste Zeile sind sofort zu sehen, '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        useStatusBar(tester, top: size.height > 800 ? 47 : 24);
        for (final FactCityPicture? picture in <FactCityPicture?>[
          works(),
          null,
        ]) {
          await pumpFact(
            tester,
            fact: factFixture(
              title: 'Ein Komponist trägt den King of Pop',
              place: 'Promenadeplatz',
            ),
            size: size,
            cityPicture: picture,
          );
          final double top = tester.getRect(find.byKey(FactPage.sheetKey)).top;
          expect(top, lessThan(size.height * 0.40));
          // 84 hoch schwebt die Tab-Leiste darüber.
          final double firstLine =
              tester.getRect(find.byKey(FactPage.bodyKey)).top + 26;
          expect(firstLine, lessThan(size.height - 84));
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }

    testWidgets('das Farbband ist niedriger als das Stadtbild', (tester) async {
      double sheetTop() => tester.getRect(find.byKey(FactPage.sheetKey)).top;
      await pumpFact(tester, fact: factFixture(), cityPicture: works());
      final double withPicture = sheetTop();
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFact(tester, fact: factFixture());
      expect(sheetTop(), lessThan(withPicture - 40));
    });

    test('jede Geschichte hat ihren festen Ausschnitt', () {
      expect(cityPictureCropOf(29), cityPictureCropOf(29));
      // Nachbarn sehen verschieden aus, und es gibt genug davon.
      for (int id = 1; id < 60; id++) {
        expect(cityPictureCropOf(id), isNot(cityPictureCropOf(id + 1)));
      }
      final Set<Object> all = <Object>{
        for (int id = 1; id <= 50; id++) cityPictureCropOf(id),
      };
      expect(all.length, greaterThanOrEqualTo(8));
      for (int id = 1; id <= 50; id++) {
        final ({Alignment alignment, double zoom}) crop = cityPictureCropOf(id);
        // Weiter vergrößert wäre das Bild unscharf, weiter draußen leer.
        expect(crop.zoom, inInclusiveRange(1, 1.25));
        expect(crop.alignment.x.abs(), lessThanOrEqualTo(1));
        expect(crop.alignment.y.abs(), lessThanOrEqualTo(1));
      }
    });

    testWidgets('der Ausschnitt kommt vom Fakt', (tester) async {
      await pumpFact(tester, fact: factFixture(), cityPicture: works());
      final Image image = tester.widget<Image>(city);
      expect(image.alignment, cityPictureCropOf(1).alignment);
      expect(image.fit, BoxFit.cover);
    });

    test('weiße Schrift hält auch über dem hellsten Himmel', () {
      const Color white = Color(0xFFFFFFFF);
      expect(
        contrastRatioOf(
          white,
          Color.alphaBlend(FactStoryHead.textScrim, white),
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatioOf(
          white,
          Color.alphaBlend(FactStoryHead.buttonGround, white),
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('weiße Schrift hält auf jedem Farbband', () {
      for (final FactCategory look in FactCategory.values) {
        for (final Color ground in flatHeadColorsOf(
          look.color,
          look.darkColor,
        )) {
          expect(
            contrastRatioOf(const Color(0xFFFFFFFF), ground),
            greaterThanOrEqualTo(4.5),
            reason: look.name,
          );
        }
      }
    });

    for (final (String label, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('Barrierefreiheit, $label, über weißem Bild und auf Gelb', (
        tester,
      ) async {
        useStatusBar(tester);
        for (final FactCityPicture? picture in <FactCityPicture?>[
          works(),
          null,
        ]) {
          await pumpFact(
            tester,
            fact: factFixture(category: 'fun'),
            theme: theme(),
            cityPicture: picture,
          );
          expect(picture == null ? flat : city, findsOneWidget);
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('dreifache Schrift auf 320 Pixeln (${language.code}): nichts '
          'liegt aufeinander, kein Wort bricht', (tester) async {
        useTextScale(tester, 3);
        useStatusBar(tester, top: 24);
        for (final FactCityPicture? picture in <FactCityPicture?>[
          works(),
          null,
        ]) {
          await pumpFact(
            tester,
            fact: factFixture(place: 'Bayerische Staatsbibliothek'),
            size: const Size(320, 640),
            language: language,
            cityPicture: picture,
          );
          expect(tester.takeException(), isNull);
          final Finder head = find.byKey(FactPage.heroKey);
          expectNoBrokenWords(tester, within: head);
          final List<Rect> boxes = <Rect>[
            for (final Key key in <Key>[
              FactPage.backButtonKey,
              FactPage.saveButtonKey,
              FactPage.shareButtonKey,
              FactStoryHead.placeKey,
              if (picture != null) FactStoryHead.captionKey,
              if (picture == null) FactStoryHead.coinKey,
            ])
              tester.getRect(find.byKey(key)),
            if (picture != null)
              tester.getRect(find.byType(PictureCreditBadge)).deflate(8),
            tester.getRect(find.text(stringsOf(language).text('cat.arch'))),
          ];
          for (int a = 0; a < boxes.length; a++) {
            expect(boxes[a].left, greaterThanOrEqualTo(0));
            expect(boxes[a].right, lessThanOrEqualTo(320));
            for (int b = a + 1; b < boxes.length; b++) {
              expect(boxes[a].overlaps(boxes[b]), isFalse, reason: '$a, $b');
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }

    testWidgets('ein Bildschirmleser hört, dass die Zeile zum Bild gehört', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(), cityPicture: works());
      expect(find.bySemanticsLabel(place), findsOneWidget);
      expect(find.bySemanticsLabel('Bild: Blick über München'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Bildnachweis: Erika Beispiel · CC BY 2.0'),
        findsOneWidget,
      );
    });

    testWidgets('das Bild reicht unter die Uhr, der Text beim Scrollen nicht', (
      tester,
    ) async {
      useStatusBar(tester);
      await pumpFact(
        tester,
        fact: factFixture(body: 'Ein Satz. ' * 200),
        cityPicture: works(),
      );
      expect(tester.getRect(find.byKey(FactPage.heroKey)).top, 0);
      double cover() => tester
          .widget<Opacity>(
            find.descendant(
              of: find.byKey(FactStoryHead.statusCoverKey),
              matching: find.byType(Opacity),
            ),
          )
          .opacity;
      expect(cover(), 0);
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
      expect(cover(), 1);
      expect(
        tester.getSize(find.byKey(FactStoryHead.statusCoverKey)).height,
        47,
      );
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
    });

    testWithPicture(
      'ein eigenes Bild behält seinen Kopf, der Ort steht einmal',
      (tester) async {
        await pumpFact(
          tester,
          fact: factFixture(
            media: const FactMedia(
              thumbnailUrl: 'https://example.invalid/k.jpg',
              caption: 'Glyptothek um 1900',
            ),
          ),
          cityPicture: works(),
        );
        expect(find.byKey(FactPage.heroImageKey), findsOneWidget);
        expect(find.text('[ GLYPTOTHEK UM 1900 ]'), findsOneWidget);
        expect(find.text('Blick über München'), findsNothing);
        expect(findSymbolText(place), findsOneWidget);
        expect(findSymbol(AppSymbols.pin), findsOneWidget);
      },
    );
  });

  group('Wer die Geschichte erzählt hat (P111)', () {
    testWidgets('der Name steht unter dem Titel, wenn der Server einen '
        'nennt', (tester) async {
      await pumpFact(tester, fact: factFixture(authorName: 'anna_9'));
      final Finder line = find.text('Erzählt von anna_9');
      expect(line, findsOneWidget);
      expect(
        tester.getTopLeft(line).dy,
        greaterThan(tester.getBottomLeft(find.text('Die Glyptothek')).dy),
      );
    });

    testWidgets('auf Englisch', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(authorName: 'anna_9'),
        language: AppLanguage.en,
      );
      expect(find.text('Told by anna_9'), findsOneWidget);
    });

    testWidgets('sonst steht dort nichts, auch kein Platzhalter', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture());
      expect(find.byType(FactAuthorLine), findsNothing);
      expect(find.textContaining('Erzählt von'), findsNothing);
    });
  });

  group('Merken (P09c)', () {
    Finder labelled(String key, [AppLanguage language = AppLanguage.de]) =>
        find.bySemanticsLabel(stringsOf(language).text(key));

    testWidgets('als Gast: Zeichen, Satz und wieder zurück', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpFact(tester, fact: factFixture());
      expect(labelled('fact.saveAria'), findsOneWidget);

      await tester.tap(find.byKey(FactPage.saveButtonKey));
      await tester.pump();
      expect(labelled('fact.unsaveAria'), findsOneWidget);
      expect(
        find.text(stringsOf().text('fact.savedToBookmarks')),
        findsOneWidget,
      );

      await tester.pump(FactPage.noticeDuration);
      expect(find.byKey(FactPage.noticeKey), findsNothing);

      await tester.tap(find.byKey(FactPage.saveButtonKey));
      await tester.pump();
      expect(labelled('fact.saveAria'), findsOneWidget);
      expect(
        find.text(stringsOf().text('fact.removedFromBookmarks')),
        findsOneWidget,
      );
      await tester.pump(FactPage.noticeDuration);
      semantics.dispose();
    });

    testWidgets('mit Konto: der Satz kommt erst mit der Bestätigung', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final Completer<void> answer = Completer<void>();
      final FakeSavedFactsRepository server = FakeSavedFactsRepository()
        ..onSet = (_) => answer.future;
      await pumpFact(tester, fact: factFixture(), savedOnServer: server);

      await tester.tap(find.byKey(FactPage.saveButtonKey));
      await tester.pump();
      expect(labelled('fact.unsaveAria'), findsOneWidget);
      expect(find.byKey(FactPage.noticeKey), findsNothing);

      answer.complete();
      await tester.pump();
      await tester.pump();
      expect(
        find.text(stringsOf().text('fact.savedToBookmarks')),
        findsOneWidget,
      );
      await tester.pump(FactPage.noticeDuration);
      semantics.dispose();
    });

    testWidgets('scheitert es, springt das Zeichen zurück und sagt warum', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      for (final (SaveFactFailure failure, String text)
          in <(SaveFactFailure, String)>[
            (const SaveFactUnavailable(code: 'x'), 'fact.saveFailed'),
            (const SaveFactGone(code: 'x'), 'fact.saveGone'),
          ]) {
        await tester.pumpWidget(const SizedBox());
        await pumpFact(
          tester,
          fact: factFixture(),
          language: AppLanguage.en,
          savedOnServer: FakeSavedFactsRepository()
            ..onSet = (_) async => throw failure,
        );
        await tester.tap(find.byKey(FactPage.saveButtonKey));
        await tester.pump();
        await tester.pump();

        expect(labelled('fact.saveAria', AppLanguage.en), findsOneWidget);
        expect(find.text(stringsOf(AppLanguage.en).text(text)), findsOneWidget);
        await tester.pump(FactPage.noticeDuration);
      }
      semantics.dispose();
    });
  });

  group('Melden und Blockieren (P84)', () {
    Widget actions(Fact fact) =>
        Text('MODERATION ${fact.id.value} ${fact.isUserCreated}');

    testWidgets('unter einer veröffentlichten Geschichte, mit dem Fakt', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture().copyWith(isUserCreated: true),
        moderation: actions,
      );

      await tester.scrollUntilVisible(
        find.text('MODERATION 1 true'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('MODERATION 1 true'), findsOneWidget);
    });

    testWidgets('nicht an einem archivierten Fakt', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture().copyWith(isArchived: true),
        moderation: actions,
      );

      expect(
        find.textContaining('MODERATION', skipOffstage: false),
        findsNothing,
      );
    });
  });

  group('archiviert (P96, J79)', () {
    testWidgets('lesbar, mit Hinweis, ohne Teilen und ohne Merken', (
      tester,
    ) async {
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pumpFact(
        tester,
        fact: factFixture().copyWith(isArchived: true),
        sharer: sharer,
      );

      expect(find.text('Die Glyptothek'), findsOneWidget);
      expect(find.byKey(FactPage.archivedNoteKey), findsOneWidget);
      expect(find.text(stringsOf().text('fact.archivedNote')), findsOneWidget);
      // Ein geteilter Link führte auf eine Seite, die niemand sonst öffnen
      // kann, und `set_saved(true)` lehnt der Server ab.
      expect(find.byKey(FactPage.shareButtonKey), findsNothing);
      expect(find.byKey(FactPage.saveButtonKey), findsNothing);
      expect(find.byKey(FactPage.collectButtonKey), findsNothing);
    });

    testWidgets('englisch mit englischem Hinweis', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture().copyWith(isArchived: true),
        language: AppLanguage.en,
      );

      expect(
        find.text(stringsOf(AppLanguage.en).text('fact.archivedNote')),
        findsOneWidget,
      );
    });

    testWidgets('schon gemerkt: das Lesezeichen bleibt, zum Entfernen', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture().copyWith(isArchived: true),
        saved: const <FactId>[factId],
      );

      expect(find.byKey(FactPage.saveButtonKey), findsOneWidget);
    });

    testWidgets('ein veröffentlichter Fakt trägt keinen Hinweis', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture());

      expect(find.byKey(FactPage.archivedNoteKey), findsNothing);
      expect(find.byKey(FactPage.shareButtonKey), findsOneWidget);
      expect(find.byKey(FactPage.saveButtonKey), findsOneWidget);
    });
  });

  group('Teilen (P94, J49)', () {
    testWidgets('teilt Titel und Link auf die Website, auch als Gast', (
      tester,
    ) async {
      // Die PWA fragt vor dem Teilen nach keinem Konto
      // (`screen-fact.jsx:311-326`), und `pumpFact` ohne `savedOnServer` ist
      // ein Gast.
      final SemanticsHandle semantics = tester.ensureSemantics();
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pumpFact(tester, fact: factFixture(), sharer: sharer);
      expect(
        find.bySemanticsLabel(stringsOf().text('fact.shareAria')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(FactPage.shareButtonKey));
      await tester.pump();

      final ShareMessage message = sharer.shared.single;
      expect(message.text, 'FACT · Die Glyptothek');
      expect(message.link.toString(), 'https://www.fact-guide.com/fact/1');
      // Das iPad hängt das Menü an den Knopf, nicht an die Bildschirmmitte.
      expect(
        message.origin,
        tester.getRect(find.byKey(FactPage.shareButtonKey)),
      );
      // Ging das Menü auf, sagt die Akte nichts dazu.
      expect(find.byKey(FactPage.noticeKey), findsNothing);
      semantics.dispose();
    });

    testWidgets('englisch mit dem englischen Titel', (tester) async {
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pumpFact(
        tester,
        fact: factFixture(title: 'The Glyptothek'),
        language: AppLanguage.en,
        sharer: sharer,
      );

      await tester.tap(find.byKey(FactPage.shareButtonKey));
      await tester.pump();

      expect(sharer.shared.single.text, 'FACT · The Glyptothek');
    });

    testWidgets('ohne Titel nur der Markenname vor dem Link', (tester) async {
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pumpFact(
        tester,
        fact: factFixture(title: '  '),
        sharer: sharer,
      );

      await tester.tap(find.byKey(FactPage.shareButtonKey));
      await tester.pump();

      expect(
        sharer.shared.single.body,
        'FACT\nhttps://www.fact-guide.com/fact/1',
      );
    });

    testWidgets('ohne Teilen-Menü: Link kopiert', (tester) async {
      final FakeLinkSharer sharer = FakeLinkSharer(
        outcome: ShareOutcome.copied,
      );
      await pumpFact(tester, fact: factFixture(), sharer: sharer);

      await tester.tap(find.byKey(FactPage.shareButtonKey));
      await tester.pump();

      expect(find.text(stringsOf().text('fact.linkCopied')), findsOneWidget);
      await tester.pump(FactPage.noticeDuration);
      expect(find.byKey(FactPage.noticeKey), findsNothing);
    });

    testWidgets('geht gar nichts, steht der Link selbst da', (tester) async {
      // Wie die PWA, die dann `showToast(url)` zeigt: so kann man ihn
      // wenigstens abschreiben.
      final FakeLinkSharer sharer = FakeLinkSharer(
        outcome: ShareOutcome.failed,
      );
      await pumpFact(tester, fact: factFixture(), sharer: sharer);

      await tester.tap(find.byKey(FactPage.shareButtonKey));
      await tester.pump();

      expect(find.text('https://www.fact-guide.com/fact/1'), findsOneWidget);
      await tester.pump(FactPage.noticeDuration);
    });

    testWidgets('sitzt rechts neben dem Lesezeichen, wie in der Quelle', (
      tester,
    ) async {
      // `screen-fact.jsx:446-466`: Lesezeichen, dann Teilen, 8 Abstand.
      await pumpFact(tester, fact: factFixture());

      final Rect save = tester.getRect(find.byKey(FactPage.saveButtonKey));
      final Rect share = tester.getRect(find.byKey(FactPage.shareButtonKey));
      expect(share.size, const Size(44, 44));
      expect(share.top, save.top);
      expect(share.right, closeTo(390 - FactPage.navigationRowInset, 0.01));
      expect(share.left - save.right, closeTo(FactPage.navigationGap, 0.01));
    });
  });

  group('Der Lesekern steht', () {
    testWidgets('Barrierefreiheit (P20)', (tester) async {
      await pumpFact(tester, fact: factFixture());
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('Barrierefreiheit dunkel (J47)', (tester) async {
      await pumpFact(tester, fact: factFixture(), theme: FactTheme.dark());
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWithPicture(
      'die Bildzeile ist deckend weiß auf einer dunklen Unterlage',
      (tester) async {
        // Die Quelle: `rgba(255,255,255,0.4)` ohne Unterlage, 2,2 : 1 dort, wo
        // das Bild in den hellen Grund übergeht (J47).
        await pumpFact(
          tester,
          fact: factFixture(media: ownPicture, caption: 'Am Koenigsplatz'),
        );

        final Text caption = tester.widget<Text>(find.textContaining('[ '));
        expect(caption.style!.color, const Color(0xFFFFFFFF));
        expect(caption.style!.shadows, isNotEmpty);
        final DecoratedBox scrim = tester.widget<DecoratedBox>(
          find.ancestor(
            of: find.textContaining('[ '),
            matching: find.byKey(FactPage.heroCaptionScrimKey),
          ),
        );
        expect(
          (scrim.decoration as BoxDecoration).color,
          FactPage.heroCaptionScrim,
        );
      },
    );

    test('die Unterlage hält 4,5 : 1 auch über reinem Weiß', () {
      // Unter der Zeile liegt ein beliebiges Foto oder der helle Grund der
      // Aufblendung. Der schlechteste denkbare Grund ist Weiß.
      for (final Color worst in <Color>[
        const Color(0xFFFFFFFF),
        FactDetailPalette.light.background,
        FactDetailPalette.dark.background,
      ]) {
        expect(
          contrastRatioOf(
            const Color(0xFFFFFFFF),
            Color.alphaBlend(FactPage.heroCaptionScrim, worst),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    testWidgets('Titel, Kategorie, Ort und Fakttext erscheinen', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture());

      expect(find.text('Die Glyptothek'), findsOneWidget);
      // `t('cat.' + catKey)`, `:365`. "Architektur" wird auf `arch` abgebildet.
      expect(find.text(stringsOf().text('cat.arch')), findsOneWidget);
      expect(find.text('Glyptothek · Koenigsplatz'), findsWidgets);
      expect(inBody(find.textContaining('Napoleon gehoert.')), findsOneWidget);
    });

    testWidgets('das Kategorie-Zeichen und seine Farbe kommen vom Fakt', (
      tester,
    ) async {
      // Gegenprobe zu einer fest verdrahteten Kategorie: "Natur" ist grün mit
      // Trieb, "Architektur" blau mit Stadttor.
      await pumpFact(tester, fact: factFixture(category: 'nat'));

      // Einmal in der Kapsel, dazu das Zeichen auf der Münze im Kopf.
      expect(findSymbol(AppSymbols.sprout), findsNWidgets(2));
      final Text label = tester.widget<Text>(
        find.text(stringsOf().text('cat.nat')),
      );
      expect(
        label.style!.color,
        readableCategoryColor(
          FactCategory.nat,
          surface: Color.alphaBlend(
            FactCategory.nat.color.withAlpha(factCategoryChipFillAlpha),
            FactDetailPalette.light.background,
          ),
          ink: FactDetailPalette.light.ink,
        ),
      );
    });

    for (final (AppLanguage language, String name) in <(AppLanguage, String)>[
      (AppLanguage.de, 'Persönlichkeiten'),
      (AppLanguage.en, 'People'),
    ]) {
      testWidgets('E-81: ein Fakt über eine Person heißt $name und nicht '
          'Historisch, ${language.code}', (tester) async {
        await pumpFact(
          tester,
          fact: factFixture(category: 'pers'),
          language: language,
        );

        expect(find.text(name), findsOneWidget);
        expect(findSymbol(AppSymbols.bust), findsNWidgets(2));
        expect(findSymbol(AppSymbols.column), findsNothing);
        expect(
          find.text(AppStrings.of(language).text('cat.hist')),
          findsNothing,
        );
      });
    }

    testWidgets('eine unbekannte Kategorie zeigt den Namen vom Server', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(category: 'raumfahrt').copyWith(
          content: const FactText(title: 'Titel', category: 'Raumfahrt'),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Raumfahrt'), findsOneWidget);
      expect(findSymbol(AppSymbols.signpost), findsWidgets);
    });

    testWidgets('ohne Kennung und ohne Namen steht „Weitere“ da', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: const Fact(
          id: factId,
          content: FactText(title: 'Titel'),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Weitere'), findsOneWidget);
    });

    testWithPicture('der Hero trägt die Hero-Farben des Fakts', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          media: ownPicture,
          heroColors: const <String>['#4A3728', '#1E160E'],
        ),
      );

      final Iterable<DecoratedBox> boxes = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byKey(FactPage.heroKey),
              matching: find.byType(DecoratedBox),
            ),
          )
          .where((DecoratedBox box) {
            final BoxDecoration decoration = box.decoration as BoxDecoration;
            final Gradient? gradient = decoration.gradient;
            return gradient is LinearGradient &&
                gradient.colors.length == 2 &&
                gradient.colors.first.toARGB32() == 0xFF4A3728;
          });

      expect(boxes, hasLength(1));
      final LinearGradient gradient =
          ((boxes.single.decoration as BoxDecoration).gradient)!
              as LinearGradient;
      expect(gradient.colors.last.toARGB32(), 0xFF1E160E);
    });

    testWithPicture('ein unbrauchbarer Hero-Wert fällt auf den Datenbankwert', (
      tester,
    ) async {
      // `hero text[] default array['#2C3E50','#4A6741']`. Ein einzelner Wert
      // ließe `LinearGradient` werfen.
      await pumpFact(
        tester,
        fact: factFixture(
          media: ownPicture,
          heroColors: const <String>['nicht-hex'],
        ),
      );

      expect(tester.takeException(), isNull);
      final bool hasDefault = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .any((DecoratedBox box) {
            final Gradient? gradient =
                (box.decoration as BoxDecoration).gradient;
            return gradient is LinearGradient &&
                gradient.colors.length == 2 &&
                gradient.colors.first.toARGB32() == 0xFF2C3E50 &&
                gradient.colors.last.toARGB32() == 0xFF4A6741;
          });
      expect(hasDefault, isTrue);
    });
  });

  group('Die Zitat-Hochziffer', () {
    testWidgets('steht im Text und ist kleiner und rot', (tester) async {
      await pumpFact(tester, fact: factFixture());

      final Text citation = tester.widget<Text>(inBody(find.text('[1]')));
      expect(citation.style!.fontSize, 11);
      expect(citation.style!.color, FactDetailPalette.light.citation);
      expect(citation.style!.fontFamily, 'JetBrainsMono');
    });

    testWidgets('sie steht am Kopf der Zeile, nicht auf der Grundlinie', (
      tester,
    ) async {
      // `<sup>`. Der Absatz ist bewusst einzeilig, damit die Oberkante der
      // Ziffer mit der Oberkante des Absatzes vergleichbar ist. Säße sie auf
      // der Grundlinie, läge sie um Zeilenhöhe minus Zifferhöhe tiefer, bei
      // 15 Pixeln Schrift und Zeilenhöhe 1.65 also rund 15 Pixel.
      await pumpFact(tester, fact: factFixture(body: 'Kurz.[1]'));

      final Rect citation = tester.getRect(inBody(find.text('[1]')));
      final Rect paragraph = tester.getRect(
        inBody(find.textContaining('Kurz.')),
      );
      expect(paragraph.height, lessThan(30), reason: 'muss einzeilig sein');
      expect(citation.height, lessThan(paragraph.height));
      // Die Ziffer sitzt im oberen Drittel der Zeile. Auf der Grundlinie läge
      // ihre Oberkante um Zeilenhöhe minus Zifferhöhe tiefer, also unterhalb
      // dieser Schranke; gemessen sind es dort rund 15 Pixel gegen 3.
      expect(citation.top - paragraph.top, greaterThanOrEqualTo(0));
      expect(citation.top - paragraph.top, lessThan(paragraph.height / 3));
    });

    testWidgets('ein Tipp springt zur Quellenliste', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          // Die Hochziffer steht früh, damit sie antippbar ist; der Rest
          // schiebt die Quellenliste unter die Bildschirmkante.
          body:
              'Ein Satz mit Beleg.[1] '
              '${'Und danach noch viel Text, damit die Quellenliste weit '
                      'unterhalb der sichtbaren Flaeche zu liegen kommt. ' * 8}',
        ),
      );

      final Finder sources = find.byKey(FactPage.sourcesKey);
      final double viewportHeight = tester.view.physicalSize.height / 3;
      expect(
        tester.getRect(sources).top,
        greaterThan(viewportHeight),
        reason:
            'Die Liste muss vorher außerhalb liegen, sonst prüft der '
            'Sprung nichts.',
      );

      await tester.tap(inBody(find.text('[1]')));
      await tester.pumpAndSettle();

      final Rect after = tester.getRect(sources);
      // Vollständig sichtbar, nicht nur angeschnitten.
      expect(after.top, greaterThanOrEqualTo(-0.01));
      expect(after.bottom, lessThanOrEqualTo(viewportHeight + 0.01));
      // Dass die Liste **nicht** in der Mitte landet, ist kein Fehler: sie ist
      // das letzte Bauteil der Seite, weiter als bis zum Ende lässt sich nicht
      // scrollen, und `ensureVisible` klemmt dort. Die Zusicherung ist deshalb
      // "vollständig sichtbar" und nicht "zentriert".
    });

    testWidgets('bei reduzierter Bewegung ist die Quellenliste sofort da', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpFact(
        tester,
        fact: factFixture(
          body:
              'Ein Satz mit Beleg.[1] '
              '${'Und danach noch viel Text, damit die Quellenliste weit '
                      'unterhalb der sichtbaren Flaeche zu liegen kommt. ' * 8}',
        ),
      );

      await tester.tap(inBody(find.text('[1]')));
      await tester.pump();

      // Ein Bild und keine Fahrt über 300 Millisekunden (P98).
      expect(
        tester.getRect(find.byKey(FactPage.sourcesKey)).bottom,
        lessThanOrEqualTo(tester.view.physicalSize.height / 3 + 0.01),
      );
    });

    testWidgets('eine Ziffer über den Quellen hinaus ist jetzt ein Ziel', (
      tester,
    ) async {
      // **Eine Ziffer ohne eigene Quelle ist trotzdem ein Ziel.** Mit
      // `fact.sourceMissing` füllt die Liste bis zur höchsten Referenz auf
      // (`:472-475`): `[5]` neben zwei Quellen zeigt auf eine fünfte Zeile,
      // die es gibt.
      await pumpFact(
        tester,
        fact: factFixture(
          body: 'Erst ein Beleg[1] und dann ein Beleg ins Leere.[5]',
        ),
      );

      for (final String label in <String>['[1]', '[5]']) {
        expect(inBody(find.text(label)), findsOneWidget, reason: label);
        expect(
          find.ancestor(
            of: inBody(find.text(label)),
            matching: find.byType(GestureDetector),
          ),
          findsOneWidget,
          reason: label,
        );
      }
      // Und das Ziel ist wirklich da: fünf Zeilen, davon drei Platzhalter.
      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(
        find.descendant(
          of: card,
          matching: find.text(stringsOf().text('fact.sourceMissing')),
        ),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: card, matching: find.text('[5]')),
        findsOneWidget,
      );
    });

    testWidgets('ohne Quellenangabe steht die Ziffer auf einem Platzhalter', (
      tester,
    ) async {
      // `:459` greift nicht, `:473` füllt trotzdem, `:476` zeigt den Kasten,
      // weil die Liste eine Zeile hat. Auch das ist gegenüber dem Stand vom
      // Vormittag umgedreht: dort fehlte der Kasten ganz.
      await pumpFact(tester, fact: factFixture(source: null));

      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text(stringsOf().text('fact.sourceMissing')),
        ),
        findsOneWidget,
      );
      await tester.tap(inBody(find.text('[1]')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('Die Quellenliste', () {
    testWidgets('zeigt jede Quelle genau einmal und in ihrer Reihenfolge', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture());

      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Wikipedia')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Stadtarchiv Muenchen')),
        findsOneWidget,
      );
      // Die Nummern gehören zur Zeile und nicht zur Zierde: `[1]` steht über
      // `[2]`, und beide zeigen auf die Quelle daneben.
      expect(
        tester
            .getRect(find.descendant(of: card, matching: find.text('[1]')))
            .top,
        lessThan(
          tester
              .getRect(find.descendant(of: card, matching: find.text('[2]')))
              .top,
        ),
      );
      expect(
        tester
            .getRect(find.descendant(of: card, matching: find.text('[1]')))
            .top,
        closeTo(tester.getRect(find.text('Wikipedia')).top, 6),
      );
    });

    testWidgets('der Kasten trägt Kartenfläche und Rahmen', (tester) async {
      // `background: card2`, `border: 1px solid ${border}`, `:478`.
      await pumpFact(tester, fact: factFixture());

      final Container card = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(FactPage.sourcesKey),
              matching: find.byType(Container),
            )
            .first,
      );
      final BoxDecoration decoration = card.decoration! as BoxDecoration;
      expect(decoration.color, FactDetailPalette.light.card);
      expect(decoration.border!.top.color, FactDetailPalette.light.border);
    });

    testWidgets('die Überschrift steht in Großbuchstaben', (tester) async {
      await pumpFact(tester, fact: factFixture());

      expect(
        find.text(stringsOf().text('fact.sources').toUpperCase()),
        findsOneWidget,
      );
    });

    testWidgets('ohne Angabe und ohne Referenz fehlt der Kasten ganz', (
      tester,
    ) async {
      // `:476`: `if (list.length === 0) return null`. Der Fakttext muss
      // dafür seit der Auffüllung ohne Hochziffer sein, sonst entstünden
      // Platzhalterzeilen und der Kasten stünde da.
      await pumpFact(
        tester,
        fact: factFixture(source: '   ', body: 'Ein Satz ohne Beleg.'),
      );

      expect(find.byKey(FactPage.sourcesKey), findsNothing);
      expect(
        find.text(stringsOf().text('fact.sources').toUpperCase()),
        findsNothing,
      );
    });
  });

  group('Die Platzhalterzeilen', () {
    testWidgets('es entstehen genau so viele, wie zur Ziffer fehlen', (
      tester,
    ) async {
      // Zwei Angaben, höchste Referenz 4: zwei Platzhalter, nicht vier.
      await pumpFact(
        tester,
        fact: factFixture(body: 'Ein Satz[1] mit zwei Belegen.[4]'),
      );

      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(
        find.descendant(
          of: card,
          matching: find.text(stringsOf().text('fact.sourceMissing')),
        ),
        findsNWidgets(2),
      );
      // Vier Zeilen, nicht mehr: `[5]` gibt es nicht.
      expect(
        find.descendant(of: card, matching: find.text('[4]')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('[5]')),
        findsNothing,
      );
    });

    testWidgets('sie stehen hinter den echten Angaben', (tester) async {
      // `:473` hängt an, es schiebt nicht dazwischen. Sonst zeigte `[1]`
      // auf einen Platzhalter statt auf Wikipedia.
      await pumpFact(
        tester,
        fact: factFixture(body: 'Ein Satz mit drei Belegen.[3]'),
      );

      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(
        tester
            .getRect(
              find.descendant(of: card, matching: find.text('Wikipedia')),
            )
            .top,
        lessThan(
          tester
              .getRect(
                find.descendant(
                  of: card,
                  matching: find.text(stringsOf().text('fact.sourceMissing')),
                ),
              )
              .top,
        ),
      );
    });

    testWidgets('eine Auffüllzeile sieht anders aus als eine Angabe', (
      tester,
    ) async {
      // `color: q.missing ? ink3 : ink2` und `fontStyle: italic`, `:490`.
      // Ohne den Unterschied gäbe sich eine leere Zeile als Beleg aus.
      await pumpFact(
        tester,
        fact: factFixture(body: 'Ein Satz mit drei Belegen.[3]'),
      );

      final Text placeholder = tester.widget<Text>(
        find.descendant(
          of: find.byKey(FactPage.sourcesKey),
          matching: find.text(stringsOf().text('fact.sourceMissing')),
        ),
      );
      final Text real = tester.widget<Text>(
        find.descendant(
          of: find.byKey(FactPage.sourcesKey),
          matching: find.text('Wikipedia'),
        ),
      );

      expect(placeholder.style!.color, FactDetailPalette.light.ink3);
      expect(real.style!.color, FactDetailPalette.light.ink2);
      expect(placeholder.style!.fontStyle, FontStyle.italic);
      expect(real.style!.fontStyle, FontStyle.normal);
    });

    testWidgets('auf Englisch steht der englische Wortlaut da', (tester) async {
      // `:474` führt beide Sprachen wörtlich.
      await pumpFact(
        tester,
        fact: factFixture(body: 'Ein Satz mit drei Belegen.[3]'),
        language: AppLanguage.en,
      );

      expect(find.text('Source missing'), findsOneWidget);
      expect(find.text('Quelle fehlt'), findsNothing);
    });

    testWidgets('ein eingeklappter Absatz zählt schon mit', (tester) async {
      // `highestSourceRef` liest alle vier Textfelder und prüft weder
      // `showMore` noch `isRealProse`. Ohne das wüchse die Liste unter dem
      // Finger, sobald der Nutzer aufklappt.
      await pumpFact(
        tester,
        fact: factFixture(
          body: 'Erster Absatz mit einem Beleg.[1]',
          bodyExtra: 'Der zweite Absatz ist lang genug fuer den Filter.[3]',
        ),
      );

      final Finder card = find.byKey(FactPage.sourcesKey);
      expect(find.text(stringsOf().text('fact.showMore')), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('[3]')),
        findsOneWidget,
      );

      await tester.tap(find.text(stringsOf().text('fact.showMore')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: card, matching: find.text('[3]')),
        findsOneWidget,
        reason: 'die Liste darf beim Aufklappen nicht wachsen',
      );
    });
  });

  group('Das Aufklappen', () {
    testWidgets('ohne zweiten Absatz gibt es keinen Knopf', (tester) async {
      await pumpFact(tester, fact: factFixture(bodyExtra: null));

      expect(find.text(stringsOf().text('fact.showMore')), findsNothing);
    });

    testWidgets('ein Emotion-Tag in text2 ist kein zweiter Absatz', (
      tester,
    ) async {
      // `isRealProse`, `:44-48`.
      await pumpFact(tester, fact: factFixture(bodyExtra: 'Nachdenklichkeit'));

      expect(find.text(stringsOf().text('fact.showMore')), findsNothing);
      expect(find.text('Nachdenklichkeit'), findsNothing);
    });

    testWidgets('der Knopf zeigt mehr Text und verschwindet danach', (
      tester,
    ) async {
      const String extra =
          'Der zweite Absatz mit genug Text, um als Fließtext zu gelten.';
      await pumpFact(tester, fact: factFixture(bodyExtra: extra));

      final Finder button = find.text(stringsOf().text('fact.showMore'));
      expect(button, findsOneWidget);
      expect(find.textContaining(extra), findsNothing);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.textContaining(extra), findsOneWidget);
      expect(find.text(stringsOf().text('fact.showMore')), findsNothing);
    });

    testWidgets('text3 und text4 kommen nur mit, wenn sie Fließtext sind', (
      tester,
    ) async {
      const String extra = 'Der zweite Absatz ist lang genug fuer den Filter.';
      const String today = 'Der vierte Absatz ist ebenfalls lang genug dafuer.';
      await pumpFact(
        tester,
        fact: factFixture(
          bodyExtra: extra,
          // Zu kurz und ein Wort: fällt aus.
          bodyBackground: 'Staunen',
          bodyToday: today,
        ),
      );

      await tester.tap(find.text(stringsOf().text('fact.showMore')));
      await tester.pumpAndSettle();

      expect(find.textContaining(extra), findsOneWidget);
      expect(find.text('Staunen'), findsNothing);
      expect(find.textContaining(today), findsOneWidget);
    });

    testWidgets('der Knopf trägt die Kategoriefarbe', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          category: 'nat',
          bodyExtra: 'Der zweite Absatz mit genug Text fuer den Filter.',
        ),
      );

      final Text button = tester.widget<Text>(
        find.text(stringsOf().text('fact.showMore')),
      );
      expect(
        button.style!.color,
        readableCategoryColor(
          FactCategory.nat,
          surface: FactDetailPalette.light.background,
          ink: FactDetailPalette.light.ink,
        ),
      );
    });
  });

  group('Die Entfernungszeile', () {
    const FactCoordinates glyptothek = FactCoordinates(
      latitude: 48,
      longitude: 11,
    );

    DevicePosition fixAt(double latitude, double longitude) => DevicePosition(
      latitude: latitude,
      longitude: longitude,
      accuracyInMeters: 5,
      measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
    );

    testWidgets('mit Ortung steht die gerundete Entfernung in Metern da', (
      tester,
    ) async {
      // Unabhängig hergeleitet: ein Tausendstel Grad auf demselben Längengrad
      // ist eine Meridianstrecke, also `R · 0.001° in rad` =
      // 6371000 · 1.745329e-5 = 111.19 Meter. Gerundet 111.
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek),
        userPosition: fixAt(48.001, 11),
      );

      // Seit `d7474cf` mit Leerzeichen vor der Einheit, `sfFmtDist`
      // (`screen-fact.jsx:122-127`).
      expect(
        findSymbolText('111 m ${stringsOf().text('fact.away')}'),
        findsOneWidget,
      );
    });

    testWidgets('wer davorsteht, liest nicht „0 m entfernt“ (P121, E-560)', (
      tester,
    ) async {
      for (final double latitude in <double>[48, 48.00008]) {
        await pumpFact(
          tester,
          fact: factFixture(coordinates: glyptothek),
          userPosition: fixAt(latitude, 11),
        );
        expect(
          findSymbolText(stringsOf().text('map.cities.here')),
          findsOneWidget,
        );
        expect(
          find.textContaining(stringsOf().text('fact.away')),
          findsNothing,
        );
      }
    });

    testWidgets('gerundet wird und nicht abgeschnitten', (tester) async {
      // 0.0015° ergeben 166.8 Meter. Abschneiden ergäbe 166.
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek),
        userPosition: fixAt(48.0015, 11),
      );

      expect(
        findSymbolText('167 m ${stringsOf().text('fact.away')}'),
        findsOneWidget,
      );
    });

    testWidgets('Breite und Länge sind nicht vertauscht', (tester) async {
      // Vertauschte Werte ergäben aus 111 Metern rund 4000 Kilometer, und in
      // der Pille stünde eine siebenstellige Zahl.
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek),
        userPosition: fixAt(48.001, 11),
      );

      expect(find.textContaining('4'), findsNothing);
    });

    testWidgets('ohne Ortung fehlt die Pille, statt "null entfernt"', (
      tester,
    ) async {
      // `screen-fact.jsx:564-579`: die Entfernungspille steht nur mit GPS.
      // Bis P38 stand an ihrer Stelle `fact.gpsRequired`; den Satz sagt seit
      // P38 der gesperrte Knopf, und nur, solange es etwas zu sammeln gibt.
      await pumpFact(tester, fact: factFixture(coordinates: glyptothek));

      expect(findSymbol(AppSymbols.route), findsNothing);
      expect(find.textContaining(stringsOf().text('fact.away')), findsNothing);
      expect(find.textContaining('null'), findsNothing);
      expect(
        findSymbolText(stringsOf().text('fact.gpsRequired')),
        findsNothing,
      );
    });

    testWidgets('ohne Koordinate am Fakt ebenso', (tester) async {
      // `:143`, der Grund für die Prüfung: ohne sie stünde "NaNm" in der Pille.
      await pumpFact(
        tester,
        fact: factFixture(),
        userPosition: fixAt(48.001, 11),
      );

      expect(findSymbol(AppSymbols.route), findsNothing);
      expect(find.textContaining('NaN'), findsNothing);
    });

    testWidgets('ab 1000 Metern in Kilometern, deutsch mit Komma', (
      tester,
    ) async {
      // 0,011 Grad sind 1223 Meter.
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek),
        userPosition: fixAt(48.011, 11),
      );

      expect(
        findSymbolText('1,2 km ${stringsOf().text('fact.away')}'),
        findsOneWidget,
      );
    });

    testWidgets('englisch mit Punkt', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek),
        userPosition: fixAt(48.011, 11),
        language: AppLanguage.en,
      );

      expect(
        findSymbolText('1.2 km ${stringsOf(AppLanguage.en).text('fact.away')}'),
        findsOneWidget,
      );
    });

    testWithPicture('die Ortspille trägt Nadel und Ortsangabe', (tester) async {
      // Nur mit eigenem Bild, sonst steht der Ort im Kopf (J172).
      await pumpFact(tester, fact: factFixture(media: ownPicture));

      // In derselben Pille und nicht irgendwo auf der Seite: die Nadel steht
      // vorn und auf der Höhe der Ortsangabe.
      final Finder place = findSymbolText('Glyptothek · Koenigsplatz');
      final Finder pin = find.descendant(
        of: place,
        matching: findSymbol(AppSymbols.pin),
      );
      expect(pin, findsOneWidget);
      final Rect pinRect = tester.getRect(pin);
      final Rect placeRect = tester.getRect(place);
      expect(pinRect.left, closeTo(placeRect.left, 1));
      expect(placeRect.center.dy, closeTo(pinRect.center.dy, 4));
    });

    testWidgets('ohne Ort entfällt die Ortspille statt "Passau" zu zeigen', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(place: null));

      expect(find.text('Passau'), findsNothing);
      expect(findSymbol(AppSymbols.pin), findsNothing);
    });
  });

  group('Das Medienbild', () {
    testWidgets('ohne hint_media gibt es kein Bild', (tester) async {
      await pumpFact(tester, fact: factFixture());

      expect(find.byKey(FactPage.heroImageKey), findsNothing);
    });

    testWithPicture('mit hint_media steht die Vorschau-Adresse im Bild', (
      tester,
    ) async {
      // `hintMedia?.thumb_url || hintMedia?.url`, `:230`.
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            imageUrl: 'https://example.invalid/voll.jpg',
            thumbnailUrl: 'https://example.invalid/klein.jpg',
            caption: 'Glyptothek um 1900',
            sourceUrl: 'https://example.invalid/seite',
            attribution: 'Wikimedia Commons',
          ),
        ),
      );

      final Image image = tester.widget<Image>(
        find.byKey(FactPage.heroImageKey),
      );
      expect(
        (image.image as NetworkImage).url,
        'https://example.invalid/klein.jpg',
      );
      expect(image.fit, BoxFit.cover);
      // `objectPosition: 'center 25%'`.
      expect(image.alignment, const Alignment(0, -0.5));
    });

    testWithPicture('die Bildbeschreibung steht in Klammern und in Versalien', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            thumbnailUrl: 'https://example.invalid/klein.jpg',
            caption: 'Glyptothek um 1900',
          ),
        ),
      );

      expect(find.text('[ GLYPTOTHEK UM 1900 ]'), findsOneWidget);
    });

    for (final (AppLanguage language, String line, String seen)
        in <(AppLanguage, String, String)>[
          (AppLanguage.de, '[ DAS TOR ]', 'Ein Tor mit Turm'),
          (AppLanguage.en, '[ THE GATE ]', 'A gate with a tower'),
        ]) {
      testWithPicture('Zeile und Beschreibung in der Sprache der App (E-542), '
          '${language.code}', (tester) async {
        await pumpFact(
          tester,
          language: language,
          fact: factFixture(
            caption: 'Am Koenigsplatz',
            media: ownPicture.copyWith(
              texts: const <String, PlacePictureText>{
                'de': PlacePictureText(
                  altText: 'Ein Tor mit Turm',
                  caption: 'Das Tor',
                ),
                'en': PlacePictureText(
                  altText: 'A gate with a tower',
                  caption: 'The gate',
                ),
              },
            ),
          ),
        );

        expect(find.text(line), findsOneWidget);
        expect(find.textContaining('KOENIGSPLATZ'), findsNothing);
        expect(find.bySemanticsLabel(seen), findsOneWidget);
      });
    }

    testWithPicture('ohne Bildbeschreibung steht die Bildunterschrift da', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(media: ownPicture, caption: 'Am Koenigsplatz'),
      );

      expect(find.text('[ AM KOENIGSPLATZ ]'), findsOneWidget);
    });

    testWidgets('ohne Bild gehört die Bildunterschrift zu nichts', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(caption: 'Am Koenigsplatz'));

      expect(find.textContaining('[ '), findsNothing);
      expect(find.textContaining('KOENIGSPLATZ'), findsNothing);
    });

    testWithPicture('N7: ein Bild ohne Angaben bekommt keine erfundenen', (
      tester,
    ) async {
      // Die PWA schreibt „Historisches Foto“ unter jedes Bild ohne
      // Unterschrift, auch unter eines von gestern.
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            thumbnailUrl: 'https://example.invalid/k.jpg',
            attribution: 'Wikimedia Commons',
          ),
        ),
      );

      expect(find.byKey(FactPage.heroImageKey), findsOneWidget);
      expect(find.textContaining('[ '), findsNothing);
      expect(find.textContaining('Wikimedia'), findsNothing);
      expect(find.textContaining('©'), findsNothing);
    });

    testWithPicture(
      'die Klammern der Pipeline fallen weg, der Ort steht einmal',
      (tester) async {
        // Die Pipeline schreibt die Unterschrift schon als „[ Ort ]".
        await pumpFact(
          tester,
          fact: factFixture(
            media: ownPicture,
            caption: '[ glyptothek · koenigsplatz ]',
          ),
        );

        expect(find.textContaining('KOENIGSPLATZ'), findsNothing);
        expect(findSymbolText('Glyptothek · Koenigsplatz'), findsOneWidget);
      },
    );

    testWithPicture('ohne Ort und Unterschrift gibt es keine Zeile', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(place: null, media: ownPicture));

      expect(find.textContaining('[ '), findsNothing);
    });

    testWithPicture('Urheber und Lizenz stehen am Bild, ohne ©', (
      tester,
    ) async {
      // E-410: die PWA schreibt „© Wikimedia Commons“ und keine Lizenz.
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            thumbnailUrl: 'https://example.invalid/klein.jpg',
            attribution: 'Erika Beispiel',
            license: 'CC BY-SA 4.0',
            sourceUrl: 'https://commons.wikimedia.org/wiki/File:X.jpg',
          ),
        ),
      );

      expect(find.textContaining('©'), findsNothing);
      await tester.tap(find.text('Erika Beispiel · CC BY-SA 4.0'));
      await tester.pumpAndSettle();
      expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);
      expect(find.text('Quelle: Wikimedia Commons'), findsOneWidget);
    });

    testWithPicture('ohne Angaben steht kein Schild da', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          media: const FactMedia(
            thumbnailUrl: 'https://example.invalid/klein.jpg',
          ),
        ),
      );

      expect(find.text('Bildnachweis'), findsNothing);
    });
  });

  group('Die drei Zustände', () {
    testWidgets('ohne Fakt erscheint die Nicht-gefunden-Meldung', (
      tester,
    ) async {
      await pumpFact(tester);

      expect(find.text(stringsOf().text('fact.notFound')), findsOneWidget);
      expect(find.byKey(FactPage.heroKey), findsNothing);
      expect(find.byKey(FactPage.sheetKey), findsNothing);
    });

    testWidgets('während des Ladens steht dort nichts Falsches', (
      tester,
    ) async {
      await pumpFact(tester, loading: true, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(stringsOf().text('fact.notFound')), findsNothing);
    });

    testWidgets('der Zurück-Knopf führt auf die Karte', (tester) async {
      final GoRouter router = await pumpFact(tester, fact: factFixture());
      expect(router.state.uri.toString(), '/map/fact/1');

      await tester.tap(find.byKey(FactPage.backButtonKey));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/map');
      expect(find.text('KARTE'), findsOneWidget);
    });
  });

  group('Der Wechsel des Fakts', () {
    testWidgets('klappt den Text wieder ein', (tester) async {
      // `React.useEffect(..., [factId])`, `:90-100`. Ohne den Rücksetzer
      // stünde die Akte des nächsten Fakts sofort aufgeklappt da, wenn
      // dieselbe Seite mit einer anderen Kennung neu gebaut wird.
      useSurface(tester);
      const String extra = 'Der zweite Absatz mit genug Text fuer den Filter.';
      Widget page(FactId id) => ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          factByIdProvider(const FactId(1)).overrideWith(
            (Ref ref) => Fact(
              id: const FactId(1),
              content: const FactText(
                title: 'Erster',
                body: 'Erster Text.',
                bodyExtra: extra,
              ),
            ),
          ),
          factByIdProvider(const FactId(2)).overrideWith(
            (Ref ref) => Fact(
              id: const FactId(2),
              content: const FactText(
                title: 'Zweiter',
                body: 'Zweiter Text.',
                bodyExtra: extra,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            // Derselbe Schlüssel: nur so behält der State seinen Platz und
            // `didUpdateWidget` läuft überhaupt.
            body: FactPage(
              key: const ValueKey<String>('akte'),
              factId: id,
              // Vor Ort, damit der ganze Text lesbar ist und der Knopf
              // überhaupt erscheint.
              collectGate: FactCollectGate.collectable,
              collectReward: testReward,
              onCollect: () {},
            ),
          ),
        ),
      );

      await tester.pumpWidget(page(const FactId(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(stringsOf().text('fact.showMore')));
      await tester.pumpAndSettle();
      expect(find.textContaining(extra), findsOneWidget);

      await tester.pumpWidget(page(const FactId(2)));
      await tester.pumpAndSettle();

      expect(find.text('Zweiter'), findsOneWidget);
      expect(find.textContaining(extra), findsNothing);
      expect(find.text(stringsOf().text('fact.showMore')), findsOneWidget);
    });
  });

  group('Was hier nicht steht', () {
    testWidgets('keine Kommentare, und Teilen nur einmal oben', (tester) async {
      // Sammeln und Vorlesen prüft dieser Test nicht; die Zusicherungen zum
      // Sammeln stehen in der Gruppe „Ehrliche Münzanzeige". Teilen gibt es
      // seit P94 als Knopf oben rechts, siehe die Gruppe „Teilen“; die alte
      // Emoji-Leiste der Quelle bleibt draußen.
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpFact(tester, fact: factFixture());

      final AppStrings strings = stringsOf();
      for (final String key in <String>['fact.comments', 'fact.addComment']) {
        expect(
          find.textContaining(strings.text(key)),
          findsNothing,
          reason: key,
        );
      }
      expect(find.text('📤'), findsNothing);
      expect(find.text('🔖'), findsNothing);
      expect(find.text('🏷️'), findsNothing);
      expect(
        find.bySemanticsLabel(strings.text('fact.shareAria')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  for (final bool collected in <bool>[true, false]) {
    testWidgets('Rätsel stehen da, sobald der Fakt gesammelt ist: $collected', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: collected,
        puzzles: const Text('Rätsel hier'),
      );
      expect(
        find.text('Rätsel hier', skipOffstage: false),
        collected ? findsOneWidget : findsNothing,
      );
    });
  }

  group('Der Vorlesen-Knopf', () {
    // `screen-fact.jsx:543-562`, seit `d7474cf` beschriftet und unter dem
    // Titel. Drei Zweige: anhalten, fortsetzen, von vorn.

    testWidgets('steht beschriftet unter dem Titel', (tester) async {
      await pumpFact(tester, fact: factFixture());

      final Finder button = find.byKey(FactPage.listenKey);
      expect(button, findsOneWidget);
      expect(
        find.descendant(
          of: button,
          matching: findSymbol(AppSymbols.headphones),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: button,
          matching: find.text(stringsOf().text('audio.listen')),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(button).top,
        greaterThan(tester.getRect(find.text('Die Glyptothek')).bottom),
      );
      // Mindesthöhe 44 aus der Quelle, `minHeight: 44`.
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      expect(
        find.bySemanticsLabel(stringsOf().text('audio.listenAria')),
        findsOneWidget,
      );
    });

    testWidgets('auf Englisch heißt er Listen', (tester) async {
      await pumpFact(tester, fact: factFixture(), language: AppLanguage.en);

      expect(find.text('Listen'), findsOneWidget);
    });

    testWidgets('für den fernen Fakt liest er nur den Anfang', (tester) async {
      // G15, `audio-player.jsx:54-68`: Titel, erster Absatz, dann „Den Rest
      // hörst du vor Ort." Sonst läse der Knopf vom Sofa aus vor, was der
      // Bildschirm mit Absicht verbirgt.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Titel',
          body: 'Erster Absatz',
          bodyExtra: 'Der geheime zweite Absatz mit genug Text darin.',
        ),
        collected: false,
        gate: FactCollectGate.tooFar,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>[
        'Titel. Erster Absatz. ${stringsOf().text('audio.teaserRest')}|de-DE',
      ]);
    });

    testWidgets('auch beim Vorlesen von selbst', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Titel',
          body: 'Erster Absatz',
          bodyExtra: 'Der geheime zweite Absatz mit genug Text darin.',
        ),
        collected: false,
        speech: speech,
        audioMode: true,
      );

      expect(speech.spoken.single, isNot(contains('geheime')));
    });

    testWidgets('ein Tipp schickt die Vorlesefassung an den Dienst', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Die Glyptothek',
          body: 'Ein Satz [1] mit Quelle.',
        ),
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      // Titel und Text mit '. ' verbunden, und **ohne** die Hochziffer.
      expect(speech.spoken, <String>[
        'Die Glyptothek. Ein Satz mit Quelle.|de-DE',
      ]);
    });

    testWidgets('auf Englisch mit englischer Fassung: englisch, en-GB', (
      tester,
    ) async {
      // `audio-player.jsx:18`, `58c6f05`: britisches Englisch.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(title: 'Titel', body: 'Text').copyWith(
          translations: const <String, FactText>{
            'en': FactText(title: 'Title', body: 'Text in English'),
          },
        ),
        language: AppLanguage.en,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>['Title. Text in English|en-GB']);
    });

    testWidgets('ein deutscher Fakt in der englischen App: deutsche Stimme', (
      tester,
    ) async {
      // P39 und `68566b7`: sonst liest eine englische Stimme deutschen Text.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(title: 'Die Glyptothek', body: 'Ein Museum'),
        language: AppLanguage.en,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>['Die Glyptothek. Ein Museum|de-DE']);
    });

    testWidgets('nur ein englischer Titel macht keinen englischen Vortrag', (
      tester,
    ) async {
      // Die Quelle prüft nur den Titel und liest dann deutschen Text mit
      // englischer Stimme (E-88).
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(title: 'Die Glyptothek', body: 'Ein Museum').copyWith(
          translations: const <String, FactText>{
            'en': FactText(title: 'The Glyptothek'),
          },
        ),
        language: AppLanguage.en,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken, <String>['Die Glyptothek. Ein Museum|de-DE']);
    });

    testWidgets('der deutsche Anreißer endet mit dem deutschen Hinweis', (
      tester,
    ) async {
      // `t('audio.teaserRest', lang)` mit `lang = currentLang`, also
      // Deutsch, `audio-player.jsx:63`. Ein englischer Satz am Ende eines
      // deutschen Vortrags spräche die deutsche Stimme.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Titel',
          body: 'Erster Absatz',
          bodyExtra: 'Der geheime zweite Absatz mit genug Text darin.',
        ),
        language: AppLanguage.en,
        collected: false,
        gate: FactCollectGate.tooFar,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      final String rest = stringsOf(AppLanguage.de).text('audio.teaserRest');
      expect(speech.spoken, <String>['Titel. Erster Absatz. $rest|de-DE']);
    });

    testWidgets('der englische Anreißer endet mit dem englischen Hinweis', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(title: 'Titel', body: 'Erster Absatz').copyWith(
          translations: const <String, FactText>{
            'en': FactText(
              title: 'Title',
              body: 'First paragraph',
              bodyExtra: 'The secret second paragraph with enough text.',
            ),
          },
        ),
        language: AppLanguage.en,
        collected: false,
        gate: FactCollectGate.tooFar,
        speech: speech,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      final String rest = stringsOf(AppLanguage.en).text('audio.teaserRest');
      expect(speech.spoken, <String>['Title. First paragraph. $rest|en-GB']);
    });

    testWidgets('während des Vortrags zeigt er die Pause', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(tester, fact: factFixture(), speech: speech);

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(findSymbol(PlaySymbols.pause), findsOneWidget);
      expect(findSymbol(AppSymbols.headphones), findsNothing);
      expect(find.text(stringsOf().text('audio.listenPause')), findsOneWidget);
      // E-617: weiß auf der Kategoriefarbe war zu schwach, bei Mythen 4,0.
      final Text pause = tester.widget<Text>(
        find.text(stringsOf().text('audio.listenPause')),
      );
      final Container button = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(FactPage.listenKey),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        contrastBetween(
          pause.style!.color!,
          (button.decoration! as BoxDecoration).color!,
        ),
        greaterThanOrEqualTo(readableTextContrast),
      );
    });

    testWidgets('ein zweiter Tipp hält an', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(tester, fact: factFixture(), speech: speech);
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.commands, <String>['pause']);
    });

    testWidgets('nach dem Anhalten setzt der dritte Tipp fort', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(tester, fact: factFixture(), speech: speech);
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();
      speech.emit(SpeechState.paused);
      // **Zweimal gepumpt**, und das ist gemessen: ein
      // Broadcast-Strom liefert sein Ereignis in einem Mikrotask,
      // `pump()` leert die Mikrotasks vor dem Bild, und der
      // Neuaufbau braucht deshalb ein zweites. Dieselbe Falle
      // steht in `fact_collect_overlay_test.dart` beschrieben.
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      // **Fortsetzen und nicht von vorn**, das ist der mittlere Zweig der
      // Quelle. Ohne ihn begänne der Vortrag nach jeder Pause neu.
      expect(speech.commands, <String>['resume']);
      expect(speech.spoken, hasLength(1));
    });

    testWidgets('nach dem Anhalten heißt er Weiter', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(tester, fact: factFixture(), speech: speech);
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();
      speech.emit(SpeechState.paused);
      await tester.pump();
      await tester.pump();

      expect(find.text(stringsOf().text('audio.listenResume')), findsOneWidget);
    });

    testWidgets('nach dem Ende beginnt der nächste Tipp von vorn', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(tester, fact: factFixture(), speech: speech);
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();
      speech.emit(SpeechState.idle);
      await tester.pump();
      await tester.pump();

      expect(findSymbol(AppSymbols.headphones), findsOneWidget);
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken, hasLength(2));
      expect(speech.commands, isEmpty);
    });
  });

  group('Vorlesen und die Akte (P131b)', () {
    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(FactPage)));

    testWidgets('das Verlassen der Akte beendet den Vortrag nicht', (
      tester,
    ) async {
      // Bis P131b tat es das (P39), weil es keinen Mini-Player gab.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      final GoRouter router = await pumpFact(
        tester,
        fact: factFixture(),
        speech: speech,
      );
      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      router.go('/map');
      await tester.pumpAndSettle();

      expect(find.text('KARTE'), findsOneWidget);
      expect(speech.commands, isEmpty);
    });

    testWidgets('zurück zur laufenden Geschichte liest nicht von vorn', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      final GoRouter router = await pumpFact(
        tester,
        fact: factFixture(),
        speech: speech,
        audioMode: true,
      );
      expect(speech.spoken, hasLength(1));

      router.go('/map');
      await tester.pumpAndSettle();
      router.go('/map/fact/${factId.value}');
      await tester.pumpAndSettle();

      expect(find.byType(FactPage), findsOneWidget);
      expect(speech.spoken, hasLength(1));
      expect(speech.commands, isEmpty);
    });

    testWidgets('eine andere laufende Geschichte endet beim Öffnen', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      final GoRouter router = await pumpFact(
        tester,
        fact: factFixture(),
        speech: speech,
      );
      final ProviderContainer container = containerOf(tester);
      router.go('/map');
      await tester.pumpAndSettle();
      await container
          .read(factSpeechProvider.notifier)
          .read(
            const Fact(
              id: FactId(99),
              content: FactText(title: 'Anderer'),
            ),
            whole: true,
          );

      router.go('/map/fact/${factId.value}');
      await tester.pumpAndSettle();

      expect(speech.commands, <String>['stop']);
      expect(container.read(factSpeechProvider).isOpen, isFalse);
    });

    testWidgets('ein Sprachwechsel liest nur vor, was gerade läuft', (
      tester,
    ) async {
      // Die Akte bleibt im Karten-Reiter offen, während jemand im Profil die
      // Sprache wechselt. Vorher begann sie dann von selbst zu sprechen.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(),
        speech: speech,
        audioMode: true,
      );
      final ProviderContainer container = containerOf(tester);
      final AppLanguageNotifier language = container.read(
        appLanguageProvider.notifier,
      );

      await language.select(AppLanguage.en);
      await tester.pumpAndSettle();
      expect(speech.spoken, hasLength(2));

      speech.emit(SpeechState.finished);
      await tester.pumpAndSettle();
      await language.select(AppLanguage.de);
      await tester.pumpAndSettle();
      expect(speech.spoken, hasLength(2));
    });
  });

  group('Vorlesen von selbst, wenn der Audio-Modus an ist', () {
    // `screen-fact.jsx:119-123`.

    testWidgets('mit Audio-Modus liest die Akte beim Öffnen vor', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);

      await pumpFact(
        tester,
        fact: factFixture(title: 'Die Glyptothek', body: null),
        speech: speech,
        audioMode: true,
      );

      expect(speech.spoken, <String>['Die Glyptothek|de-DE']);
    });

    testWidgets('ohne Audio-Modus bleibt es still', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);

      await pumpFact(tester, fact: factFixture(), speech: speech);

      expect(speech.spoken, isEmpty);
    });

    testWidgets('und zwar genau einmal, auch wenn der Fakt neu kommt', (
      tester,
    ) async {
      // **Dieser Test hat den Fall zuerst nie ausgelöst**, und eine Mutation
      // hat es gezeigt: den Vermerk `_autoSpokenFor` zu entfernen brach ihn
      // nicht. Der Grund war der Aufbau. Der Fakt-Provider ist im Test mit
      // einem festen Wert überschrieben, meldet also **einmal**, und dann
      // liest die Seite mit und ohne Vermerk genau einmal vor. Zwei zusätzliche
      // `pump()` ändern daran nichts, sie erzeugen keine neue Meldung.
      //
      // Der echte Fall ist eine **zweite** Meldung desselben Providers, und
      // die gibt es: jedes `invalidate` und jeder Wiederholversuch nach einem
      // Fehlschlag setzt ihn zurück auf `AsyncLoading` und danach wieder auf
      // Daten. Ohne Vermerk läse die Akte dann jedes Mal von vorn los,
      // mitten im Satz.
      //
      // Muster 5 aus dem Blindheitskatalog, in seiner teuersten Form: der
      // Test behauptete „genau einmal" und stellte die Bedingung nicht her,
      // unter der „mehrmals" überhaupt möglich ist.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(),
        speech: speech,
        audioMode: true,
        asyncFact: true,
      );
      expect(speech.spoken, hasLength(1));

      ProviderScope.containerOf(
        tester.element(find.byType(FactPage)),
      ).invalidate(factByIdProvider(factId));
      await tester.pumpAndSettle();

      expect(speech.spoken, hasLength(1));
    });

    testWidgets('ohne geladenen Fakt passiert nichts', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);

      await pumpFact(
        tester,
        loading: true,
        speech: speech,
        audioMode: true,
        settle: false,
      );

      expect(speech.spoken, isEmpty);
    });

    testWidgets('ohne jeden Text bleibt es still', (tester) async {
      // Der Fakt ist geladen, hat aber weder Titel noch Text. Die Quelle
      // schickt in diesem Fall `undefined` an den Sprecher.
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);

      await pumpFact(
        tester,
        fact: factFixture(title: '', body: null),
        speech: speech,
        audioMode: true,
      );

      expect(speech.spoken, <String>['|de-DE']);
      // Der Dienst selbst verwirft den leeren Text, geprüft in
      // `flutter_tts_speech_service_test.dart`. Hier steht nur, dass die
      // Seite keinen erfundenen Text daraus macht.
    });
  });

  group('Mehr und weniger', () {
    // `screen-fact.jsx:610-616`, seit `d7474cf` mit „Weniger anzeigen".
    const String extra = 'Der zweite Absatz mit genug Text fuer den Filter.';

    testWidgets('aufgeklappt steht „Weniger anzeigen" darunter', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(bodyExtra: extra));
      await tapShowMore(tester);

      final Finder less = find.text(stringsOf().text('fact.showLess'));
      expect(less, findsOneWidget);
      expect(
        tester.getRect(less).top,
        greaterThan(tester.getRect(find.textContaining(extra)).bottom),
      );
    });

    testWidgets('ein Tipp darauf klappt wieder ein', (tester) async {
      await pumpFact(tester, fact: factFixture(bodyExtra: extra));
      await tapShowMore(tester);

      final Finder less = find.text(stringsOf().text('fact.showLess'));
      await tester.ensureVisible(less);
      await tester.pumpAndSettle();
      await tester.tap(less);
      await tester.pumpAndSettle();

      expect(find.textContaining(extra), findsNothing);
      expect(find.text(stringsOf().text('fact.showLess')), findsNothing);
      expect(find.text(stringsOf().text('fact.showMore')), findsOneWidget);
    });

    testWidgets('beide Knöpfe sind mindestens 44 hoch', (tester) async {
      await pumpFact(tester, fact: factFixture(bodyExtra: extra));
      expect(
        tester.getSize(find.byKey(FactPage.moreToggleKey)).height,
        greaterThanOrEqualTo(44),
      );
      await tapShowMore(tester);
      expect(
        tester.getSize(find.byKey(FactPage.moreToggleKey)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('englisch', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        language: AppLanguage.en,
      );

      expect(find.text('Show more'), findsOneWidget);
    });
  });

  group('Der ferne Fakt zeigt den ersten Absatz', () {
    // `screen-fact.jsx:256-262` und `:593-609`: gesammelt oder vor Ort
    // heißt volle Akte, sonst Titel, Ort, Entfernung, erster Absatz und
    // die Hinweiskarte.
    const String extra = 'Der geheime zweite Absatz mit genug Text darin.';
    const String today = 'Der geheime vierte Absatz mit genug Text darin.';
    const FactCoordinates glyptothek = FactCoordinates(
      latitude: 48,
      longitude: 11,
    );
    final DevicePosition away = DevicePosition(
      latitude: 48.001,
      longitude: 11,
      accuracyInMeters: 5,
      measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
    );

    testWidgets('fern und ungesammelt: nur der erste Absatz', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          coordinates: glyptothek,
          bodyExtra: extra,
          bodyToday: today,
        ),
        userPosition: away,
        collected: false,
        gate: FactCollectGate.tooFar,
      );

      expect(inBody(find.textContaining('Napoleon')), findsOneWidget);
      expect(find.textContaining('geheime'), findsNothing);
      expect(find.text(stringsOf().text('fact.showMore')), findsNothing);
      final Finder note = find.byKey(FactPage.teaserNoteKey);
      expect(note, findsOneWidget);
      expect(
        find.descendant(
          of: note,
          matching: find.text(stringsOf().text('fact.teaserRest')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: note, matching: find.text('Noch 111 m entfernt.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: note, matching: findSymbol(AppSymbols.route)),
        findsOneWidget,
      );
    });

    testWidgets('ohne Ortung: erster Absatz und der Satz zum Standort', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        collected: false,
      );

      expect(find.textContaining('geheime'), findsNothing);
      final Finder note = find.byKey(FactPage.teaserNoteKey);
      expect(
        find.descendant(
          of: note,
          matching: find.text(stringsOf().text('fact.teaserNoGps')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: note, matching: findSymbol(AppSymbols.pin)),
        findsOneWidget,
      );
    });

    testWidgets('ohne weitere Absätze sagt die Karte, wo gesammelt wird', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: 'Staunen'),
        collected: false,
        gate: FactCollectGate.tooFar,
        userPosition: away,
      );

      expect(find.text(stringsOf().text('fact.teaserCollect')), findsOneWidget);
      expect(find.text(stringsOf().text('fact.teaserRest')), findsNothing);
    });

    testWidgets('gesammelt liest man alles, auch ohne Ortung', (tester) async {
      await pumpFact(tester, fact: factFixture(bodyExtra: extra));

      expect(find.byKey(FactPage.teaserNoteKey), findsNothing);
      await tapShowMore(tester);
      expect(find.textContaining('geheime'), findsOneWidget);
    });

    for (final FactCollectGate gate in <FactCollectGate>[
      FactCollectGate.collectable,
      FactCollectGate.gpsTooInaccurate,
      FactCollectGate.tooFast,
    ]) {
      testWidgets('vor Ort (${gate.name}) liest man alles, ungesammelt', (
        tester,
      ) async {
        await pumpFact(
          tester,
          fact: factFixture(bodyExtra: extra),
          collected: false,
          gate: gate,
        );

        expect(find.byKey(FactPage.teaserNoteKey), findsNothing);
        await tapShowMore(tester);
        expect(find.textContaining('geheime'), findsOneWidget);
      });
    }

    testWidgets('englisch', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek, bodyExtra: extra),
        userPosition: away,
        collected: false,
        gate: FactCollectGate.tooFar,
        language: AppLanguage.en,
      );

      expect(
        find.text('You can read the rest once you’re there.'),
        findsOneWidget,
      );
      expect(find.text('111 m to go.'), findsOneWidget);
    });
  });

  group('Überall lesen (Schalter read-anywhere)', () {
    // Entscheidung vom 25.12.2026: jede Geschichte ist überall ganz zu lesen,
    // eingesammelt wird weiter nur vor Ort. Ohne den Schalter bleibt alles,
    // wie die Gruppe darüber es festhält.
    const String extra = 'Der geheime zweite Absatz mit genug Text darin.';
    const String today = 'Der geheime vierte Absatz mit genug Text darin.';
    const FactCoordinates glyptothek = FactCoordinates(
      latitude: 48,
      longitude: 11,
    );
    final DevicePosition away = DevicePosition(
      latitude: 48.001,
      longitude: 11,
      accuracyInMeters: 5,
      measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
    );

    testWidgets('aus: fern steht weiter nur der erste Absatz', (tester) async {
      int calls = 0;
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek, bodyExtra: extra),
        userPosition: away,
        collected: false,
        gate: FactCollectGate.tooFar,
        onCollect: () => calls++,
        conversation: (_) => const Text('GESPRÄCH'),
      );

      expect(inBody(find.textContaining('Napoleon')), findsOneWidget);
      expect(find.textContaining('geheime'), findsNothing);
      expect(find.text(stringsOf().text('fact.showMore')), findsNothing);
      expect(find.text(stringsOf().text('fact.teaserRest')), findsOneWidget);
      expect(find.text('GESPRÄCH'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(FactPage.collectButtonKey),
          matching: find.text('Noch 111 m · Hinlaufen'),
        ),
        findsOneWidget,
      );
      expect(calls, 0);
    });

    testWidgets(
      'an: fern steht der ganze Text, gesammelt wird trotzdem nicht',
      (tester) async {
        int calls = 0;
        final GoRouter router = await pumpFact(
          tester,
          fact: factFixture(
            coordinates: glyptothek,
            bodyExtra: extra,
            bodyToday: today,
          ),
          userPosition: away,
          collected: false,
          gate: FactCollectGate.tooFar,
          onCollect: () => calls++,
          readableAnywhere: true,
        );

        expect(inBody(find.textContaining('Napoleon')), findsOneWidget);
        await tapShowMore(tester);
        expect(inBody(find.textContaining('zweite Absatz')), findsOneWidget);
        expect(inBody(find.textContaining('vierte Absatz')), findsOneWidget);
        // Der Satz „Den Rest liest du vor Ort.“ stimmte jetzt nicht mehr.
        expect(find.text(stringsOf().text('fact.teaserRest')), findsNothing);
        // Nichts sagt, die Geschichte sei schon im Reisebuch.
        expect(find.byKey(FactPage.discoveredKey), findsNothing);

        // Der Knopf unten bleibt der des fernen Fakts und sammelt nicht.
        final Finder button = find.byKey(FactPage.collectButtonKey);
        expect(
          find.descendant(
            of: button,
            matching: find.text('Noch 111 m · Hinlaufen'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('+37'), findsNothing);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(router.state.uri.toString(), '/map');
      },
    );

    testWidgets('an: die Hinweiskarte sagt, wo gesammelt wird, und wie weit '
        'es ist', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek, bodyExtra: extra),
        userPosition: away,
        collected: false,
        gate: FactCollectGate.tooFar,
        readableAnywhere: true,
      );

      final Finder note = find.byKey(FactPage.teaserNoteKey);
      expect(note, findsOneWidget);
      expect(
        find.descendant(
          of: note,
          matching: find.text(stringsOf().text('fact.teaserCollect')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: note, matching: find.text('Noch 111 m entfernt.')),
        findsOneWidget,
      );
      // Sie steht unter dem Text und unterbricht ihn nicht.
      expect(
        tester.getRect(note).top,
        greaterThanOrEqualTo(
          tester.getRect(find.byKey(FactPage.moreToggleKey)).bottom - 0.01,
        ),
      );
      await tapShowMore(tester);
      expect(
        tester.getRect(find.byKey(FactPage.teaserNoteKey)).top,
        greaterThan(tester.getRect(find.textContaining('geheime')).bottom),
      );
    });

    testWidgets('an, ohne Ortung: ganzer Text, der Knopf bleibt gesperrt', (
      tester,
    ) async {
      int calls = 0;
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        collected: false,
        onCollect: () => calls++,
        readableAnywhere: true,
      );

      await tapShowMore(tester);
      expect(find.textContaining('geheime'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(FactPage.teaserNoteKey),
          matching: find.text(stringsOf().text('fact.teaserNoGps')),
        ),
        findsOneWidget,
      );
      final Finder button = find.byKey(FactPage.collectButtonKey);
      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
      );
      await tester.ensureVisible(button);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(calls, 0);
    });

    testWidgets('an, englisch: englischer Hinweis zum Sammeln, kein Satz '
        'zum Rest', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(coordinates: glyptothek, bodyExtra: extra),
        userPosition: away,
        collected: false,
        gate: FactCollectGate.tooFar,
        language: AppLanguage.en,
        readableAnywhere: true,
      );

      expect(find.text('Show more'), findsOneWidget);
      expect(
        find.text('You can read the rest once you’re there.'),
        findsNothing,
      );
      expect(
        find.text('You can collect this story once you’re there.'),
        findsOneWidget,
      );
      expect(find.text('111 m to go.'), findsOneWidget);
      expect(find.text('111 m away · Walk there'), findsOneWidget);
    });

    testWidgets('an: der Vorlesen-Knopf liest fern die ganze Geschichte', (
      tester,
    ) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Titel',
          body: 'Erster Absatz',
          bodyExtra: extra,
        ),
        collected: false,
        gate: FactCollectGate.tooFar,
        speech: speech,
        readableAnywhere: true,
      );

      await tester.tap(find.byKey(FactPage.listenKey));
      await tester.pump();

      expect(speech.spoken.single, contains('geheime zweite Absatz'));
      expect(
        speech.spoken.single,
        isNot(contains(stringsOf().text('audio.teaserRest'))),
      );
    });

    testWidgets('an: auch das Vorlesen von selbst', (tester) async {
      final RecordingSpeechService speech = RecordingSpeechService();
      addTearDown(speech.close);
      await pumpFact(
        tester,
        fact: factFixture(
          title: 'Titel',
          body: 'Erster Absatz',
          bodyExtra: extra,
        ),
        collected: false,
        speech: speech,
        audioMode: true,
        readableAnywhere: true,
      );

      expect(speech.spoken.single, contains('geheime zweite Absatz'));
    });

    testWidgets('an: Rätsel gibt es weiter erst nach dem Sammeln', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        collected: false,
        gate: FactCollectGate.tooFar,
        puzzles: const Text('RÄTSEL'),
        readableAnywhere: true,
      );

      expect(find.text('RÄTSEL'), findsNothing);
    });

    testWidgets('an: das Gespräch steht da, wo der ganze Text steht', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        collected: false,
        gate: FactCollectGate.tooFar,
        conversation: (_) => const Text('GESPRÄCH'),
        readableAnywhere: true,
      );

      expect(find.text('GESPRÄCH'), findsOneWidget);
    });

    for (final FactCollectGate gate in <FactCollectGate>[
      FactCollectGate.collectable,
      FactCollectGate.gpsTooInaccurate,
      FactCollectGate.tooFast,
    ]) {
      testWidgets('an, vor Ort (${gate.name}): keine Hinweiskarte, wie ohne '
          'Schalter', (tester) async {
        await pumpFact(
          tester,
          fact: factFixture(bodyExtra: extra),
          collected: false,
          gate: gate,
          readableAnywhere: true,
        );

        expect(find.byKey(FactPage.teaserNoteKey), findsNothing);
        await tapShowMore(tester);
        expect(find.textContaining('geheime'), findsOneWidget);
      });
    }

    testWidgets('an, gesammelt: keine Hinweiskarte, kein Knopf', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(bodyExtra: extra),
        gate: FactCollectGate.tooFar,
        readableAnywhere: true,
      );

      expect(find.byKey(FactPage.teaserNoteKey), findsNothing);
      expect(find.byKey(FactPage.collectButtonKey), findsNothing);
      expect(find.text(stringsOf().text('fact.inTravelBook')), findsOneWidget);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('an, doppelte Schrift auf 320 Pixeln (${language.code}): '
          'nichts läuft über', (tester) async {
        useTextScale(tester, 2);
        useStatusBar(tester);
        await pumpFact(
          tester,
          fact: factFixture(coordinates: glyptothek, bodyExtra: extra),
          userPosition: away,
          collected: false,
          gate: FactCollectGate.tooFar,
          language: language,
          size: const Size(320, 640),
          readableAnywhere: true,
        );
        final Finder more = find.byKey(FactPage.moreToggleKey);
        await tester.ensureVisible(more);
        await tester.pumpAndSettle();
        await tester.tap(more);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(FactPage.teaserNoteKey), findsOneWidget);
        for (final (RenderParagraph paragraph, Rect rect) in paragraphs(
          tester,
        )) {
          expect(
            rect.left,
            greaterThanOrEqualTo(-0.01),
            reason: paragraph.text.toPlainText(),
          );
          expect(
            rect.right,
            lessThanOrEqualTo(320.01),
            reason: paragraph.text.toPlainText(),
          );
        }
      });
    }
  });

  group('Ehrliche Münzanzeige', () {
    testWidgets('der Knopf nennt den Lohn, den der Aufrufer hereinreicht', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
      );

      expect(
        findSymbolText('Fakt sammeln · +37 Coins · +7 XP'),
        findsOneWidget,
      );
    });

    testWidgets('englisch', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
        language: AppLanguage.en,
      );

      expect(
        findSymbolText('Collect story · +37 coins · +7 XP'),
        findsOneWidget,
      );
    });

    testWidgets('ein Tipp sammelt genau einmal', (tester) async {
      int calls = 0;
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
        onCollect: () => calls++,
      );

      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pump();

      expect(calls, 1);
    });

    testWidgets('gesammelt: kein Knopf, eine ruhige Zeile ohne Jubel '
        '(P121, Fund 2)', (tester) async {
      // Die Quelle jubelt hier mit 🎉 (`:621-635`), auch unter Geschichten
      // über Verbrechen und Tote.
      await pumpFact(tester, fact: factFixture());

      expect(find.byKey(FactPage.collectButtonKey), findsNothing);
      expect(find.text(stringsOf().text('fact.discovered')), findsNothing);
      expect(find.textContaining('🎉'), findsNothing);
      expect(find.text(stringsOf().text('fact.inTravelBook')), findsOneWidget);
      expect(find.textContaining('+37'), findsNothing);
      expect(find.textContaining('+7'), findsNothing);
    });

    testWidgets('ungesammelt gibt es kein Banner', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
      );

      expect(find.text(stringsOf().text('fact.inTravelBook')), findsNothing);
    });

    testWidgets('der Knopf hält das Blatt frei: 140 statt 80 unten', (
      tester,
    ) async {
      // `screen-fact.jsx:490`, `isCollected ? 80 : 140`.
      await pumpFact(tester, fact: factFixture());
      final double collectedHeight = tester
          .getSize(find.byKey(FactPage.sheetKey))
          .height;
      final double bannerHeight = tester
          .getSize(find.byKey(FactPage.discoveredKey))
          .height;

      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
      );
      final double openHeight = tester
          .getSize(find.byKey(FactPage.sheetKey))
          .height;

      // Das Banner fällt weg (Höhe plus 16 Abstand), die 60 kommen dazu.
      expect(
        openHeight,
        closeTo(collectedHeight - bannerHeight - 16 + 60, 0.01),
      );
    });
  });

  group('Gesperrt, mit Grund', () {
    // Die PWA hat in der Akte nur „ohne Ortung" (`:893-900`); GPS zu ungenau
    // und zu schnell sperren seit E2 und P36 auch hier, mit den Sätzen der
    // Karte. Sonst verspräche der Knopf Münzen, die der Server ablehnt.
    final Map<FactCollectGate, String> reasons = <FactCollectGate, String>{
      FactCollectGate.gpsTooInaccurate: 'map.teaser.gpsTooInaccurate',
      FactCollectGate.tooFast: 'map.tooFast',
      FactCollectGate.noLocation: 'fact.gpsRequired',
    };

    for (final MapEntry<FactCollectGate, String> reason in reasons.entries) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('${reason.key.name} (${language.code}): gesperrt mit '
            '${reason.value}', (tester) async {
          int calls = 0;
          await pumpFact(
            tester,
            fact: factFixture(),
            collected: false,
            gate: reason.key,
            onCollect: () => calls++,
            language: language,
          );

          final Finder button = find.byKey(FactPage.collectButtonKey);
          expect(
            find.descendant(
              of: button,
              matching: reason.key == FactCollectGate.noLocation
                  ? findSymbolText(stringsOf(language).text(reason.value))
                  : find.text(stringsOf(language).text(reason.value)),
            ),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(button),
            isSemantics(
              isButton: true,
              isEnabled: false,
              hasEnabledState: true,
            ),
          );
          await tester.tap(button, warnIfMissed: false);
          await tester.pump();
          expect(calls, 0);
          // Kein Lohnversprechen neben einem gesperrten Knopf.
          expect(find.textContaining('+37'), findsNothing);
        });
      }
    }

    testWidgets('zu weit: „Noch 111 m · Hinlaufen" führt zur Karte', (
      tester,
    ) async {
      // `:883-892`. Die Quelle zentriert danach die Karte auf den Fakt; das
      // fehlt hier noch (`docs/rebuild/p38-akte.md`, Abschnitt 3).
      int calls = 0;
      final GoRouter router = await pumpFact(
        tester,
        fact: factFixture(
          coordinates: const FactCoordinates(latitude: 48, longitude: 11),
        ),
        userPosition: DevicePosition(
          latitude: 48.001,
          longitude: 11,
          accuracyInMeters: 5,
          measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
        ),
        collected: false,
        gate: FactCollectGate.tooFar,
        onCollect: () => calls++,
      );

      final Finder button = find.byKey(FactPage.collectButtonKey);
      expect(
        find.descendant(
          of: button,
          matching: find.text('Noch 111 m · Hinlaufen'),
        ),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(router.state.uri.toString(), '/map');
    });

    testWidgets('zu weit, englisch', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(
          coordinates: const FactCoordinates(latitude: 48, longitude: 11),
        ),
        userPosition: DevicePosition(
          latitude: 48.001,
          longitude: 11,
          accuracyInMeters: 5,
          measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
        ),
        collected: false,
        gate: FactCollectGate.tooFar,
        language: AppLanguage.en,
      );

      expect(find.text('111 m away · Walk there'), findsOneWidget);
    });
  });

  group('Das Bild lädt', () {
    // `loading="lazy"` ohne Platzhalter in der Quelle (`:400-406`): solange
    // nichts da ist, sieht man den Verlauf des Hero. Scheitert es, springt der
    // Kopf ohne eigenes Bild ein (J172, oben).
    Fact withImage() => factFixture(
      media: const FactMedia(thumbnailUrl: 'https://example.invalid/k.jpg'),
    );

    testWithPicture('solange kein Bild da ist, steht nichts über dem Verlauf', (
      tester,
    ) async {
      // Deshalb hier der Bildbauer selbst, mit den beiden Lagen, die
      // `Image` ihm übergibt: noch kein Bild, und das erste Bild.
      await pumpFact(tester, fact: withImage(), settle: false);
      final Image image = tester.widget<Image>(
        find.byKey(FactPage.heroImageKey),
      );
      final BuildContext context = tester.element(
        find.byKey(FactPage.heroImageKey),
      );
      const Widget picture = SizedBox(key: Key('bild'));

      final Widget loading = image.frameBuilder!(context, picture, null, false);
      expect(loading.key, FactPage.heroImageLoadingKey);
      expect(loading, isNot(same(picture)));

      expect(image.frameBuilder!(context, picture, 0, false), same(picture));
      // Aus dem Zwischenspeicher kommt es ohne Zwischenzustand.
      expect(image.frameBuilder!(context, picture, null, true), same(picture));
    });
  });

  group('Skalierung 2 auf 320 Pixeln, mit Knopf und Hinweiskarte', () {
    for (final (String label, FactCollectGate gate)
        in <(String, FactCollectGate)>[
          ('sammelbar', FactCollectGate.collectable),
          ('zu weit', FactCollectGate.tooFar),
          ('zu ungenau', FactCollectGate.gpsTooInaccurate),
          ('ohne Ortung', FactCollectGate.noLocation),
        ]) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('$label (${language.code}) läuft nirgends über', (
          tester,
        ) async {
          useTextScale(tester, 2);
          useStatusBar(tester);
          await pumpFact(
            tester,
            fact: factFixture(
              coordinates: const FactCoordinates(latitude: 48, longitude: 11),
              bodyExtra:
                  'Der zweite Absatz mit genug Text, um als Fließtext '
                  'zu gelten.',
            ),
            userPosition: gate == FactCollectGate.noLocation
                ? null
                : DevicePosition(
                    latitude: 48.011,
                    longitude: 11,
                    accuracyInMeters: 5,
                    measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
                  ),
            collected: false,
            gate: gate,
            language: language,
            size: const Size(320, 640),
          );

          expect(tester.takeException(), isNull);
          final Rect button = tester.getRect(
            find.byKey(FactPage.collectButtonKey),
          );
          expect(button.left, greaterThanOrEqualTo(-0.01));
          expect(button.right, lessThanOrEqualTo(320.01));
          expect(button.bottom, lessThanOrEqualTo(640.01));
          for (final (RenderParagraph paragraph, Rect rect) in paragraphs(
            tester,
          )) {
            expect(
              rect.left,
              greaterThanOrEqualTo(-0.01),
              reason: paragraph.text.toPlainText(),
            );
            expect(
              rect.right,
              lessThanOrEqualTo(320.01),
              reason: paragraph.text.toPlainText(),
            );
          }
          // Der Knopf bricht um statt abzuschneiden: jede Zeile seines Textes
          // passt in seine Breite.
          for (final RenderParagraph text
              in tester.renderObjectList<RenderParagraph>(
                find.descendant(
                  of: find.byKey(FactPage.collectButtonKey),
                  matching: find.byType(RichText),
                ),
              )) {
            expect(text.didExceedMaxLines, isFalse);
          }
        });
      }
    }
  });

  group('Maße', () {
    testWithPicture(
      'der Hero ist die halbe Bildschirmhöhe, gedeckelt bei 480',
      (tester) async {
        await pumpFact(tester, fact: factFixture(media: ownPicture));

        // 844 / 2 = 422, unter der Deckelung.
        expect(tester.getSize(find.byKey(FactPage.heroKey)).height, 422);
      },
    );

    testWithPicture('auf einem hohen Bildschirm greift die Deckelung', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(media: ownPicture),
        size: const Size(390, 1000),
      );

      expect(tester.getSize(find.byKey(FactPage.heroKey)).height, 480);
    });

    testWithPicture('auf einem kurzen Bildschirm greift die Mindesthöhe', (
      tester,
    ) async {
      await pumpFact(
        tester,
        fact: factFixture(media: ownPicture),
        size: const Size(360, 480),
      );

      expect(tester.getSize(find.byKey(FactPage.heroKey)).height, 280);
    });

    testWithPicture('das Blatt überlappt den Hero um 40 Pixel', (tester) async {
      await pumpFact(tester, fact: factFixture(media: ownPicture));

      final Rect hero = tester.getRect(find.byKey(FactPage.heroKey));
      final Rect sheet = tester.getRect(find.byKey(FactPage.sheetKey));
      expect(sheet.top, closeTo(hero.bottom - FactPage.sheetOverlap, 0.01));
      expect(sheet.left, hero.left);
      expect(sheet.width, hero.width);
    });

    testWithPicture('ein kurzer Fakt schneidet den Hero nicht ab', (
      tester,
    ) async {
      // Der `Stack` bekommt seine Höhe von der Spalte darin und schneidet
      // lautlos: wäre das Blatt kürzer als die 40 Pixel Überlappung, fehlte
      // unten ein Stück Hero.
      await pumpFact(
        tester,
        fact: factFixture(
          body: null,
          source: null,
          place: null,
          media: ownPicture,
        ),
      );

      final Rect hero = tester.getRect(find.byKey(FactPage.heroKey));
      final Rect sheet = tester.getRect(find.byKey(FactPage.sheetKey));
      expect(sheet.bottom, greaterThanOrEqualTo(hero.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('das Blatt rechnet den Freiraum der Tab-Leiste dazu', (
      tester,
    ) async {
      // `Scaffold.extendBody` meldet die Höhe der schwebenden Leiste als
      // unteres `MediaQuery`-Padding. Ein eigenes `padding`, das die Zahl
      // nicht dazurechnet, lässt den letzten Absatz darunter verschwinden.
      await pumpFact(tester, fact: factFixture());
      final Rect withoutBar = tester.getRect(find.byKey(FactPage.sheetKey));

      tester.view.padding = FakeViewPadding(
        bottom: 90 * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.byKey(FactPage.sheetKey)).height,
        closeTo(withoutBar.height + 90, 0.01),
      );
    });

    testWidgets('der Zurück-Knopf sitzt gleich unter der sicheren Kante', (
      tester,
    ) async {
      useStatusBar(tester);
      await pumpFact(tester, fact: factFixture());

      final Rect back = tester.getRect(find.byKey(FactPage.backButtonKey));
      final double safeTop = tester.view.padding.top / 3;
      expect(safeTop, greaterThan(0), reason: 'sonst prüft der Test nichts');
      expect(back.top, closeTo(safeTop + FactPage.navigationRowTop, 0.01));
      expect(back.top - safeTop, lessThan(16));
      expect(back.left, closeTo(FactPage.navigationRowInset, 0.01));
      expect(back.size, const Size(44, 44));
      final Rect save = tester.getRect(find.byKey(FactPage.saveButtonKey));
      expect(save.size, back.size);
      expect(save.top, back.top);
    });
  });

  group('Skalierung', () {
    for (final double scale in <double>[1, 2]) {
      for (final Size size in <Size>[
        const Size(390, 844),
        const Size(360, 640),
      ]) {
        final String label =
            'Skalierung $scale auf ${size.width.toInt()}x'
            '${size.height.toInt()}';

        testWidgets('$label bricht nichts um und schneidet nichts ab', (
          tester,
        ) async {
          useTextScale(tester, scale);
          useStatusBar(tester);
          await pumpFact(
            tester,
            fact: factFixture(
              bodyExtra:
                  'Der zweite Absatz mit genug Text, um als Fließtext zu '
                  'gelten.',
            ),
            size: size,
          );
          // Bei doppelter Systemschrift liegt der Knopf unterhalb des
          // Sichtfelds. `tap()` warnt dort nur und trifft nichts, der Test
          // liefe grün weiter und vermäße die eingeklappte Seite.
          await tapShowMore(tester);

          // Erst diese Zusicherung macht den Fehlgriff sichtbar: geprüft wird
          // die aufgeklappte Akte, nicht die eingeklappte.
          expect(
            find.textContaining('Der zweite Absatz'),
            findsOneWidget,
            reason: '$label: nicht aufgeklappt',
          );

          expect(tester.takeException(), isNull, reason: label);

          // Kein Absatz ragt seitlich aus dem Bildschirm. Ein `Stack` und ein
          // `ClipRect` schneiden lautlos, eine Ausnahme gibt es dabei nicht.
          for (final (RenderParagraph paragraph, Rect rect) in paragraphs(
            tester,
          )) {
            expect(
              rect.left,
              greaterThanOrEqualTo(-0.01),
              reason: '$label: ${paragraph.text.toPlainText()}',
            );
            expect(
              rect.right,
              lessThanOrEqualTo(size.width + 0.01),
              reason: '$label: ${paragraph.text.toPlainText()}',
            );
          }

          // Der Kategorie-Chip passt in die Zeile, ohne den Ort daneben zu
          // verdrängen. Er steht ohne `Flexible` in der Zeile, diese Messung
          // ist also die Bedingung dafür.
          expect(
            tester.getSize(find.text(stringsOf().text('cat.arch'))).width,
            lessThan(size.width - 120),
            reason: label,
          );

          // Der Kategorie-Chip und die Pillen bleiben im Satzspiegel des
          // Blattes, `padding: '8px 20px'`.
          for (final Finder finder in <Finder>[
            find.text(stringsOf().text('cat.arch')),
            find.byKey(FactPage.sourcesKey),
          ]) {
            final Rect rect = tester.getRect(finder);
            expect(rect.left, greaterThanOrEqualTo(19.99), reason: label);
            expect(
              rect.right,
              lessThanOrEqualTo(size.width - 19.99),
              reason: label,
            );
          }
        });
      }
    }

    testWithPicture('die Bildunterschrift bleibt einzeilig', (tester) async {
      // `whiteSpace: 'nowrap'` mit `textOverflow: 'ellipsis'`, `:286`. Ein
      // Umbruch wäre kein Überlauf und keine Ausnahme.
      useTextScale(tester, 2);
      await pumpFact(
        tester,
        fact: factFixture(
          media: ownPicture,
          caption: 'Eine sehr lange Bildunterschrift dazu',
        ),
        size: const Size(360, 640),
      );

      final RenderParagraph caption = paragraphs(tester)
          .map(((RenderParagraph, Rect) entry) => entry.$1)
          .firstWhere(
            (RenderParagraph paragraph) =>
                paragraph.text.toPlainText().startsWith('[ EINE SEHR'),
          );
      expect(
        caption
            .getBoxesForSelection(
              TextSelection(
                baseOffset: 0,
                extentOffset: caption.text.toPlainText().length,
              ),
            )
            .map((TextBox box) => box.top)
            .toSet(),
        hasLength(1),
      );
    });
  });

  group('Sammeln ohne Netz (P117, E-336)', () {
    testWidgets('der Knopf verspricht nichts, der Satz steht darüber', (
      tester,
    ) async {
      var collects = 0;
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
        collectWithoutCoins: true,
        onCollect: () => collects++,
      );
      expect(find.textContaining('Coins ·'), findsNothing);
      expect(
        find.text(
          'Ohne Netz kommt der Fund ins Reisebuch, Coins gibt es dafür nicht.',
        ),
        findsOneWidget,
      );
      await tester.tap(findSymbolText('Fakt sammeln'));
      expect(collects, 1);
    });

    testWidgets('auf Englisch, bei doppelter Schrift auf 320 Pixeln', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpFact(
        tester,
        fact: factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
        collectWithoutCoins: true,
        language: AppLanguage.en,
        size: const Size(320, 700),
      );
      expect(findSymbolText('Collect story'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Wie im Prototyp (P123)', () {
    double sizeOf(WidgetTester tester, Finder finder) =>
        tester.widget<Text>(finder).style!.fontSize!;

    testWithPicture('die Schriftgrößen der Akte', (tester) async {
      await pumpFact(
        tester,
        fact: factFixture(media: ownPicture, caption: 'Am Koenigsplatz'),
      );
      final Finder sources = find.byKey(FactPage.sourcesKey);
      Finder inSources(String text) =>
          find.descendant(of: sources, matching: find.text(text));

      expect(sizeOf(tester, find.text('QUELLEN')), 11);
      expect(sizeOf(tester, inSources('[1]')), 11);
      expect(sizeOf(tester, inSources('Wikipedia')), 14);
      expect(sizeOf(tester, find.text(stringsOf().text('cat.arch'))), 13);
      expect(sizeOf(tester, findSymbolText('Glyptothek · Koenigsplatz')), 13);
      expect(
        sizeOf(tester, find.text('[ AM KOENIGSPLATZ ]')),
        greaterThanOrEqualTo(11),
      );
      expect(
        tester
            .widget<RichText>(
              inBody(find.textContaining('Aegineten', findRichText: true)),
            )
            .text
            .style!
            .fontSize,
        16,
      );
    });

    testWidgets('ein Fakt ohne englische Fassung sagt es, auf Deutsch nicht', (
      tester,
    ) async {
      await pumpFact(tester, fact: factFixture(), language: AppLanguage.en);
      expect(
        find.descendant(
          of: find.byKey(FactPage.onlyGermanKey),
          matching: find.textContaining(
            'Only available in German',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      await pumpFact(tester, fact: factFixture());
      expect(find.byKey(FactPage.onlyGermanKey), findsNothing);
    });
  });

  group('Das Blatt nach dem Sammeln (P123)', () {
    Future<void> collectHere(
      WidgetTester tester, {
      Fact? fact,
      bool withoutCoins = false,
      bool refused = false,
      Size size = const Size(390, 844),
      ThemeData? theme,
    }) async {
      await pumpFact(
        tester,
        fact: fact ?? factFixture(),
        collected: false,
        gate: FactCollectGate.collectable,
        collectWithoutCoins: withoutCoins,
        size: size,
        theme: theme,
        onCollect: () {
          if (refused) {
            return;
          }
          final ProviderContainer container = ProviderScope.containerOf(
            tester.element(find.byType(FactPage)),
          );
          unawaited(
            container.read(collectedFactsProvider.notifier).collect(factId),
          );
        },
      );
      await tester.tap(find.byKey(FactPage.collectButtonKey));
      await tester.pump();
    }

    testWidgets(
      'fährt in 0,55 s von unten herein, der Lohn springt danach auf',
      (tester) async {
        await collectHere(tester);
        final Finder button = find.byKey(FactReveal.continueKey);
        expect(tester.getTopLeft(find.byKey(FactPage.revealKey)).dy, 0);
        final double before = tester.getRect(button).top;
        expect(before, greaterThan(844));

        await tester.pump(const Duration(milliseconds: 550));
        final double after = tester.getRect(button).top;
        expect(after, lessThan(844));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('+37'), findsOneWidget);
        expect(find.text('+7'), findsOneWidget);
        expect(find.text('Coins'), findsOneWidget);

        // Es geht nicht von selbst zu.
        await tester.pump(const Duration(seconds: 10));
        expect(find.byKey(FactPage.revealKey), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byKey(FactPage.revealKey), findsNothing);
        expect(find.byKey(FactPage.discoveredKey), findsOneWidget);
      },
    );

    testWidgets('ein Tipp daneben schließt es auch', (tester) async {
      await collectHere(tester);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 60));
      await tester.pumpAndSettle();
      expect(find.byKey(FactPage.revealKey), findsNothing);
    });

    testWidgets('ohne Coins steht kein Lohn da', (tester) async {
      await collectHere(tester, withoutCoins: true);
      await tester.pumpAndSettle();
      expect(find.byKey(FactPage.revealKey), findsOneWidget);
      expect(find.byKey(FactReveal.rewardKey), findsNothing);
    });

    testWidgets('wurde nichts gesammelt, kommt es nicht', (tester) async {
      await collectHere(tester, refused: true);
      expect(find.byKey(FactPage.revealKey), findsNothing);
    });

    testWidgets('bei reduzierter Bewegung steht es sofort da', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await collectHere(tester);
      expect(
        tester.getRect(find.byKey(FactReveal.continueKey)).bottom,
        lessThan(844),
      );
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.byKey(FactReveal.rewardKey),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        1,
      );
    });

    testWidgets('große Schrift: die Hochziffer wächst einmal, nicht zweimal '
        '(E-370)', (tester) async {
      useTextScale(tester, 2);
      await pumpFact(tester, fact: factFixture(body: 'Kurz.[1]'));

      final Rect citation = tester.getRect(find.text('[1]').first);
      expect(citation.height, closeTo(22, 0.5));
    });

    testWidgets('größte Schrift auf 320 Pixeln: ganze Wörter, erreichbar', (
      tester,
    ) async {
      useTextScale(tester, 2);
      await collectHere(
        tester,
        size: const Size(320, 640),
        // Ein kurzer Ort: die Bildzeile der Seite dahinter ist einzeilig
        // und endet sonst mit Auslassungszeichen.
        fact: factFixture(
          title: 'Die Bürgermeisterversammlung am Markt',
          place: 'Markt',
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
      await tester.ensureVisible(find.byKey(FactReveal.continueKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FactReveal.continueKey));
      await tester.pumpAndSettle();
      expect(find.byKey(FactPage.revealKey), findsNothing);
    });

    test('der Lohn beginnt klein und schießt einmal über', () {
      expect(factRewardPopAt(Duration.zero), (scale: 0.6, opacity: 0.0));
      final ({double opacity, double scale}) top = factRewardPopAt(
        const Duration(milliseconds: 750),
      );
      expect(top.scale, closeTo(1.08, 0.001));
      expect(top.opacity, 1);
      expect(
        factRewardPopAt(const Duration(milliseconds: 900)).scale,
        closeTo(1, 0.001),
      );
    });

    test('der Anfang endet an einem Wort und trägt keine Quellenziffer', () {
      expect(factRevealSnippet('Kurz und gut.[1]'), 'Kurz und gut.');
      final String long = factRevealSnippet('Wort ' * 60);
      expect(long, endsWith('Wort…'));
      expect(long.length, lessThanOrEqualTo(FactReveal.snippetLength + 1));
      expect(factRevealSnippet(null), '');
    });
  });
}

/// Eine Sprachausgabe, die mitschreibt statt zu sprechen.
class RecordingSpeechService implements SpeechService {
  final StreamController<SpeechState> _states =
      StreamController<SpeechState>.broadcast();

  /// Jeder Vortrag als `Text|Sprache`.
  final List<String> spoken = <String>[];

  /// Jeder Befehl außer dem Sprechen.
  final List<String> commands = <String>[];

  /// Schiebt eine Zustandsmeldung in den Strom.
  void emit(SpeechState state) => _states.add(state);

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
  Future<void> pause() async => commands.add('pause');

  @override
  Future<void> resume() async => commands.add('resume');

  @override
  Future<void> stop() async => commands.add('stop');
}

/// Ein Bild, das sofort da ist.
class _ReadyImage extends ImageProvider<_ReadyImage> {
  const _ReadyImage(this.pixels);

  final ui.Image pixels;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ReadyImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _ReadyImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture<ImageInfo>(ImageInfo(image: pixels.clone())),
  );
}

/// Ein Bild, das sich nicht laden lässt.
class _BrokenImage extends ImageProvider<_BrokenImage> {
  const _BrokenImage();

  @override
  Future<_BrokenImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_BrokenImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _BrokenImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    Future<ImageInfo>.error(StateError('fehlt')),
  );
}

/// Ein Netz, das nie antwortet.
class _PendingClient extends Fake implements HttpClient {
  @override
  set autoUncompress(bool value) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      Completer<HttpClientRequest>().future;
}
