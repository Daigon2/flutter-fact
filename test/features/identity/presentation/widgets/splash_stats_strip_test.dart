import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_stats_strip.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Kennzahlen-Streifen mit Zahlen aus den Daten, P34
/// (`screen-auth.jsx:416-432`, `f1265cf`).
void main() {
  Future<void> pump(
    WidgetTester tester,
    FactCatalogStats? stats, {
    AppLanguage language = AppLanguage.de,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 346,
          child: SplashStatsStrip(
            strings: AppStrings.of(language),
            stats: stats,
          ),
        ),
      ),
    ),
  );

  group('Beschriftung der Fakten-Zahl', () {
    test('ab zehn auf Zehner abgerundet mit Plus, darunter genau', () {
      // `n >= 10 ? (Math.floor(n / 10) * 10) + '+' : String(n)`.
      expect(SplashStatsStrip.factsLabel(1), '1');
      expect(SplashStatsStrip.factsLabel(9), '9');
      expect(SplashStatsStrip.factsLabel(10), '10+');
      expect(SplashStatsStrip.factsLabel(19), '10+');
      expect(SplashStatsStrip.factsLabel(957), '950+');
      expect(SplashStatsStrip.factsLabel(1230), '1230+');
    });
  });

  testWidgets('ein Vorleser hört Zahl und Wort zusammen (P121, E-621)', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(tester, const FactCatalogStats(factCount: 60, cityCount: 2));
    expect(find.semantics.byLabel('60+\nFAKTEN'), findsOne);
    expect(find.semantics.byLabel('2\nSTÄDTE'), findsOne);
    handle.dispose();
  });

  group('Ladezustand und leere Daten', () {
    testWidgets('ohne Zahlen, also beim Laden oder nach Fehlschlag, nichts', (
      tester,
    ) async {
      await pump(tester, null);
      expect(find.text('FAKTEN'), findsNothing);
      expect(SplashStatsStrip.isShown(null), isFalse);
    });

    testWidgets('ohne Fakten kein Streifen, keine falsche Null', (
      tester,
    ) async {
      const empty = FactCatalogStats(factCount: 0, cityCount: 0);
      await pump(tester, empty);
      expect(find.text('0'), findsNothing);
      expect(find.text('FAKTEN'), findsNothing);
      expect(SplashStatsStrip.isShown(empty), isFalse);
    });

    testWidgets('ohne Stadt fehlt nur die Städte-Zelle', (tester) async {
      await pump(tester, const FactCatalogStats(factCount: 3, cityCount: 0));
      expect(find.text('3'), findsOneWidget);
      expect(find.text('FAKTEN'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('STÄDTE'), findsNothing);
    });
  });

  group('Zahlen und Sprache', () {
    testWidgets('Deutsch: Zahlen aus den Daten, nicht 950+ und 4', (
      tester,
    ) async {
      await pump(tester, const FactCatalogStats(factCount: 1284, cityCount: 6));
      expect(find.text('1280+'), findsOneWidget);
      expect(find.text('FAKTEN'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('STÄDTE'), findsOneWidget);
      expect(find.text('950+'), findsNothing);
    });

    testWidgets('Englisch', (tester) async {
      await pump(
        tester,
        const FactCatalogStats(factCount: 57, cityCount: 2),
        language: AppLanguage.en,
      );
      expect(find.text('50+'), findsOneWidget);
      expect(find.text('STORIES'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('CITIES'), findsOneWidget);
    });

    testWidgets('eine Stadt steht in der Einzahl, in beiden Sprachen', (
      tester,
    ) async {
      // `tn('splash.citiesWord', n)`: `.one` bei genau 1.
      const one = FactCatalogStats(factCount: 40, cityCount: 1);
      await pump(tester, one);
      expect(find.text('STADT'), findsOneWidget);
      expect(find.text('STÄDTE'), findsNothing);

      await pump(tester, one, language: AppLanguage.en);
      expect(find.text('CITY'), findsOneWidget);
      expect(find.text('CITIES'), findsNothing);
    });
  });
}
