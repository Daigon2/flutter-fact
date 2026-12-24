import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';
import 'package:fact_app/features/daily/presentation/daily_city_extras.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/symbols.dart';
import '../fake_daily_repository.dart';

/// Reiseliste, „Mehr über …“, „Mehr aus einer Stadt“ und der Hinweis zum
/// gesammelten Fakt im Vollbild (P64).
void main() {
  late FakeDailyRepository server;
  late InMemoryTripWishlistStore wishes;
  late List<String> opened;

  DailyQuestion q(String id, String city) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: DailyFormat.trueFalse,
    teaser: 'Anreißer $id',
    question: 'Frage $id',
    cityId: city,
    choices: const <DailyChoice>[
      DailyChoice(id: 'c1', label: 'Nein'),
      DailyChoice(id: 'c2', label: 'Ja'),
    ],
  );

  // Die Fälschung nennt als Stadt `stadt-<Geschichte>`.
  const Map<String, DailyCityInfo> cities = <String, DailyCityInfo>{
    'stadt-h': DailyCityInfo(
      name: 'Rom',
      names: <String, String>{'en': 'Rome'},
      hasIntro: true,
    ),
    'stadt-a': DailyCityInfo(name: 'Paris'),
    'paris': DailyCityInfo(name: 'Paris'),
    'wien': DailyCityInfo(name: 'Wien'),
  };

  setUp(() {
    server = FakeDailyRepository(
      DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(question: q('h', 'stadt-h')),
        next: <DailyQuestion>[q('a', 'paris'), q('b', 'paris'), q('c', 'wien')],
      ),
    );
    wishes = InMemoryTripWishlistStore();
    opened = <String>[];
  });

  Future<void> pump(
    WidgetTester tester, {
    Set<int> collected = const <int>{},
    bool dark = false,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
        dailyCitiesProvider.overrideWithValue(cities),
        dailyCollectedFactIdsProvider.overrideWithValue(collected),
        tripWishlistStoreProvider.overrideWithValue(wishes),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: dark ? FactTheme.dark() : FactTheme.light(),
          home: DailyPage(
            onClose: () {},
            onBackToMap: () {},
            onOpenCity: opened.add,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Bis ganz ins Bild, sonst trifft ein Tipp am Rand daneben.
  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // In die Mitte: unten liegt der Knopf „Nächste Geschichte“ darüber.
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.4);
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester) async {
    await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('vor der Auflösung nichts davon', (WidgetTester tester) async {
    await pump(tester);
    expect(find.byKey(DailyStoryCityActions.wishKey), findsNothing);
    expect(find.byKey(DailyStoryCityActions.moreKey), findsNothing);
    expect(find.byKey(DailyCityStrip.chipKey('paris')), findsNothing);
  });

  testWidgets('Stadt merken und wieder herausnehmen, mit Meldung', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await answer(tester);
    await show(tester, find.byKey(DailyStoryCityActions.wishKey));
    expect(findSymbolText('Stadt für meine Reise merken'), findsOneWidget);

    await tester.tap(find.byKey(DailyStoryCityActions.wishKey));
    await tester.pump();
    expect(wishes.read(null), <String>['stadt-h']);
    expect(findSymbolText('Stadt gemerkt'), findsOneWidget);
    expect(find.text('Rom ist auf deiner Reiseliste'), findsOneWidget);
    await show(tester, find.byKey(DailyWishList.entryKey('stadt-h')));
    await tester.scrollUntilVisible(
      find.byKey(DailyStoryCityActions.wishKey),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await show(tester, find.byKey(DailyStoryCityActions.wishKey));

    await tester.tap(find.byKey(DailyStoryCityActions.wishKey));
    await tester.pump();
    expect(wishes.read(null), isEmpty);
    // Die erste Meldung geht, dann kommt die zweite.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Rom von der Reiseliste genommen'), findsOneWidget);
  });

  testWidgets('„Mehr über …“ nur mit Intro, und es öffnet die Stadt', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await answer(tester);
    await show(tester, find.byKey(DailyStoryCityActions.moreKey));
    expect(findTextWithSymbolAfter('Mehr über Rom'), findsOneWidget);
    await tester.tap(find.byKey(DailyStoryCityActions.moreKey));
    expect(opened, <String>['stadt-h']);

    await show(tester, find.byKey(DailyPage.nextKey));
    await tester.tap(find.byKey(DailyPage.nextKey));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel a'), findsOneWidget);
    expect(
      find.byKey(DailyStoryCityActions.moreKey),
      findsNothing,
      reason: 'Paris hat kein Intro',
    );
  });

  testWidgets('„Hast du schon vor Ort gesammelt“ nur zum gesammelten Fakt', (
    WidgetTester tester,
  ) async {
    await pump(tester, collected: <int>{7});
    await answer(tester);
    expect(find.byKey(DailyStoryCityActions.collectedKey), findsNothing);
  });

  testWidgets('„Mehr aus einer Stadt“: Wahl führt in die Stadt, Kopfzeile '
      'sagt es, „Alle Städte“ hebt sie auf', (WidgetTester tester) async {
    // Klein genug, dass auch die neue Geschichte länger ist als der Schirm.
    tester.view
      ..physicalSize = const Size(360, 420)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    await answer(tester);
    await show(tester, find.byKey(DailyCityStrip.chipKey('paris')));
    expect(
      find.descendant(
        of: find.byKey(DailyCityStrip.chipKey('paris')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(DailyCityStrip.chipKey('paris')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel a'), findsOneWidget);
    expect(find.text('MEHR AUS DIESER STADT'), findsOneWidget);
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      0,
      reason: 'die neue Geschichte beginnt oben',
    );

    await show(tester, find.byKey(DailyCityStrip.allKey));
    await tester.tap(find.byKey(DailyCityStrip.allKey));
    await tester.pump();
    expect(find.byKey(DailyCityStrip.allKey), findsNothing);
  });

  testWidgets('die Reiseliste zeigt auch Städte ohne Intro und öffnet sie', (
    WidgetTester tester,
  ) async {
    await wishes.write(null, <String>['wien', 'unbekannt']);
    await pump(tester);
    await show(tester, find.byKey(DailyWishList.entryKey('wien')));
    expect(findSymbolText('Wien'), findsOneWidget);
    expect(find.byKey(DailyWishList.entryKey('unbekannt')), findsNothing);
    await tester.tap(find.byKey(DailyWishList.entryKey('wien')));
    expect(opened, <String>['wien']);
  });

  for (final bool dark in <bool>[false, true]) {
    testWidgets(
      'Barrierefreiheit mit allem, ${dark ? 'dunkel' : 'hell'} (P57)',
      (WidgetTester tester) async {
        // So hoch, dass nichts hinter dem Knopf unten steht.
        tester.view
          ..physicalSize = const Size(800, 2000)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await wishes.write(null, <String>['stadt-h', 'wien']);
        server.revealFactId = 7;
        await pump(tester, collected: <int>{7}, dark: dark);
        await answer(tester);
        expect(find.byKey(DailyStoryCityActions.collectedKey), findsOneWidget);
        await show(tester, find.byKey(DailyCityStrip.chipKey('paris')));
        await tester.tap(find.byKey(DailyCityStrip.chipKey('paris')));
        await tester.pump();
        await tester.pump();
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
        await show(tester, find.byKey(DailyCityStrip.allKey));
        await tester.pump();
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      },
    );
  }
}
