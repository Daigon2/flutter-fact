import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// `flutter_localizations` trägt nicht die App-Texte, aber die Rahmentexte von
/// Material und Cupertino sowie Datums- und Zahlenformate. Diese Verdrahtung
/// muss der aktiven Sprache folgen, sonst steht die halbe Oberfläche auf
/// Deutsch und der Dialog-Abbrechen-Knopf auf Englisch.
void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    AppLanguage language, {
    bool hasLaunched = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          // Vorbedingung: ohne das startet die App auf dem Startbildschirm,
          // und dessen Dauer-Animationen lassen `pumpAndSettle` auflaufen.
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: hasLaunched),
          ),
          // Vorbedingung, keine Erwartung: ohne diese Überschreibung
          // liegt das Tutorial-Overlay über der Shell und verschluckt jeden
          // Tipp auf die Tab-Leiste. Das Flag ist von `fact_has_launched`
          // unabhängig, ein zweites Override reicht also nicht.
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
        ],
        child: const FactApp(),
      ),
    );
    if (hasLaunched) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(seconds: 2));
    }
  }

  testWidgets('Locale folgt der aktiven Sprache', (tester) async {
    await pumpApp(tester, AppLanguage.en);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.locale, const Locale('en'));
    expect(app.supportedLocales, contains(const Locale('de')));
  });

  testWidgets('nach dem Startbildschirm werden die Symbole der Statusleiste '
      'wieder dunkel (E-110)', (tester) async {
    await pumpApp(tester, AppLanguage.de, hasLaunched: false);
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.light);

    await tester.tap(find.text('Ohne Konto erkunden'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    // Nur der Startbildschirm setzte einen Stil, und der blieb danach für die
    // ganze App stehen: weiße Uhr auf heller Karte.
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
  });

  testWidgets('„Bewegung reduzieren“ vom iPhone gilt in der ganzen App (P98)', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, AppLanguage.de);

    expect(
      MediaQuery.disableAnimationsOf(tester.element(find.byType(Scaffold))),
      isTrue,
    );
  });

  testWidgets('Material-Rahmentexte kommen auf Deutsch', (tester) async {
    await pumpApp(tester, AppLanguage.de);

    final context = tester.element(find.byType(Scaffold));
    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'Abbrechen');
  });
}
