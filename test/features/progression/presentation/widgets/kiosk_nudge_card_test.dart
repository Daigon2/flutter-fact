import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_nudge_store.dart';
import 'package:fact_app/features/progression/presentation/widgets/kiosk_nudge_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';

/// Die Karte zum Kiosk-Hinweis (P131e).
void main() {
  setUpAll(loadAppFonts);

  late InMemoryKioskNudgeStore store;
  late int opened;
  setUp(() {
    store = InMemoryKioskNudgeStore();
    opened = 0;
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    double textScale = 1,
    bool onScreen = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          kioskNudgeStoreProvider.overrideWithValue(store),
          progressionAccountProvider.overrideWithValue('a'),
          knownProgressProvider.overrideWithValue(
            const ProgressSnapshot(coinBalance: 120, xp: 0, score: 0),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: Scaffold(
              body: Center(
                child: TickerMode(
                  enabled: onScreen,
                  child: KioskNudgeCard(onOpenKiosk: () => opened++),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(KioskNudgeCard)),
    );
  }

  testWidgets('gilt erst als gesehen, wenn er zu sehen ist', (tester) async {
    await pump(tester, onScreen: false);
    expect(store.wasShown('a'), isFalse);
    await pump(tester);
    expect(store.wasShown('a'), isTrue);
  });

  testWidgets('„Zum Kiosk“ öffnet, beide Knöpfe schließen', (tester) async {
    ProviderContainer container = await pump(tester);
    container.listen(kioskNudgeProvider, (_, _) {});
    await tester.tap(find.byKey(KioskNudgeCard.closeKey));
    expect(container.read(kioskNudgeProvider), isFalse);
    expect(opened, 0);

    store = InMemoryKioskNudgeStore();
    container = await pump(tester);
    container.listen(kioskNudgeProvider, (_, _) {});
    await tester.tap(find.byKey(KioskNudgeCard.openKey));
    expect(container.read(kioskNudgeProvider), isFalse);
    expect(opened, 1);
  });

  testWidgets('320 breit, bis Schrift 3.0, hell und dunkel', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final SemanticsHandle semantics = tester.ensureSemantics();
    for (final (ThemeData theme, double scale, AppLanguage language)
        in <(ThemeData, double, AppLanguage)>[
          (FactTheme.light(), 1, AppLanguage.de),
          (FactTheme.dark(), 1, AppLanguage.en),
          (FactTheme.light(), 3, AppLanguage.en),
          (FactTheme.dark(), 3, AppLanguage.de),
        ]) {
      await pump(tester, theme: theme, textScale: scale, language: language);
      expect(tester.takeException(), isNull);
      await expectMeetsGuidelines(tester);
    }
    semantics.dispose();
  });
}
