import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';

/// Münz- und Level-Blase der Kartenleiste, P35 (Schritt 19).
///
/// Quelle: `screen-map.jsx:814-833` (Rahmen), `:5043-5081` (Inhalt und
/// Umschalten), `:4694-4704` (Tipp daneben schließt). Spezifikation in
/// `docs/rebuild/p35-muenz-level.md`.
void main() {
  setUpAll(loadAppFonts);

  var showAllTaps = 0;
  var kioskTaps = 0;
  var backgroundTaps = 0;
  var accountTaps = 0;

  setUp(() {
    showAllTaps = 0;
    kioskTaps = 0;
    backgroundTaps = 0;
    accountTaps = 0;
  });

  void useSurface(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  void useReducedMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Future<void> pumpChrome(
    WidgetTester tester, {
    int? xp = 0,
    int? coins = 120,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool withShowAll = true,
    bool withKiosk = false,
    bool isGuest = false,
  }) async {
    useSurface(tester, size: size);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final LevelInfo? info = xp == null ? null : levelForXp(xp);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Material(
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Die „Karte“: ein Tipp darauf muss ankommen, auch wenn er
                // die Blase schließt.
                GestureDetector(
                  key: const ValueKey<String>('karte'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => backgroundTaps++,
                  child: const ColoredBox(color: Color(0xFF445566)),
                ),
                MapTopChrome(
                  cityName: 'München',
                  coins: coins,
                  level: info?.level,
                  levelPercent: info?.percent ?? 0,
                  xp: xp,
                  mode: MapMode.factFinder,
                  onModeSelected: (_) {},
                  onShowAllLevels: withShowAll ? () => showAllTaps++ : null,
                  onOpenKiosk: withKiosk ? () => kioskTaps++ : null,
                  isGuest: isGuest,
                  onCreateAccount: () => accountTaps++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder coinPill() => find.byType(MapCoinPill);
  Finder levelBadge() => find.byType(MapLevelBadge);
  Finder bubble() => find.byType(MapInfoBubble);

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('E-330: ohne bekannten Stand', () {
    testWidgets('stehen Striche da und keine Null', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpChrome(tester, xp: null, coins: null);

      expect(
        find.descendant(of: coinPill(), matching: find.text('–')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: levelBadge(), matching: find.text('–')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Coins: noch nicht bekannt. Tippen für eine Erklärung',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Level noch nicht bekannt'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('nennt die Level-Blase kein Level, der Weg bleibt offen', (
      tester,
    ) async {
      await pumpChrome(tester, xp: null, coins: null);
      await tapAndSettle(tester, levelBadge());

      expect(
        find.text(
          'Dein Level ist noch nicht geladen. Dafür braucht die App kurz '
          'Netz.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Level 1'), findsNothing);
      await tapAndSettle(tester, find.text('Alle Level ansehen ›'));
      expect(showAllTaps, 1);
    });

    testWidgets('auf Englisch ebenso', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpChrome(tester, xp: null, coins: null, language: AppLanguage.en);
      expect(
        find.bySemanticsLabel('Coins: not known yet. Tap for an explanation'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Level not known yet'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('Öffnen und Schließen', () {
    testWidgets('anfangs ist keine Blase offen', (tester) async {
      await pumpChrome(tester);
      expect(bubble(), findsNothing);
    });

    testWidgets('Münzen antippen öffnet die Münz-Blase unter der Pille', (
      tester,
    ) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());

      expect(bubble(), findsOneWidget);
      expect(find.textContaining('Coins bekommst du'), findsOneWidget);
      // Unter der Pille, mit dem Abstand der Quelle (`top: 98` bei einer
      // Pille, die bei 60 beginnt und 32 hoch ist).
      final Rect pill = tester.getRect(coinPill());
      final Rect pop = tester.getRect(bubble());
      expect(pop.top, closeTo(pill.bottom + MapInfoBubble.gap, 0.5));
      // `right: 12` gegen die Pille bei `right: 14`.
      expect(pop.right, closeTo(390 - 12, 0.5));
    });

    testWidgets('ein zweiter Tipp auf die Münzen schließt sie', (tester) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());
      await tapAndSettle(tester, coinPill());
      expect(bubble(), findsNothing);
    });

    testWidgets('Münzen antippen wechselt von der Level- zur Münz-Blase', (
      tester,
    ) async {
      await pumpChrome(tester, xp: 70);
      await tapAndSettle(tester, levelBadge());
      expect(find.text('Level 2 · Neugieriger'), findsOneWidget);
      final Rect badge = tester.getRect(levelBadge());
      expect(
        tester.getRect(bubble()).top,
        closeTo(badge.bottom + MapInfoBubble.gap, 0.5),
      );

      await tapAndSettle(tester, coinPill());

      expect(bubble(), findsOneWidget);
      expect(find.text('Level 2 · Neugieriger'), findsNothing);
      expect(find.textContaining('Coins bekommst du'), findsOneWidget);
    });

    testWidgets('die offene Münz-Blase liegt über dem Level-Ring', (
      tester,
    ) async {
      // Wie in der Quelle: die Blase beginnt bei 98, der Ring auch, und sie
      // liegt mit `zIndex: 60` über dem Ring (40). Ein Tipp dorthin trifft
      // die Blase und wechselt nicht.
      await pumpChrome(tester, xp: 70);
      await tapAndSettle(tester, coinPill());
      await tester.tapAt(tester.getCenter(levelBadge()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Coins bekommst du'), findsOneWidget);
      expect(find.text('Level 2 · Neugieriger'), findsNothing);
    });

    testWidgets('ein Tipp daneben schließt sie und geht trotzdem durch', (
      tester,
    ) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, levelBadge());
      expect(bubble(), findsOneWidget);

      await tester.tapAt(const Offset(100, 600));
      await tester.pumpAndSettle();

      expect(bubble(), findsNothing);
      // `pointerdown` im Capture-Modus, ohne `preventDefault`: die Karte
      // bekommt den Tipp auch.
      expect(backgroundTaps, 1);
    });

    testWidgets('ein Tipp in die Blase schließt sie nicht', (tester) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());
      await tapAndSettle(tester, find.textContaining('Coins bekommst du'));
      expect(bubble(), findsOneWidget);
      expect(backgroundTaps, 0);
    });
  });

  group('P121, Fund 1: ohne Konto', () {
    testWidgets('sagt die Münz-Blase, dass es Coins erst mit Konto gibt', (
      tester,
    ) async {
      await pumpChrome(tester, withKiosk: true, isGuest: true);
      await tapAndSettle(tester, coinPill());

      expect(
        find.textContaining('Coins bekommst du erst mit einem Konto.'),
        findsOneWidget,
      );
      expect(find.textContaining('für jede'), findsNothing);
      expect(find.textContaining('Zum Kiosk'), findsNothing);

      await tapAndSettle(tester, find.text('Konto erstellen ›'));
      expect(accountTaps, 1);
      expect(bubble(), findsNothing);
    });

    testWidgets('verspricht die Level-Blase keinen Aufstieg', (tester) async {
      await pumpChrome(tester, isGuest: true);
      await tapAndSettle(tester, levelBadge());

      expect(
        find.text('Dein Level steigt erst, wenn du mit einem Konto sammelst.'),
        findsOneWidget,
      );
      expect(find.textContaining('Noch '), findsNothing);
      expect(find.byType(MapInfoProgressBar), findsNothing);
      // Der Weg zu allen Leveln bleibt.
      expect(find.text('Alle Level ansehen ›'), findsOneWidget);

      await tapAndSettle(tester, find.text('Konto erstellen ›'));
      expect(accountTaps, 1);
    });

    testWidgets('auf Englisch englisch', (tester) async {
      await pumpChrome(tester, language: AppLanguage.en, isGuest: true);
      await tapAndSettle(tester, coinPill());
      expect(
        find.textContaining('You only earn coins with an account.'),
        findsOneWidget,
      );
      await tapAndSettle(tester, coinPill());
      await tapAndSettle(tester, levelBadge());
      expect(
        find.text('Your level only goes up when you collect with an account.'),
        findsOneWidget,
      );
      expect(find.text('Create account ›'), findsOneWidget);
    });
  });

  testWidgets(
    'mit Konto steht dabei, welche Geschichten Coins bringen (P121)',
    (tester) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());
      expect(
        find.textContaining(
          'für jede Geschichte, die du vor Ort mit deinem Konto sammelst',
        ),
        findsOneWidget,
      );
      expect(find.text('Konto erstellen ›'), findsNothing);
    },
  );

  group('P121, Fund 8: Zurück-Taste', () {
    testWidgets('schließt die offene Blase, erst danach geht es hinaus', (
      tester,
    ) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());

      final NavigatorState navigator = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      expect(await navigator.maybePop(), isTrue);
      await tester.pumpAndSettle();
      expect(bubble(), findsNothing);

      // `false` heißt: niemand hält die Taste mehr auf.
      expect(await navigator.maybePop(), isFalse);
    });
  });

  group('Münz-Blase', () {
    testWidgets('„Zum Kiosk“ schließt die Blase und öffnet den Kiosk (P44b)', (
      tester,
    ) async {
      await pumpChrome(tester, withKiosk: true);
      await tapAndSettle(tester, coinPill());
      await tapAndSettle(tester, find.text('Zum Kiosk ›'));

      expect(kioskTaps, 1);
      expect(bubble(), findsNothing);
    });

    testWidgets('ohne Ziel kein Knopf „Zum Kiosk“', (tester) async {
      await pumpChrome(tester);
      await tapAndSettle(tester, coinPill());

      expect(find.textContaining('Zum Kiosk'), findsNothing);
      expect(
        find.descendant(of: bubble(), matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: bubble(),
          matching: find.bySemanticsLabel('Zum Kiosk'),
        ),
        findsNothing,
      );
    });

    testWidgets('auf Englisch der englische Text', (tester) async {
      await pumpChrome(tester, language: AppLanguage.en);
      await tapAndSettle(tester, coinPill());
      expect(find.textContaining('You earn coins'), findsOneWidget);
      expect(find.textContaining('Open shop'), findsNothing);
    });

    testWidgets('die Pille sagt an, was ein Tipp tut', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpChrome(tester, coins: 120);
      expect(
        find.bySemanticsLabel('Coins: 120. Tippen für eine Erklärung'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Level 1'), findsOneWidget);
      handle.dispose();
    });
  });

  group('Level-Blase', () {
    testWidgets('Name, Balken und „Noch N Geschichten bis …“', (tester) async {
      // 70 XP: Level 2 (50 bis 120), 20/70 = 29 Prozent, 50 XP fehlen,
      // also 5 Geschichten bis „Entdecker“.
      await pumpChrome(tester, xp: 70);
      await tapAndSettle(tester, levelBadge());

      expect(findSymbol(BookSymbols.level2), findsOneWidget);
      expect(find.text('Level 2 · Neugieriger'), findsOneWidget);
      expect(find.text('Noch 5 Geschichten bis Entdecker.'), findsOneWidget);
      final MapInfoProgressBar bar = tester.widget(
        find.byType(MapInfoProgressBar),
      );
      expect(bar.percent, 29);
    });

    testWidgets('eine Geschichte vor der Schwelle steht die Einzahl', (
      tester,
    ) async {
      await pumpChrome(tester, xp: 41);
      await tapAndSettle(tester, levelBadge());
      expect(find.text('Noch 1 Geschichte bis Neugieriger.'), findsOneWidget);
    });

    testWidgets('auf Englisch mit englischen Namen', (tester) async {
      await pumpChrome(tester, xp: 0, language: AppLanguage.en);
      await tapAndSettle(tester, levelBadge());
      expect(find.text('Level 1 · Day Tourist'), findsOneWidget);
      expect(find.text('5 more stories to reach Curious.'), findsOneWidget);
      expect(find.text('See all levels ›'), findsOneWidget);
    });

    testWidgets('im höchsten Level „Höchstes Level erreicht“', (tester) async {
      await pumpChrome(tester, xp: 2400);
      await tapAndSettle(tester, levelBadge());
      expect(find.text('Level 10 · Legende'), findsOneWidget);
      expect(find.text('Höchstes Level erreicht'), findsOneWidget);
      expect(find.textContaining('Noch'), findsNothing);
    });

    testWidgets('„Alle Level ansehen“ schließt die Blase und öffnet den Weg', (
      tester,
    ) async {
      await pumpChrome(tester, xp: 70);
      await tapAndSettle(tester, levelBadge());
      await tapAndSettle(tester, find.text('Alle Level ansehen ›'));

      expect(showAllTaps, 1);
      expect(bubble(), findsNothing);
    });

    testWidgets('ohne Ziel kein Knopf „Alle Level ansehen“', (tester) async {
      await pumpChrome(tester, xp: 70, withShowAll: false);
      await tapAndSettle(tester, levelBadge());
      expect(find.text('Alle Level ansehen ›'), findsNothing);
    });
  });

  group('Bewegung und Schrift', () {
    testWidgets('die Blase wächst in 0,18 s auf, ohne Bewegung sofort', (
      tester,
    ) async {
      await pumpChrome(tester);
      await tester.tap(coinPill());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester
            .widget<Opacity>(
              find
                  .descendant(of: bubble(), matching: find.byType(Opacity))
                  .first,
            )
            .opacity,
        lessThan(1),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(
              find
                  .descendant(of: bubble(), matching: find.byType(Opacity))
                  .first,
            )
            .opacity,
        1,
      );
    });

    testWidgets('bei „Bewegung reduzieren“ steht sie im ersten Frame', (
      tester,
    ) async {
      useReducedMotion(tester);
      await pumpChrome(tester);
      await tester.tap(coinPill());
      await tester.pump();

      expect(
        tester
            .widget<Opacity>(
              find
                  .descendant(of: bubble(), matching: find.byType(Opacity))
                  .first,
            )
            .opacity,
        1,
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    for (final language in AppLanguage.values) {
      testWidgets('320 Pixel bei Schrift 2.0 auf ${language.code}: die Blase '
          'bleibt im Bild und folgt der gewachsenen Pille', (tester) async {
        await pumpChrome(
          tester,
          xp: 70,
          language: language,
          size: const Size(320, 640),
          textScale: 2,
        );
        await tapAndSettle(tester, coinPill());
        Rect pop = tester.getRect(bubble());
        expect(pop.left, greaterThanOrEqualTo(12));
        expect(pop.right, lessThanOrEqualTo(320 - 12 + 0.5));
        expect(pop.bottom, lessThanOrEqualTo(640));
        expect(
          pop.top,
          closeTo(tester.getRect(coinPill()).bottom + MapInfoBubble.gap, 0.5),
        );

        // Erst schließen: die offene Münz-Blase deckt den Ring.
        await tapAndSettle(tester, coinPill());
        await tapAndSettle(tester, levelBadge());
        pop = tester.getRect(bubble());
        expect(pop.left, greaterThanOrEqualTo(12));
        expect(pop.bottom, lessThanOrEqualTo(640));
        expect(
          pop.top,
          closeTo(tester.getRect(levelBadge()).bottom + MapInfoBubble.gap, 0.5),
        );
      });
    }
  });
}
