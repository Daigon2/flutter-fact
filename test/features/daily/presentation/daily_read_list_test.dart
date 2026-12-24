import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/presentation/daily_read_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../fake_daily_repository.dart';

/// „Schon gelesen“ am Buchdeckel (P63), `daily-story.jsx:419-458`.
void main() {
  setUpAll(loadAppFonts);

  late FakeDailyRepository server;

  setUp(() {
    server = FakeDailyRepository(DailyFeed(serverDay: FakeDailyRepository.day));
  });

  DailyEntry entry(String id, {String city = 'goe', String lang = 'de'}) =>
      DailyEntry(
        question: dailyQuestion(id),
        reveal: DailyReveal(
          title: lang == 'de' ? 'Titel $id' : 'Title $id',
          body: lang == 'de' ? 'Text $id' : 'Body $id',
          source: 'Archiv',
          cityId: city,
        ),
      );

  Future<void> pumpList(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    String? account = 'konto-a',
  }) async {
    tester.view
      ..physicalSize = const Size(390, 900) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          dailyRepositoryProvider.overrideWithValue(server),
          dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
          dailyAccountProvider.overrideWithValue(account),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(
            // Der dunkelste und der hellste Deckel-Grund liegen beide unter
            // Weiß mit 85 Prozent; geprüft wird auf dem Münchner Blau.
            backgroundColor: Color(0xFF0D3A6B),
            body: SingleChildScrollView(child: DailyReadList(cityId: 'goe')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ohne gelesene Geschichte der Stadt steht nichts da', (
    tester,
  ) async {
    server.historyResult['de'] = <DailyEntry>[entry('a', city: 'muc')];
    await pumpList(tester);
    expect(find.byKey(DailyReadList.listKey), findsNothing);
  });

  testWidgets('E-916: der Pfeil klebt nicht am Titel', (tester) async {
    server.historyResult['de'] = <DailyEntry>[entry('a')];
    await pumpList(tester);
    expect(
      tester.getRect(find.text('›')).left -
          tester.getRect(find.text('Titel a')).right,
      greaterThanOrEqualTo(8),
    );
  });

  testWidgets('Kopf mit Zahl, drei Einträge, dann „Alle 4 zeigen“ und zurück', (
    tester,
  ) async {
    server.historyResult['de'] = <DailyEntry>[
      for (final String id in <String>['a', 'b', 'c', 'd']) entry(id),
    ];
    await pumpList(tester);

    expect(find.text('SCHON GELESEN · 4'), findsOneWidget);
    expect(
      find.text('Aus der Geschichte des Tages. Gesammelt wird vor Ort.'),
      findsOneWidget,
    );
    expect(find.text('Titel c'), findsOneWidget);
    expect(find.text('Titel d'), findsNothing);
    await expectMeetsGuidelines(tester);

    await tester.tap(find.text('Alle 4 zeigen'));
    await tester.pumpAndSettle();
    expect(find.text('Titel d'), findsOneWidget);

    await tester.tap(find.text('Weniger zeigen'));
    await tester.pumpAndSettle();
    expect(find.text('Titel d'), findsNothing);
  });

  testWidgets('bis drei Einträge gibt es keinen Knopf „Alle zeigen“', (
    tester,
  ) async {
    server.historyResult['de'] = <DailyEntry>[
      entry('a'),
      entry('b'),
      entry('c'),
    ];
    await pumpList(tester);
    expect(find.text('Titel b'), findsOneWidget);
    expect(find.byKey(DailyReadList.toggleKey), findsNothing);
  });

  testWidgets('Antippen öffnet die Geschichte zum Lesen, ohne Rätsel', (
    tester,
  ) async {
    server.historyResult['de'] = <DailyEntry>[entry('a')];
    await pumpList(tester);

    await tester.tap(find.text('Titel a'));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyReadList.sheetKey), findsOneWidget);
    expect(find.text('Text a'), findsOneWidget);
    expect(find.text('Quelle: Archiv'), findsOneWidget);
    expect(server.calls, isEmpty, reason: 'nichts wird neu abgegeben');
    await expectMeetsGuidelines(tester);
  });

  testWidgets('auf Englisch englisch', (tester) async {
    server.historyResult['en'] = <DailyEntry>[
      for (final String id in <String>['a', 'b', 'c', 'd'])
        entry(id, lang: 'en'),
    ];
    await pumpList(tester, language: AppLanguage.en);

    expect(find.text('ALREADY READ · 4'), findsOneWidget);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('Show all 4'), findsOneWidget);
  });
}
