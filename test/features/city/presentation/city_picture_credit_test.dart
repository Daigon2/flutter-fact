import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/pages/city_picture_credits_page.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../services/links/fake_link_opener.dart';
import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/text_contrast.dart';

/// Stadtbilder aus der App, ihr kurzer und ihr voller Nachweis (P95).
void main() {
  setUpAll(loadAppFonts);

  late FakeLinkOpener links;

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool linkOpens = true,
    AssetBundle? bundle,
  }) async {
    links = FakeLinkOpener(succeeds: linkOpens);
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          linkOpenerProvider.overrideWithValue(links),
        ],
        child: DefaultAssetBundle(
          bundle: bundle ?? rootBundle,
          child: MaterialApp.router(
            theme: theme ?? FactTheme.light(),
            routerConfig: GoRouter(
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  builder: (_, _) => Material(child: child),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Das Intro zu [slug] auf Karte [card], mit echt gelesenen Bildern.
  Future<void> pumpStory(
    WidgetTester tester,
    String slug, {
    int card = 1,
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool linkOpens = true,
  }) async {
    await pump(
      tester,
      CityIntroStory(
        city: City(id: CityId(slug), slug: slug, name: slug),
        intro: cityIntroOf(slug)!,
      ),
      language: language,
      theme: theme,
      size: size,
      textScale: textScale,
      linkOpens: linkOpens,
    );
    final BuildContext context = tester.element(find.byType(CityIntroStory));
    await tester.runAsync(() async {
      for (final CityPicture picture in cityPicturesById.values) {
        if (picture.citySlug == slug) {
          await precacheImage(cityPictureProvider(picture), context);
        }
      }
    });
    for (var i = 1; i < card; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    }
    await tester.pumpAndSettle();
  }

  final Finder badge = find.byType(CityPictureCreditBadge);

  /// Verlaufsflächen der Karte: eine darunter, eine zweite zum Einfärben.
  int gradients(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(CityIntroPicture),
          matching: find.byType(DecoratedBox),
        ),
      )
      .where(
        (DecoratedBox box) =>
            box.decoration is BoxDecoration &&
            (box.decoration as BoxDecoration).gradient != null,
      )
      .length;

  group('das Bild auf der Karte', () {
    testWidgets('kommt aus dem Bundle und ist wirklich zu sehen', (
      tester,
    ) async {
      await pumpStory(tester, 'muenchen', card: 5);
      final Image image = tester.widget(find.byType(Image));
      expect(image.image, const AssetImage('assets/city/muenchen_5.jpg'));
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      expect(find.text('Daderot · gemeinfrei'), findsOneWidget);
    });

    testWidgets('beim Öffnen werden alle Bilder der Stadt vorgeladen', (
      tester,
    ) async {
      imageCache.clear();
      await pump(
        tester,
        CityIntroStory(
          city: const City(id: CityId('m'), slug: 'muenchen', name: 'München'),
          intro: cityIntroOf('muenchen')!,
        ),
      );
      for (var i = 1; i <= 5; i++) {
        final ImageCacheStatus? status = await cityPictureProvider(
          cityPicturesById['muenchen_$i']!,
        ).obtainCacheStatus(configuration: ImageConfiguration.empty);
        expect(status?.tracked, isTrue, reason: 'Karte $i');
      }
    });

    testWidgets('CC0 wird auf Karten ohne eigenes Bild eingefärbt', (
      tester,
    ) async {
      await pumpStory(tester, 'rom');
      expect(gradients(tester), 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(gradients(tester), 2);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('CC BY-SA bleibt auch dort unverändert', (tester) async {
      for (final String slug in <String>[
        'wien',
        'regensburg',
        'nuernberg',
        'heidelberg',
        'bologna',
      ]) {
        await pumpStory(tester, slug, card: 3);
        expect(gradients(tester), 1, reason: slug);
        expect(find.byType(Image), findsOneWidget, reason: slug);
      }
    });

    testWidgets('lässt es sich nicht lesen, bleibt der Verlauf', (
      tester,
    ) async {
      imageCache.clear();
      await pump(
        tester,
        SizedBox(
          height: 300,
          child: CityIntroPicture(card: cityIntroOf('rom')!.welcome),
        ),
        bundle: _EmptyBundle(),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(RawImage), findsNothing);
      expect(gradients(tester), 1);
    });

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('jede Schrift ist auf dem echten Bild lesbar, $name', (
        tester,
      ) async {
        for (final (String slug, int card) in <(String, int)>[
          ('muenchen', 1),
          ('muenchen', 5),
          ('rom', 1),
          ('rom', 2),
          ('wien', 3),
          ('goettingen', 4),
        ]) {
          await pumpStory(tester, slug, card: card, theme: theme());
          final Evaluation r = await specifiedTextContrastGuideline.evaluate(
            tester,
          );
          expect(r.passed, isTrue, reason: '$slug $card: ${r.reason}');
        }
      });
    }
  });

  group('der kurze Nachweis', () {
    testWidgets('ist ein benannter Knopf mit mindestens 44 Pixeln', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpStory(tester, 'rom');
      final Size size = tester.getSize(badge);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Bildnachweis: JiansheRdN · CC0'),
        ),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hint: 'Öffnet den vollständigen Nachweis',
        ),
      );
      handle.dispose();
    });

    testWidgets('öffnet den vollen Nachweis, blättert nicht und öffnet von '
        'selbst keine Seite', (tester) async {
      await pumpStory(tester, 'muenchen', card: 3);
      await tester.tap(badge);
      await tester.pumpAndSettle();

      expect(
        find.text(
          '„München Odeonsplatz Ludwigstraße September 2020 1“ von Kajebi II.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Ausschnitt, verkleinert, Autokennzeichen unkenntlich gemacht',
        ),
        findsOneWidget,
      );
      expect(links.opened, isEmpty);

      await tester.tap(find.text('Quelle: Wikimedia Commons'));
      await tester.tap(find.text('Lizenz: CC BY-SA 4.0'));
      await tester.pumpAndSettle();
      expect(links.opened, <Uri>[
        cityPicturesById['muenchen_3']!.sourceUri,
        Uri.parse('https://creativecommons.org/licenses/by-sa/4.0/'),
      ]);

      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.text('Bildnachweis'), findsNothing);
      expect(find.text('· 2 / 4'), findsOneWidget);
    });

    testWidgets('auf der eingefärbten Karte steht „eingefärbt“ dabei, der '
        'Bearbeiter auch', (tester) async {
      await pumpStory(tester, 'goettingen');
      await tester.tap(badge);
      await tester.pumpAndSettle();
      expect(find.text('Ausschnitt, verkleinert'), findsOneWidget);
      expect(
        find.text(
          '„Goettingen Marktplatz Oct06 Antilived“ von Daniel Schwen, '
          'bearbeitet von Antilived',
        ),
        findsOneWidget,
      );

      await pumpStory(tester, 'goettingen', card: 2);
      await tester.tap(badge);
      await tester.pumpAndSettle();
      expect(find.text('Ausschnitt, verkleinert, eingefärbt'), findsOneWidget);
    });

    testWidgets('die gewünschte Zeile zu Wien steht wörtlich da', (
      tester,
    ) async {
      await pumpStory(tester, 'wien', card: 4);
      await tester.tap(badge);
      await tester.pumpAndSettle();
      expect(
        find.text(cityPicturesById['wien_1']!.requestedCredit!),
        findsOneWidget,
      );
      expect(find.text('Ausschnitt, verkleinert'), findsOneWidget);
    });

    testWidgets('auf Englisch steht nichts Deutsches', (tester) async {
      await pumpStory(tester, 'muenchen', card: 5, language: AppLanguage.en);
      expect(find.text('Daderot · public domain'), findsOneWidget);
      await tester.tap(badge);
      await tester.pumpAndSettle();
      expect(find.text('Image credit'), findsOneWidget);
      expect(
        find.text(
          '“Stream in Englischer Garten, Munich - DSC07187” by Daderot',
        ),
        findsOneWidget,
      );
      expect(find.text('Cropped, reduced in size'), findsOneWidget);
      expect(find.text('Source: Wikimedia Commons'), findsOneWidget);
      expect(find.text('Public domain, author’s statement'), findsOneWidget);
      expect(find.textContaining('Quelle'), findsNothing);
      expect(find.textContaining('Ausschnitt'), findsNothing);
    });

    testWidgets('geht kein Browser auf, steht die Adresse im Blatt', (
      tester,
    ) async {
      await pumpStory(tester, 'rom', linkOpens: false);
      await tester.tap(badge);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lizenz: CC0'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Die Seite ließ sich nicht öffnen. Du findest sie unter '
          'https://creativecommons.org/publicdomain/zero/1.0/',
        ),
        findsOneWidget,
      );
    });

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('das Blatt erfüllt die vier Prüfungen, $name', (
        tester,
      ) async {
        await pump(
          tester,
          Center(
            child: CityPictureCreditBadge(
              picture: cityPicturesById['muenchen_1']!,
              tint: CityPictureTint.none,
            ),
          ),
          theme: theme(),
        );
        await tester.tap(badge);
        await tester.pumpAndSettle();
        expect(find.text('Original bei Flickr'), findsOneWidget);
        await expectMeetsGuidelines(tester);
      });
    }

    testWidgets('320 breit mit Schrift 2.0: Schild und Blatt passen, auf jeder '
        'Karte mit Bild', (tester) async {
      for (final CityPicture picture in cityPicturesById.values) {
        await pumpStory(
          tester,
          picture.citySlug,
          card: int.parse(picture.id.split('_').last),
          size: const Size(320, 568),
          textScale: 2,
        );
        expect(tester.takeException(), isNull, reason: picture.id);
        expect(
          tester
              .getRect(badge)
              .overlaps(tester.getRect(find.byKey(CityIntroStory.closeKey))),
          isFalse,
          reason: '${picture.id}: das Schild liegt unter dem ✕',
        );
        await tester.tap(badge);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: picture.id);
        await tester.ensureVisible(find.text('Schließen'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Schließen'));
        await tester.pumpAndSettle();
        expect(find.text('Bildnachweis'), findsNothing, reason: picture.id);
      }
    });
  });

  group('die Seite mit allen Nachweisen', () {
    var closed = 0;

    Future<void> pumpPage(
      WidgetTester tester, {
      AppLanguage language = AppLanguage.de,
      Size size = const Size(390, 6000),
      double textScale = 1,
      ThemeData? theme,
    }) {
      closed = 0;
      return pump(
        tester,
        CityPictureCreditsPage(onClose: () => closed++),
        language: language,
        size: size,
        textScale: textScale,
        theme: theme,
      );
    }

    testWidgets('nennt alle 16 Bilder mit Links', (tester) async {
      await pumpPage(tester);
      expect(find.byType(CityPictureAttribution), findsNWidgets(16));
      expect(find.text('Quelle: Wikimedia Commons'), findsNWidgets(16));
      expect(find.text('Weimar'), findsOneWidget);
      // Rom, Weimar, Göttingen, Passau, Salzburg und Piran.
      expect(
        find.text('Ausschnitt, verkleinert, auf manchen Karten eingefärbt'),
        findsNWidgets(6),
      );
      expect(links.opened, isEmpty);
      await tester.tap(find.text('Original bei Flickr'));
      expect(links.opened, <Uri>[cityPicturesById['muenchen_1']!.originalUri!]);
      await tester.tap(find.bySemanticsLabel('‹ Profil'));
      expect(closed, 1);
    });

    testWidgets('auf Englisch', (tester) async {
      await pumpPage(tester, language: AppLanguage.en);
      expect(find.text('Image credits'), findsOneWidget);
      expect(find.text('Munich'), findsOneWidget);
      expect(find.textContaining('Lizenz'), findsNothing);
    });

    testWidgets('erfüllt die vier Prüfungen, hell und dunkel', (tester) async {
      for (final ThemeData theme in <ThemeData>[
        FactTheme.light(),
        FactTheme.dark(),
      ]) {
        await pumpPage(tester, theme: theme, size: const Size(390, 844));
        await expectMeetsGuidelines(tester);
      }
    });

    testWidgets('320 breit mit Schrift 2.0: der Titel bleibt ganz', (
      tester,
    ) async {
      await pumpPage(tester, size: const Size(320, 568), textScale: 2);
      expect(tester.takeException(), isNull);
      // Eine Zeile: 20 Pixel Schrift, doppelt, mit etwas Zeilenabstand.
      expect(tester.getSize(find.text('Bildnachweise')).height, lessThan(70));
      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// Ein Bundle ohne Dateien.
class _EmptyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      key == 'AssetManifest.bin' ? rootBundle.load(key) : throw _missing(key);

  static FlutterError _missing(String key) => FlutterError('fehlt: $key');
}
