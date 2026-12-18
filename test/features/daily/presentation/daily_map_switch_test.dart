import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/daily/application/daily_map_providers.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:fact_app/features/daily/presentation/daily_map_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('der Schalter schaltet Ballon und Karte ab und merkt es sich', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final InMemoryDailyMapSettingsStore store = InMemoryDailyMapSettingsStore(
      const DailyMapSettings(appStarts: 4),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyMapSettingsStoreProvider.overrideWithValue(store),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(body: Center(child: DailyMapSwitch())),
        ),
      ),
    );

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(
      find.bySemanticsLabel(
        AppStrings.of(AppLanguage.de).text('daily.setting'),
      ),
      findsOneWidget,
    );
    final Size size = tester.getSize(find.byType(Switch));
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(store.read().balloonOn, isFalse);
    // Die Zahl der Starts bleibt, nur der Schalter ändert sich.
    expect(store.read().appStarts, 4);
    handle.dispose();
  });
}
