import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/presentation/widgets/player_card_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';

const RankedPlayer _anna = RankedPlayer(
  handle: 'h-anna',
  username: 'Anna',
  score: 30,
  rank: 1,
  medals: <RankedMedal>[
    RankedMedal(key: 'nightowl', title: 'Nachtwächter'),
    RankedMedal(key: 'unbekannt', title: 'Aus der Datenbank'),
  ],
);

/// Die Spielerkarte (P10). Hier nur die Lesbarkeit (P67); Verhalten prüfen
/// `leaderboard_section_test.dart` und `profile_page_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpCard(
    WidgetTester tester, {
    required ThemeData theme,
    required RankedPlayer? fresh,
  }) async {
    tester.view
      ..physicalSize = const Size(390 * 3, 844 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          progressionAccountProvider.overrideWithValue(null),
          playerCardProvider(_anna.handle).overrideWith((ref) async => fresh),
        ],
        child: MaterialApp.router(
          theme: theme,
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => showPlayerCardSheet(context, _anna),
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
    expect(find.byType(PlayerCardSheet), findsOneWidget);
  }

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    Future<void> expectReadable(WidgetTester tester) async {
      final Evaluation r = await specifiedTextContrastGuideline.evaluate(
        tester,
      );
      expect(r.passed, isTrue, reason: r.reason);
    }

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name, mit Vitrine', (WidgetTester tester) async {
        await pumpCard(tester, theme: theme(), fresh: _anna);
        expect(find.text('Anna'), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, nicht mehr da', (WidgetTester tester) async {
        await pumpCard(tester, theme: theme(), fresh: null);
        expect(find.text('Anna'), findsNothing);
        await expectReadable(tester);
      });
    }
  });
}
