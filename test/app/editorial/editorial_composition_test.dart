import 'package:fact_app/app/editorial/editorial_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Geschichte nebenan, die die Redaktion zum Vergleich liest (P141).
void main() {
  Future<void> pump(WidgetTester tester, Fact? fact) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        factByIdProvider(const FactId(7)).overrideWith((ref) => fact),
      ],
      child: MaterialApp(
        theme: FactTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(child: EditorialNearbyStory(factId: 7)),
        ),
      ),
    ),
  );

  testWidgets('steht ganz da, mit allen Teilen', (tester) async {
    await pump(
      tester,
      const Fact(
        id: FactId(7),
        categoryId: 'arch',
        content: FactText(
          title: 'Der Brunnen',
          body: 'Er ist trocken.',
          bodyToday: 'Heute stehen Blumen darin.',
        ),
        heroColors: <String>['#2C1810', '#0E0A06'],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Der Brunnen'), findsOneWidget);
    expect(
      find.text('Er ist trocken.\n\nHeute stehen Blumen darin.'),
      findsOneWidget,
    );
  });

  testWidgets('ist sie nicht zu laden, steht das da', (tester) async {
    await pump(tester, null);
    await tester.pumpAndSettle();
    expect(find.textContaining('gerade nicht laden'), findsOneWidget);
  });
}
