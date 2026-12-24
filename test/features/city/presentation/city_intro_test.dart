import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_invite.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../../../support/text_contrast.dart';

const City _muenchen = City(
  id: CityId('m'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'en': 'Munich'},
);
const City _wien = City(id: CityId('w'), slug: 'wien', name: 'Wien');

void main() {
  setUpAll(loadAppFonts);

  void useSurface(WidgetTester tester, Size size, double textScale) {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  group('Die Einladung', () {
    var opened = 0;
    var dismissed = 0;

    Future<void> pumpInvite(
      WidgetTester tester, {
      int? storyCount = 12,
      AppLanguage language = AppLanguage.de,
      Size size = const Size(390, 844),
      double textScale = 1,
      ThemeData? theme,
    }) async {
      opened = 0;
      dismissed = 0;
      useSurface(tester, size, textScale);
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
              body: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  TextButton(onPressed: () {}, child: const Text('Karte')),
                  CityIntroInvite(
                    intro: cityIntroOf('muenchen')!,
                    storyCount: storyCount,
                    onOpen: () => opened++,
                    onDismiss: () => dismissed++,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
      for (final (String name, ThemeData Function() theme)
          in <(String, ThemeData Function())>[
            ('hell', FactTheme.light),
            ('dunkel', FactTheme.dark),
          ]) {
        testWidgets(name, (tester) async {
          await pumpInvite(tester, theme: theme());
          final Evaluation r = await specifiedTextContrastGuideline.evaluate(
            tester,
          );
          expect(r.passed, isTrue, reason: r.reason);
        });
      }
    });

    testWidgets('nennt Stadt und Anzahl und trägt den Bildnachweis', (
      tester,
    ) async {
      await pumpInvite(tester);
      expect(find.text('Willkommen in München'), findsOneWidget);
      expect(find.text('12 GESCHICHTEN HIER'), findsOneWidget);
      expect(find.text('Andrew Parlette · CC BY 2.0'), findsOneWidget);
    });

    testWidgets('eine Geschichte in der Einzahl, auf Englisch', (tester) async {
      await pumpInvite(tester, storyCount: 1, language: AppLanguage.en);
      expect(find.text('Welcome to Munich'), findsOneWidget);
      expect(find.text('1 STORY HERE'), findsOneWidget);
      expect(find.text('Take a look'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.textContaining('Geschicht'), findsNothing);
    });

    testWidgets('bei null oder unbekannter Anzahl fehlt die Zeile', (
      tester,
    ) async {
      for (final int? count in <int?>[0, null]) {
        await pumpInvite(tester, storyCount: count);
        expect(find.textContaining('GESCHICHTE'), findsNothing);
      }
    });

    testWidgets('„Ansehen“ öffnet, die drei anderen Wege schließen', (
      tester,
    ) async {
      await pumpInvite(tester);
      await tester.tap(find.text('Ansehen'));
      expect((opened, dismissed), (1, 0));

      await tester.tap(find.text('Nicht jetzt'));
      // P121, E-621: 48 statt 44, das sichtbare Rund bleibt gleich groß.
      expect(
        tester.getSize(find.byKey(CityIntroInvite.closeKey)),
        const Size.square(48),
      );
      await tester.tap(find.byKey(CityIntroInvite.closeKey));
      // Neben die Karte.
      await tester.tapAt(const Offset(195, 20));
      expect((opened, dismissed), (1, 3));

      // Auf die Karte selbst: nichts.
      await tester.tap(find.text('Willkommen in München'));
      expect((opened, dismissed), (1, 3));
    });

    testWidgets('die Zurück-Taste schließt die Einladung, nicht die App', (
      tester,
    ) async {
      await pumpInvite(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(dismissed, 1);
    });

    testWidgets('der Vorleser sieht die Karte dahinter nicht', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpInvite(tester);
      expect(find.bySemanticsLabel('Karte'), findsNothing);
      expect(find.bySemanticsLabel('Ansehen'), findsOneWidget);
      expect(find.bySemanticsLabel('Schließen'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('320 breit mit Schrift 2.0: alles erreichbar, alles ab 44', (
      tester,
    ) async {
      await pumpInvite(tester, size: const Size(320, 568), textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      final RenderParagraph title = tester.renderObject(
        find.text('Willkommen in München'),
      );
      expect(
        title.getMinIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(title.size.width),
        reason: 'sonst bricht „Willkommen“ mitten im Wort',
      );
      await tester.ensureVisible(find.text('Nicht jetzt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nicht jetzt'));
      expect(dismissed, 1);
    });

    testWidgets('bei „Bewegung reduzieren“ gibt es keine Einblendung', (
      tester,
    ) async {
      useSurface(tester, const Size(390, 844), 1);
      Future<void> pumpWith({required bool reduced}) => tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(390, 844),
                disableAnimations: reduced,
              ),
              child: CityIntroInvite(
                key: ValueKey<bool>(reduced),
                intro: cityIntroOf('wien')!,
                storyCount: null,
                onOpen: () {},
                onDismiss: () {},
              ),
            ),
          ),
        ),
      );
      final Finder entrance = find.descendant(
        of: find.byType(CityIntroInvite),
        matching: find.byType(TweenAnimationBuilder<double>),
      );

      await pumpWith(reduced: false);
      expect(entrance, findsOneWidget, reason: 'Gegenprobe');
      await pumpWith(reduced: true);
      expect(entrance, findsNothing);
      await tester.pumpAndSettle();
    });
  });

  group('Das Intro', () {
    CityIntroTarget? result;
    var closed = false;

    Future<void> pumpIntro(
      WidgetTester tester, {
      City city = _muenchen,
      CityIntroTarget? target,
      AppLanguage language = AppLanguage.de,
      Size size = const Size(390, 844),
      double textScale = 1,
      CityIntroActionBuilder? action,
      ThemeData? theme,
      int storyCount = 0,
    }) async {
      result = null;
      closed = false;
      useSurface(tester, size, textScale);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(language),
            ),
            cityIntroTargetProvider(city).overrideWithValue(target),
            cityStoryCountsProvider.overrideWithValue(
              AsyncValue<Map<String, int>>.data(<String, int>{
                if (storyCount > 0) city.slug: storyCount,
              }),
            ),
          ],
          child: MaterialApp.router(
            theme: theme ?? FactTheme.light(),
            routerConfig: GoRouter(
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  builder: (context, state) => Scaffold(
                    body: Center(
                      child: TextButton(
                        onPressed: () async {
                          result = await showCityIntro(
                            context,
                            city,
                            lastCardAction: action,
                          );
                          closed = true;
                        },
                        child: const Text('öffnen'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
    }

    CityIntro intro(City city) => cityIntroOf(city.slug)!;

    Future<void> tapSide(WidgetTester tester, double fraction) async {
      final Rect sheet = tester.getRect(find.byKey(CityIntroStory.sheetKey));
      // Zwischen ✕ und Bildnachweis: der ist seit P95 ein Knopf und reicht bei
      // doppelter Schrift auf 320 Pixeln bis auf Höhe 110 hinauf.
      await tester.tapAt(
        Offset(sheet.left + sheet.width * fraction, sheet.top + 84),
      );
      await tester.pumpAndSettle();
    }

    group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
      for (final (String name, ThemeData Function() theme)
          in <(String, ThemeData Function())>[
            ('hell', FactTheme.light),
            ('dunkel', FactTheme.dark),
          ]) {
        testWidgets('$name, jede Karte', (tester) async {
          await pumpIntro(tester, theme: theme());
          final int cards = intro(_muenchen).cards.length;
          for (var i = 0; i <= cards; i++) {
            final Evaluation r = await specifiedTextContrastGuideline.evaluate(
              tester,
            );
            expect(r.passed, isTrue, reason: 'Karte $i: ${r.reason}');
            if (i < cards) await tapSide(tester, 0.8);
          }
        });
      }
    });

    testWidgets('beginnt mit der Willkommenskarte', (tester) async {
      await pumpIntro(tester);
      expect(find.text('WILLKOMMEN IN'), findsOneWidget);
      expect(find.text('München'), findsOneWidget);
      expect(find.text(intro(_muenchen).welcome.body.de), findsOneWidget);
      expect(
        find.text('Tippe rechts/links · Wische zum Blättern'),
        findsOneWidget,
      );
    });

    testWidgets('Tipp rechts weiter, links zurück, am Ende zu', (tester) async {
      await pumpIntro(tester);
      final List<CityIntroCard> cards = intro(_muenchen).cards;

      await tapSide(tester, 0.31);
      expect(find.text(cards[1].title.de), findsOneWidget);
      expect(find.text('· 1 / 4'), findsOneWidget);

      await tapSide(tester, 0.29);
      expect(find.text(cards[0].title.de), findsOneWidget);
      // Links auf der ersten Karte bleibt auf ihr.
      await tapSide(tester, 0.1);
      expect(find.text(cards[0].title.de), findsOneWidget);

      for (var i = 1; i < cards.length; i++) {
        await tapSide(tester, 0.8);
        expect(find.text(cards[i].title.de), findsOneWidget);
      }
      expect(closed, isFalse);
      await tapSide(tester, 0.8);
      expect(closed, isTrue);
      expect(result, isNull);
    });

    testWidgets('Wischen blättert ab 40 Pixeln', (tester) async {
      await pumpIntro(tester);
      final List<CityIntroCard> cards = intro(_muenchen).cards;
      final Finder sheet = find.byKey(CityIntroStory.sheetKey);

      await tester.drag(sheet, const Offset(-30, 0));
      await tester.pumpAndSettle();
      expect(find.text(cards[0].title.de), findsOneWidget);

      await tester.drag(sheet, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(find.text(cards[1].title.de), findsOneWidget);

      await tester.drag(sheet, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(find.text(cards[0].title.de), findsOneWidget);
    });

    testWidgets('auf Englisch steht auf jeder Karte Englisch', (tester) async {
      await pumpIntro(tester, language: AppLanguage.en);
      expect(find.text('WELCOME TO'), findsOneWidget);
      for (final CityIntroCard card in intro(_muenchen).cards) {
        expect(find.text(card.title.en), findsOneWidget);
        expect(find.text(card.body.en), findsOneWidget);
        if (card != intro(_muenchen).cards.last) {
          await tapSide(tester, 0.8);
        }
      }
      expect(findTextWithSymbolAfter('Let’s go'), findsOneWidget);
    });

    testWidgets('jede Karte mit Stadtbild trägt den Nachweis', (tester) async {
      // Wien hat nur ein Bild; die vier Geschichten zeigen es noch einmal.
      await pumpIntro(tester, city: _wien);
      for (var i = 0; i < 5; i++) {
        expect(
          find.text('Dietmar Rabich · CC BY-SA 4.0'),
          findsOneWidget,
          reason: 'Karte $i',
        );
        if (i < 4) {
          await tapSide(tester, 0.8);
        }
      }
    });

    testWidgets('der letzte Knopf führt zum nächsten Fakt', (tester) async {
      const CityIntroTarget target = (
        factId: FactId(7),
        latitude: 48.1,
        longitude: 11.5,
        distanceInMeters: 320.4,
      );
      await pumpIntro(tester, target: target);
      for (var i = 0; i < 4; i++) {
        expect(find.textContaining('Zum nächsten Fakt'), findsNothing);
        await tapSide(tester, 0.8);
      }

      await tester.tap(find.text('Zum nächsten Fakt · 320 m'));
      await tester.pumpAndSettle();

      expect(closed, isTrue);
      expect(result, target);
    });

    testWidgets('ohne nahen Fakt heißt er „Los geht’s“ und schließt nur', (
      tester,
    ) async {
      await pumpIntro(tester);
      for (var i = 0; i < 4; i++) {
        await tapSide(tester, 0.8);
      }
      await tester.tap(findTextWithSymbolAfter('Los geht’s'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, isNull);
    });

    testWidgets('aus der Geschichte des Tages steht ohne nahen Fakt der '
        'Knopf von außen am Ende, mit nahem Fakt der Weg dorthin (P64)', (
      tester,
    ) async {
      Widget action(Color accent, Color ink) =>
          const Text('Reiseliste', key: Key('von-aussen'));
      await pumpIntro(tester, action: action);
      for (var i = 0; i < 4; i++) {
        await tapSide(tester, 0.8);
      }
      expect(find.byKey(const Key('von-aussen')), findsOneWidget);
      expect(findTextWithSymbolAfter('Los geht’s'), findsNothing);

      await pumpIntro(
        tester,
        action: action,
        target: (
          factId: const FactId(7),
          latitude: 48.1,
          longitude: 11.5,
          distanceInMeters: 320.4,
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tapSide(tester, 0.8);
      }
      expect(find.byKey(const Key('von-aussen')), findsNothing);
      expect(find.textContaining('WARTEN IN'), findsNothing);
    });

    testWidgets('darüber steht, wie viele Geschichten dort warten (P131e)', (
      tester,
    ) async {
      Widget action(Color accent, Color ink) => const Text('Reiseliste');
      for (final (AppLanguage language, int count, String? line)
          in <(AppLanguage, int, String?)>[
            (AppLanguage.de, 32, '32 GESCHICHTEN WARTEN IN MÜNCHEN'),
            (AppLanguage.en, 32, '32 STORIES WAITING IN MUNICH'),
            (AppLanguage.de, 1, 'EINE GESCHICHTE WARTET IN MÜNCHEN'),
            // Wie in der Quelle keine Zeile „0 Geschichten warten“.
            (AppLanguage.de, 0, null),
          ]) {
        await pumpIntro(
          tester,
          action: action,
          language: language,
          storyCount: count,
        );
        for (var i = 0; i < 4; i++) {
          await tapSide(tester, 0.8);
        }
        expect(find.text('Reiseliste'), findsOneWidget);
        if (line == null) {
          expect(find.textContaining('MÜNCHEN'), findsNothing);
        } else {
          expect(find.text(line), findsOneWidget);
        }
      }
    });

    testWidgets('✕, Zurück-Taste und Escape schließen', (tester) async {
      await pumpIntro(tester);
      // P121, E-621: 48 statt 44, das sichtbare Rund bleibt gleich groß.
      expect(
        tester.getSize(find.byKey(CityIntroStory.closeKey)),
        const Size.square(48),
      );
      await tester.tap(find.byKey(CityIntroStory.closeKey));
      await tester.pumpAndSettle();
      expect(closed, isTrue);

      await pumpIntro(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(closed, isTrue);

      await pumpIntro(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('· 1 / 4'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    });

    testWidgets('der Vorleser hat „Weiter“ und „Zurück“ als Knöpfe', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpIntro(tester);
      expect(find.bySemanticsLabel('Zurück'), findsNothing);

      tester.semantics.tap(find.semantics.byLabel('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('· 1 / 4'), findsOneWidget);

      tester.semantics.tap(find.semantics.byLabel('Zurück'));
      await tester.pumpAndSettle();
      expect(find.text('WILLKOMMEN IN'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('320 breit mit Schrift 2.0: keine Überschrift bricht mitten '
        'im Wort', (tester) async {
      final List<String> broken = <String>[];
      for (final CityIntro each in cityIntrosBySlug.values) {
        for (final AppLanguage language in AppLanguage.values) {
          await pumpIntro(
            tester,
            city: City(id: CityId(each.slug), slug: each.slug, name: each.slug),
            language: language,
            size: const Size(320, 568),
            textScale: 2,
          );
          for (final CityIntroCard card in each.cards) {
            final String title = card.title.inLanguage(language.code);
            final RenderParagraph text = tester.renderObject(find.text(title));
            if (text.getMinIntrinsicWidth(double.infinity) > text.size.width) {
              broken.add(title);
            }
            if (card != each.cards.last) {
              await tapSide(tester, 0.8);
            }
          }
        }
      }
      expect(broken, isEmpty);
    });

    testWidgets('320 breit mit Schrift 2.0: jede Karte lesbar bis zum Ende', (
      tester,
    ) async {
      await pumpIntro(tester, size: const Size(320, 568), textScale: 2);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      for (var i = 0; i < 4; i++) {
        expect(tester.takeException(), isNull, reason: 'Karte $i');
        await tapSide(tester, 0.8);
      }
      await tester.ensureVisible(findTextWithSymbolAfter('Los geht’s'));
      await tester.pumpAndSettle();
      expect(
        findTextWithSymbolAfter('Los geht’s').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
