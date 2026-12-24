import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';
import 'package:fact_app/features/daily/presentation/daily_city_extras.dart';
import 'package:fact_app/features/daily/presentation/daily_header.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/daily/presentation/daily_today_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../../../support/unbroken_words.dart';
import '../fake_daily_repository.dart';

/// Das Vollbild wie im heutigen Prototyp (P123): Bild der Stadt, Stempel,
/// Leiste, Knopf unten und die Bewegungen.
void main() {
  setUpAll(loadAppFonts);

  const String asset = 'assets/city/regensburg_1.jpg';
  const Map<String, DailyCityInfo> cities = <String, DailyCityInfo>{
    'stadt-h': DailyCityInfo(
      name: 'Regensburg',
      hasIntro: true,
      pictureAsset: asset,
    ),
    'stadt-a': DailyCityInfo(name: 'Göttingen'),
    'stadt-b': DailyCityInfo(name: 'Erfurt'),
  };

  DailyQuestion question(
    String id, {
    DailyFormat format = DailyFormat.trueFalse,
  }) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: format,
    teaser: 'Anreißer $id',
    question: 'Stimmt das mit den Sehenswürdigkeiten?',
    // Der Server verrät die Stadt bei „Welche Stadt?“ erst danach.
    cityId: format == DailyFormat.city ? null : 'stadt-$id',
    minimum: format == DailyFormat.estimate ? 0 : null,
    maximum: format == DailyFormat.estimate ? 1000 : null,
    step: format == DailyFormat.estimate ? 10 : null,
    unit: format == DailyFormat.estimate ? 'Stufen' : null,
    choices: const <DailyChoice>[
      DailyChoice(id: 'c1', label: 'Nein'),
      DailyChoice(id: 'c2', label: 'Ja'),
    ],
  );

  Future<void> pump(
    WidgetTester tester, {
    DailyQuestion? today,
    List<DailyQuestion>? next,
    Size size = const Size(390, 844),
    double scale = 1,
    bool dark = false,
    bool still = false,
    List<String> wishes = const <String>[],
    String creditText = 'Nachweis stadt-h',
    Widget? home,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final InMemoryTripWishlistStore store = InMemoryTripWishlistStore();
    await store.write(null, wishes);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(
          FakeDailyRepository(
            DailyFeed(
              serverDay: FakeDailyRepository.day,
              today: DailyEntry(question: today ?? question('h')),
              next: next ?? <DailyQuestion>[question('a'), question('b')],
            ),
          ),
        ),
        dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
        dailyCitiesProvider.overrideWithValue(cities),
        tripWishlistStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: dark ? FactTheme.dark() : FactTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: still,
            ),
            child: child!,
          ),
          home:
              home ??
              DailyPage(
                onClose: () {},
                onBackToMap: () {},
                onOpenCity: (_) {},
                creditBuilder: (_, String id) => id == 'stadt-h'
                    ? ColoredBox(
                        color: Colors.black,
                        child: Text(
                          creditText,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : null,
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester, [String choice = 'c2']) async {
    final Finder button = find.byKey(DailyPage.choiceKey(choice));
    await tester.scrollUntilVisible(
      button,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump();
  }

  Finder picture(String path) => find.byWidgetPredicate(
    (Widget widget) =>
        widget is Image &&
        widget.image is AssetImage &&
        (widget.image as AssetImage).assetName == path,
  );

  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)),
      )
      .fold(1, (double all, Opacity widget) => all * widget.opacity);

  group('Der Kopf', () {
    testWidgets('230 hoch, mit Stadtbild, Name und Nachweis', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(tester.getSize(find.byType(DailyHeader)), const Size(390, 230));
      expect(
        find.descendant(of: find.byType(DailyHeader), matching: picture(asset)),
        findsOneWidget,
      );
      expect(find.text('Regensburg'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Regensburg')).style!.fontSize, 30);
      expect(find.text('Nachweis stadt-h'), findsOneWidget);
    });

    testWidgets('„Welche Stadt?“ verrät vor der Antwort weder Name noch Bild', (
      WidgetTester tester,
    ) async {
      await pump(tester, today: question('h', format: DailyFormat.city));
      expect(find.byKey(DailyHeader.mysteryKey), findsOneWidget);
      expect(find.text('Regensburg'), findsNothing);
      expect(picture(asset), findsNothing);
      expect(find.text('Nachweis stadt-h'), findsNothing);

      await answer(tester);
      expect(find.byKey(DailyHeader.mysteryKey), findsNothing);
      expect(find.text('Regensburg'), findsWidgets);
      final Finder shown = find.descendant(
        of: find.byType(DailyHeader),
        matching: picture(asset),
      );
      expect(opacityOf(tester, shown), 0, reason: 'das Bild blendet ein');
      await tester.pump(const Duration(milliseconds: 600));
      expect(opacityOf(tester, shown), 1);
    });

    testWidgets('eine Stadt ohne Bild behält Verlauf und Name', (
      WidgetTester tester,
    ) async {
      await pump(tester, today: question('a'));
      expect(find.text('Göttingen'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DailyHeader),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(find.text('Nachweis stadt-a'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Der Stempel', () {
    double scaleOf(WidgetTester tester) => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byKey(DailyHeader.stampKey),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[0];

    testWidgets('fällt in 0,42 s auf das Bild, nach 0,12 s Pause', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(find.byKey(DailyHeader.stampKey), findsNothing);
      await answer(tester);
      final Finder text = find.text('RICHTIG!');
      expect(opacityOf(tester, text), 0);
      await tester.pump(const Duration(milliseconds: 120));
      expect(scaleOf(tester), closeTo(2.3, 0.01));
      // 60 % von 420 ms: 0,94, danach auf 1.
      await tester.pump(const Duration(milliseconds: 252));
      expect(scaleOf(tester), closeTo(0.94, 0.02));
      await tester.pump(const Duration(milliseconds: 168));
      expect(scaleOf(tester), closeTo(1, 0.001));
      expect(opacityOf(tester, text), 1);
    });

    testWidgets('ohne Bewegung steht er sofort', (WidgetTester tester) async {
      await pump(tester, still: true);
      await answer(tester);
      expect(opacityOf(tester, find.text('RICHTIG!')), 1);
      expect(
        opacityOf(tester, find.byKey(DailyPage.storyKey)),
        1,
        reason: 'auch die Geschichte',
      );
    });
  });

  testWidgets('die Zeile im Reisebuch zeigt das Bild der Stadt', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      home: Scaffold(body: DailyTodayRow(onOpen: () {})),
    );
    expect(
      tester.getSize(
        find.descendant(
          of: find.byKey(DailyTodayRow.rowKey),
          matching: picture(asset),
        ),
      ),
      const Size.square(52),
    );
  });

  testWidgets('die nächste Geschichte kommt in 0,32 s von rechts', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await answer(tester);
    await tester.tap(find.byKey(DailyPage.nextKey));
    await tester.pump();
    await tester.pump();
    final Finder title = find.text('Göttingen').first;
    final double start = tester.getTopLeft(title).dx;
    expect(start, 56, reason: '20 Rand und 36 Weg');
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getTopLeft(title).dx, inExclusiveRange(20, 56));
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getTopLeft(title).dx, 20);
  });

  testWidgets('der Knopf unten nennt die nächste Stadt, ohne sie zu verraten', (
    WidgetTester tester,
  ) async {
    await pump(tester, still: true);
    expect(find.byKey(DailyPage.nextKey), findsNothing);
    await answer(tester);
    final Finder button = find.byKey(DailyPage.nextKey);
    expect(
      find.descendant(of: button, matching: find.text('GÖTTINGEN')),
      findsOneWidget,
    );
    expect(tester.getSize(button).height, 56);
    expect(tester.getBottomLeft(button).dy, 844 - 16);
  });

  for (final (double scale, Matcher shown) in <(double, Matcher)>[
    (1, findsOneWidget),
    (2, findsNothing),
  ]) {
    testWidgets('der Pfeil am Knopf steht nur, wo er nicht in eine eigene '
        'Zeile fällt, bei $scale (P121, E-622)', (WidgetTester tester) async {
      await pump(tester, still: true, scale: scale);
      await answer(tester);
      expect(
        find.descendant(
          of: find.byKey(DailyPage.nextKey),
          matching: findSymbol(TextSymbols.arrow),
        ),
        shown,
      );
      expect(find.byKey(DailyPage.nextKey), findsOneWidget);
    });
  }

  testWidgets(
    '„Rätselstadt“ steht nur vor einer Karte, die auch fragt (P121)',
    (WidgetTester tester) async {
      await pump(
        tester,
        still: true,
        next: <DailyQuestion>[
          for (int i = 0; i < 6; i++) question('c$i', format: DailyFormat.city),
        ],
      );
      await answer(tester);
      final List<(bool, bool)> seen = <(bool, bool)>[];
      for (int i = 0; i < 4; i++) {
        final bool promised = find
            .descendant(
              of: find.byKey(DailyPage.nextKey),
              matching: find.text('RÄTSELSTADT'),
            )
            .evaluate()
            .isNotEmpty;
        await tester.tap(find.byKey(DailyPage.nextKey));
        await tester.pump();
        await tester.pump();
        final bool asks = find.byKey(DailyPage.skipKey).evaluate().isNotEmpty;
        seen.add((promised, asks));
        if (asks) {
          await answer(tester);
        }
      }
      for (final (bool promised, bool asks) in seen) {
        expect(promised, asks, reason: '$seen');
      }
      expect(seen.where(((bool, bool) s) => s.$2), hasLength(1));
    },
  );

  testWidgets('eine Stadt steht in der Einzahl (P121, Fund 25)', (
    WidgetTester tester,
  ) async {
    await pump(tester, still: true);
    await answer(tester);

    expect(
      find.text('Stadt kennengelernt', skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.text('Städte kennengelernt', skipOffstage: false),
      findsNothing,
    );
  });

  group('Beim Scrollen (P121, Fund 20)', () {
    testWidgets('bleibt das × stehen, und nichts läuft durch die Uhr', (
      WidgetTester tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 40);
      addTearDown(tester.view.resetPadding);
      bool closed = false;
      await pump(
        tester,
        still: true,
        size: const Size(390, 500),
        home: DailyPage(
          onClose: () => closed = true,
          onBackToMap: () {},
          onOpenCity: (_) {},
          creditBuilder: (_, _) => null,
        ),
      );
      final Finder close = find.byTooltip('Schließen');
      final Offset before = tester.getCenter(close);
      expect(find.byKey(DailyPage.topBarKey), findsNothing);

      await answer(tester);
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -600),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(tester.getCenter(close), before);
      // Die Leiste deckt Uhr und Akku und liegt hinter dem ×.
      final Rect bar = tester.getRect(find.byKey(DailyPage.topBarKey));
      expect(bar.topLeft, Offset.zero);
      expect(bar.width, 390);
      expect(bar.bottom, greaterThanOrEqualTo(tester.getRect(close).bottom));

      await tester.tap(close);
      expect(closed, isTrue);
    });

    testWidgets('die nächste Geschichte beginnt wieder ohne Leiste', (
      WidgetTester tester,
    ) async {
      await pump(tester, still: true, size: const Size(390, 500));
      await answer(tester);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.byKey(DailyPage.topBarKey), findsOneWidget);

      await tester.tap(find.byKey(DailyPage.nextKey));
      await tester.pumpAndSettle();
      expect(find.byKey(DailyPage.topBarKey), findsNothing);
    });
  });

  testWidgets('nach links wischen führt weiter, vor der Antwort nicht', (
    WidgetTester tester,
  ) async {
    await pump(tester, still: true);
    await tester.drag(find.byType(DailyHeader), const Offset(-120, 0));
    await tester.pump();
    expect(find.text('Regensburg'), findsOneWidget);
    await answer(tester);
    await tester.drag(find.byType(DailyHeader), const Offset(-120, 0));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel a'), findsOneWidget);
  });

  testWidgets('ist alles gelesen, steht das Ende auf der Seite statt eines '
      'Knopfs ins Leere', (WidgetTester tester) async {
    await pump(tester, next: const <DailyQuestion>[], still: true);
    await answer(tester);
    expect(find.byKey(DailyPage.nextKey), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Zurück zur Karte'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('nach der Antwort rückt die Geschichte ins Bild', (
    WidgetTester tester,
  ) async {
    await pump(tester, size: const Size(390, 600));
    await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
    await tester.pump();
    await tester.pump();
    final ScrollPosition position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.pixels, 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(position.pixels, 0, reason: 'erst 0,7 s den Stempel ansehen');
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(100));
  });

  testWidgets('Maße aus der Quelle', (WidgetTester tester) async {
    await pump(tester, still: true, wishes: <String>['stadt-b']);
    double size(Finder finder) => tester.widget<Text>(finder).style!.fontSize!;
    expect(size(find.text('Stimmt das mit den Sehenswürdigkeiten?')), 20);
    expect(size(find.text('Ja')), 15.5);
    expect(
      tester.getSize(find.byKey(DailyPage.choiceKey('c1'))),
      const Size(350, 54),
    );
    await answer(tester);
    expect(size(find.text('Titel h')), 25);
    await tester.scrollUntilVisible(
      find.byKey(DailyCityStrip.chipKey('stadt-b')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSize(find.byKey(DailyCityStrip.chipKey('stadt-b'))).height,
      48,
      reason: '44 sichtbar, 48 für den Finger',
    );
  });

  testWidgets('große Schrift: ein langer Nachweis liegt nicht auf der Zeile '
      'über dem Namen', (WidgetTester tester) async {
    const String credit = 'Ein sehr langer Name der Fotografin · CC BY-SA 4.0';
    await pump(
      tester,
      size: const Size(320, 700),
      scale: 2,
      still: true,
      creditText: credit,
    );
    final Rect above = tester.getRect(find.text(credit));
    final Rect kicker = tester.getRect(
      find.descendant(
        of: find.byType(DailyHeader),
        matching: find.text('GESCHICHTE DES TAGES'),
      ),
    );
    expect(above.bottom, lessThanOrEqualTo(kicker.top));
    expect(
      above.right,
      lessThanOrEqualTo(tester.getRect(find.byIcon(Icons.close)).left),
    );
  });

  for (final DailyFormat format in <DailyFormat>[
    DailyFormat.trueFalse,
    DailyFormat.estimate,
    DailyFormat.city,
  ]) {
    for (final (double width, double scale) in <(double, double)>[
      (390, 1),
      (320, 1),
      (390, 2),
      (320, 2.3),
    ]) {
      testWidgets('${format.name}: kein Wort bricht und nichts läuft über, '
          '$width bei $scale', (WidgetTester tester) async {
        await pump(
          tester,
          today: question('h', format: format),
          size: Size(width, 700),
          scale: scale,
          still: true,
          wishes: <String>['stadt-b'],
        );
        Future<void> walk() async {
          final ScrollPosition position = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          position.jumpTo(0);
          await tester.pump();
          while (true) {
            expect(tester.takeException(), isNull);
            expectNoBrokenWords(tester);
            if (position.pixels >= position.maxScrollExtent) {
              break;
            }
            position.jumpTo(
              (position.pixels + 400).clamp(0, position.maxScrollExtent),
            );
            await tester.pump();
          }
        }

        await walk();
        if (format == DailyFormat.estimate) {
          final Finder skip = find.byKey(DailyPage.skipKey);
          await tester.ensureVisible(skip);
          await tester.pump();
          await tester.tap(skip);
          await tester.pump();
          await tester.pump();
        } else {
          await answer(tester);
        }
        expect(find.byKey(DailyPage.nextKey), findsOneWidget);
        await walk();
      });
    }
  }

  for (final bool dark in <bool>[false, true]) {
    testWidgets('Kontrast und Tippflächen, ${dark ? 'dunkel' : 'hell'}', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        dark: dark,
        still: true,
        wishes: <String>['stadt-b'],
        // So hoch, dass nichts hinter dem Knopf unten steht.
        size: const Size(390, 1700),
      );
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      await answer(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }
}
