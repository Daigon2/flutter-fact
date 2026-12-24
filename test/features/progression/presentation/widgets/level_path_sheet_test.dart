import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../../support/text_contrast.dart';
import '../../fake_kiosk_repository.dart';

/// „Dein Weg“, `ProfLevelPath` in `screen-profil.jsx:1197-1268` (P35), mit
/// Münzen und Kiosk nur für ein Konto (P44b).
void main() {
  setUpAll(loadAppFonts);

  late FakeKioskRepository kiosk;
  setUp(() => kiosk = FakeKioskRepository());

  Future<void> pumpSheet(
    WidgetTester tester, {
    int? xp = 0,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    String? account,
    VoidCallback? onOpenKiosk,
    ThemeData? theme,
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
          knownProgressProvider.overrideWithValue(
            xp == null
                ? null
                : ProgressSnapshot(coinBalance: 0, xp: xp, score: 0),
          ),
          progressionAccountProvider.overrideWithValue(account),
          kioskRepositoryProvider.overrideWithValue(kiosk),
        ],
        // Ein echter Router: das Blatt schließt mit `context.pop()` (ADR-004),
        // und das verlangt go_router über sich.
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () =>
                          showLevelPathSheet(context, onOpenKiosk: onOpenKiosk),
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

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      for (final String? account in <String?>[null, 'anna']) {
        testWidgets('$name, ${account == null ? 'ohne' : 'mit'} Konto', (
          tester,
        ) async {
          // Hoch genug für alle zehn Zeilen ohne Scrollen: Text unter dem
          // Rand des Scrollbereichs prüft die Kontrastprüfung nicht (P66).
          await pumpSheet(
            tester,
            xp: 130,
            account: account,
            size: const Size(390, 2000),
            theme: theme(),
          );
          final Evaluation r = await specifiedTextContrastGuideline.evaluate(
            tester,
          );
          expect(r.passed, isTrue, reason: r.reason);
        });
      }
    }
  });

  testWidgets('öffnet sich als Blatt mit Titel und allen zehn Leveln', (
    tester,
  ) async {
    await pumpSheet(tester, xp: 130);

    expect(find.byType(LevelPathSheet), findsOneWidget);
    expect(find.text('Dein Weg'), findsOneWidget);
    expect(find.byType(LevelPathRow), findsNWidgets(10));
  });

  testWidgets('E-330: ohne bekannten Stand behauptet keine Zeile einen', (
    tester,
  ) async {
    await pumpSheet(tester, xp: null, account: 'anna');

    expect(find.byType(LevelPathRow), findsNWidgets(10));
    expect(find.text('Du'), findsNothing);
    expect(find.text('Erreicht'), findsNothing);
    expect(find.textContaining('Noch '), findsNothing);
  });

  testWidgets('erreichte Level, das eigene mit „Du“, offene mit „Noch n“', (
    tester,
  ) async {
    // 130 XP: Level 3 „Entdecker“. Bis Level 4 (220) fehlen 90 XP, also 9.
    await pumpSheet(tester, xp: 130);

    Finder row(int level) => find.byWidgetPredicate(
      (w) => w is LevelPathRow && w.tier.level == level,
    );
    expect(
      find.descendant(of: row(1), matching: find.text('Erreicht')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row(3), matching: find.text('Du')),
      findsOneWidget,
    );
    expect(find.text('Du'), findsOneWidget);
    await tester.ensureVisible(row(4));
    expect(
      find.descendant(of: row(4), matching: find.text('Noch 9 Geschichten')),
      findsOneWidget,
    );
    await tester.ensureVisible(row(10));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row(10), matching: find.text('Noch 187 Geschichten')),
      findsOneWidget,
    );
  });

  testWidgets('eine einzelne Geschichte steht in der Einzahl', (tester) async {
    await pumpSheet(tester, xp: 40);
    expect(find.text('Noch 1 Geschichte'), findsOneWidget);
  });

  testWidgets('mit Konto: Münzen vom Server, Freischaltungen, „Zum Kiosk“', (
    tester,
  ) async {
    kiosk.rewards['anna'] = const LevelRewards(
      xp: 130,
      level: 3,
      steps: <LevelReward>[
        LevelReward(level: 2, minXp: 40, coins: 50, paidCoins: 50),
        LevelReward(level: 3, minXp: 120, coins: 100, paidCoins: 100),
        LevelReward(level: 5, minXp: 350, coins: 250),
      ],
    );
    var opened = 0;
    await pumpSheet(
      tester,
      xp: 130,
      account: 'anna',
      onOpenKiosk: () => opened++,
    );

    expect(
      find.textContaining('Jede gesammelte Geschichte bringt 10 XP.'),
      findsOneWidget,
    );
    expect(findSymbolText('+50'), findsOneWidget);
    expect(findSymbolText('+100'), findsOneWidget);
    await tester.scrollUntilVisible(
      findSymbolText('Entdecker-Mantel'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(findSymbolText('+250'), findsOneWidget);
    await tester.scrollUntilVisible(
      findSymbolText('Zum Kiosk'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(findSymbolText('Zum Kiosk'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.byType(LevelPathSheet), findsNothing);
  });

  testWidgets('E-877: tausend Coins mit Punkt', (tester) async {
    kiosk.rewards['anna'] = const LevelRewards(
      xp: 130,
      level: 3,
      steps: <LevelReward>[LevelReward(level: 2, minXp: 40, coins: 1000)],
    );
    await pumpSheet(tester, xp: 130, account: 'anna');
    expect(findSymbolText('+1.000'), findsOneWidget);
  });

  testWidgets('als Gast ohne Münzen, ohne Kiosk, ohne Münz-Versprechen (J4)', (
    tester,
  ) async {
    await pumpSheet(tester, xp: 130);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(find.byType(AppCoin), findsNothing);
    expect(find.textContaining('Kiosk'), findsNothing);
    expect(find.textContaining('Coins'), findsNothing);
    // P121, Fund 1: „Noch 9 Geschichten“ stimmt nur mit diesem Satz.
    expect(
      find.text('Dein Level steigt erst, wenn du mit einem Konto sammelst.'),
      findsOneWidget,
    );
    // Der Titel ist keine Münze und bleibt: „Titel „Legende““.
    expect(findSymbolText('Titel „Legende“'), findsOneWidget);
  });

  testWidgets('auf Englisch mit englischen Namen und Texten', (tester) async {
    await pumpSheet(tester, xp: 40, language: AppLanguage.en);
    expect(find.text('Your path'), findsOneWidget);
    expect(find.text('Day Tourist'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('1 story to go'), findsOneWidget);
    expect(findSymbolText('Title “Curious”'), findsOneWidget);
    expect(find.textContaining('Tagestourist'), findsNothing);
  });

  testWidgets('Schließen-Knopf schließt das Blatt', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpSheet(tester);
    await tester.tap(find.bySemanticsLabel('Schließen'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelPathSheet), findsNothing);
    handle.dispose();
  });

  testWidgets(
    '320 Pixel bei Schrift 2.0: kein Überlauf, bis unten erreichbar',
    (tester) async {
      await pumpSheet(
        tester,
        xp: 600,
        size: const Size(320, 568),
        textScale: 2,
      );
      expect(find.byType(LevelPathSheet), findsOneWidget);
      final Finder last = find.byWidgetPredicate(
        (w) => w is LevelPathRow && w.tier.level == 10,
      );
      await tester.scrollUntilVisible(
        last,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(last).right, lessThanOrEqualTo(320));
    },
  );
}
