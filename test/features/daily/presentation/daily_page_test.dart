import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/number_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/daily/presentation/daily_share_button.dart';
import 'package:fact_app/features/daily/presentation/daily_share_picture.dart';
import 'package:fact_app/features/daily/presentation/daily_today_row.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../services/share/fake_link_sharer.dart';
import '../../../support/accessibility.dart';
import '../../../support/symbols.dart';
import '../fake_daily_repository.dart';

void main() {
  late FakeDailyRepository server;
  late int closed;

  setUp(() {
    server = FakeDailyRepository(
      DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(question: dailyQuestion('h')),
        next: <DailyQuestion>[dailyQuestion('a')],
      ),
    );
    closed = 0;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    FakeLinkSharer? sharer,
    Future<Uint8List> Function(DailyShareCard card)? renderer,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
        if (sharer != null) linkSharerProvider.overrideWithValue(sharer),
        // Ein echtes Bild braucht echte Zeit, die es hier nicht gibt.
        dailyShareRendererProvider.overrideWithValue(
          renderer ?? (DailyShareCard card) async => Uint8List(3),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: FactTheme.light(), home: child),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Widget page() =>
      DailyPage(onClose: () => closed++, onBackToMap: () => closed++);

  testWidgets('Frage, Tipp, Stempel, Geschichte, nächste Geschichte', (
    WidgetTester tester,
  ) async {
    await pump(tester, page());
    expect(find.text('Frage h'), findsOneWidget);
    expect(
      find.byKey(DailyPage.storyKey),
      findsNothing,
      reason: 'vor dem Tipp nichts von der Lösung',
    );

    await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel h'), findsOneWidget);
    expect(find.text('RICHTIG!'), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(DailyPage.nextKey), 200);
    await tester.tap(find.byKey(DailyPage.nextKey));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel a'), findsOneWidget, reason: 'Lese-Karte');
    expect(find.text('Frage a'), findsNothing);
  });

  group('die richtige Antwort sieht nie falsch aus (P121, E-559)', () {
    final DailyQuestion plain = dailyQuestion('h');

    Future<void> answer(
      WidgetTester tester,
      DailyFormat format,
      String choice,
    ) async {
      server.feedResult = DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(
          question: DailyQuestion(
            storyId: plain.storyId,
            versionId: plain.versionId,
            format: format,
            teaser: plain.teaser,
            question: plain.question,
            choices: plain.choices,
          ),
        ),
      );
      await pump(tester, page());
      await tester.tap(find.byKey(DailyPage.choiceKey(choice)));
      await tester.pumpAndSettle();
    }

    Color? borderOf(WidgetTester tester, String choice) => tester
        .widget<OutlinedButton>(find.byKey(DailyPage.choiceKey(choice)))
        .style!
        .side!
        .resolve(<WidgetState>{})!
        .color;

    Finder inChoice(String choice, String text) => find.descendant(
      of: find.byKey(DailyPage.choiceKey(choice)),
      matching: find.text(text),
    );

    testWidgets('das Erfundene gefunden: grün mit Haken, und „Richtig!“ steht '
        'über der Geschichte', (WidgetTester tester) async {
      await answer(tester, DailyFormat.odd, 'c2');
      expect(borderOf(tester, 'c2'), DailyPage.green);
      expect(inChoice('c2', '$symbolPlace Erfunden'), findsOneWidget);
      expect(findSymbolText('Richtig!'), findsOneWidget);
    });

    testWidgets('danebengetippt: das Erfundene ist trotzdem grün, meine Wahl '
        'nicht', (WidgetTester tester) async {
      await answer(tester, DailyFormat.odd, 'c1');
      expect(borderOf(tester, 'c2'), DailyPage.green);
      expect(borderOf(tester, 'c1'), isNot(DailyPage.green));
      expect(inChoice('c1', '$symbolPlace Dein Tipp'), findsOneWidget);
      // Der Vorleser hört, was Haken und Kreuz heißen.
      expect(
        find.bySemanticsLabel(RegExp('Dein Tipp: Nicht ganz')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Richtig: Erfunden')),
        findsOneWidget,
      );
      expect(findSymbolText('Richtig!'), findsNothing);
      expect(find.text('Erfunden war: Ja'), findsOneWidget);
    });

    testWidgets('auch bei „Stimmt oder nicht?“ steht das Ergebnis unten', (
      WidgetTester tester,
    ) async {
      await answer(tester, DailyFormat.trueFalse, 'c1');
      expect(find.text('Richtig ist: Ja'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await answer(tester, DailyFormat.trueFalse, 'c2');
      expect(findSymbolText('Richtig!'), findsOneWidget);
    });

    testWidgets('richtig geschätzt: die wahre Zahl steht trotzdem da', (
      WidgetTester tester,
    ) async {
      server.feedResult = DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(
          question: DailyQuestion(
            storyId: plain.storyId,
            versionId: plain.versionId,
            format: DailyFormat.estimate,
            teaser: plain.teaser,
            question: plain.question,
            minimum: 0,
            maximum: 1000,
            step: 10,
            unit: 'Stufen',
          ),
        ),
      );
      await pump(tester, page());
      await tester.tap(find.text('+'));
      await tester.pump();
      await tester.tap(find.text('Tipp abgeben'));
      await tester.pumpAndSettle();
      expect(
        findSymbolText('Richtig! Du: 540 · Wirklich: 306 Stufen'),
        findsOneWidget,
      );
    });

    testWidgets('wer überspringt, hat nichts falsch gemacht', (
      WidgetTester tester,
    ) async {
      await pump(tester, page());
      await tester.tap(find.byKey(DailyPage.skipKey));
      await tester.pumpAndSettle();
      expect(findSymbol(TextSymbols.cross), findsNothing);
    });
  });

  testWidgets('nach der Antwort vibriert das Handy, sonst nie (P131e)', (
    WidgetTester tester,
  ) async {
    // `daily-story.jsx:631`: ein Muster für richtig, eines für alles andere.
    final List<Object?> haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    for (final (String choice, String expected) in <(String, String)>[
      ('c2', 'HapticFeedbackType.successNotification'),
      ('c1', 'HapticFeedbackType.mediumImpact'),
    ]) {
      haptics.clear();
      await pump(tester, page());
      await tester.tap(find.byKey(DailyPage.choiceKey(choice)));
      await tester.pump();
      await tester.pump();
      expect(haptics, <String>[expected]);
      await tester.pumpWidget(const SizedBox());
    }

    haptics.clear();
    await pump(tester, page());
    await tester.tap(find.byKey(DailyPage.skipKey));
    await tester.pump();
    await tester.pump();
    expect(find.text('Titel h'), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testWidgets(
    'ohne Netz: Meldung statt Ladekreis, der Tipp bleibt, ein zweiter Versuch geht',
    (WidgetTester tester) async {
      await pump(tester, page());
      server.actionFailure = const DailyUnavailable(code: 'offline');
      await tester.tap(find.byKey(DailyPage.choiceKey('c1')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byKey(DailyPage.retryActionKey), findsOneWidget);

      server.actionFailure = null;
      await tester.tap(find.byKey(DailyPage.retryActionKey));
      await tester.pump();
      await tester.pump();
      expect(find.text('Titel h'), findsOneWidget);
      expect(server.calls.map((DailyCall c) => c.choiceId), <String?>[
        'c1',
        'c1',
      ]);
    },
  );

  testWidgets(
    'kommt der Feed nicht, gibt es einen Knopf statt eines Ladekreises',
    (WidgetTester tester) async {
      server.feedFailure = const DailyUnavailable(code: 'offline');
      await pump(tester, page());
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.byKey(DailyPage.retryLoadKey));
      await tester.pump();
      await tester.pump();
      expect(find.text('Frage h'), findsOneWidget);
    },
  );

  testWidgets('die Zeile im Reisebuch zeigt den Anreißer von heute', (
    WidgetTester tester,
  ) async {
    await pump(tester, Scaffold(body: DailyTodayRow(onOpen: () => closed++)));
    expect(find.text('Anreißer h'), findsOneWidget);
    await tester.tap(find.byKey(DailyTodayRow.rowKey));
    expect(closed, 1);
  });

  for (final (double width, double scale) in <(double, double)>[
    (390, 1),
    (320, 1),
    (390, 2),
  ]) {
    testWidgets('E-916: Der Pfeil klebt nicht am Titel und steht auf der '
        'Mitte, $width breit bei $scale', (WidgetTester tester) async {
      const String title = 'Ein Turm mit Verwandtschaft in London am Fluss';
      server.feedResult = DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(question: dailyQuestion('h', teaser: title)),
      );
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: DailyTodayRow(onOpen: () {}),
            ),
          ),
        ),
      );
      final Rect arrow = tester.getRect(find.text('›'));
      final Rect text = tester.getRect(find.text(title));
      expect(arrow.left - text.right, greaterThanOrEqualTo(8));
      expect(
        arrow.center.dy,
        closeTo(tester.getCenter(find.byKey(DailyTodayRow.rowKey)).dy, 0.5),
      );
    });
  }

  testWidgets('ist sie gelesen, sieht man den Haken und hört „Gelesen“ '
      '(E-841)', (WidgetTester tester) async {
    await pump(tester, page());
    await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
    await tester.pump();
    await tester.pump();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(DailyPage)),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(body: DailyTodayRow(onOpen: () {})),
        ),
      ),
    );
    await tester.pump();
    expect(findSymbol(TextSymbols.check), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(', Gelesen')), findsOneWidget);
  });

  testWidgets('ohne Geschichte für heute bleibt die Zeile weg', (
    WidgetTester tester,
  ) async {
    server.feedResult = DailyFeed(serverDay: FakeDailyRepository.day);
    await pump(tester, Scaffold(body: DailyTodayRow(onOpen: () {})));
    expect(find.byKey(DailyTodayRow.rowKey), findsNothing);
  });

  testWidgets('Barrierefreiheit: Frage und aufgelöste Karte (P20)', (
    WidgetTester tester,
  ) async {
    await pump(tester, page());
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);

    await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
    await tester.pump();
    await tester.pump();
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  group('Teilen (P94, J49)', () {
    Future<void> answer(WidgetTester tester) async {
      await tester.tap(find.byKey(DailyPage.choiceKey('c2')));
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byKey(DailyPage.shareKey),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // Unten liegt der Knopf „Nächste Geschichte“ darüber.
      await Scrollable.ensureVisible(
        tester.element(find.byKey(DailyPage.shareKey)),
        alignment: 0.4,
      );
      await tester.pump();
    }

    testWidgets('erst nach der Auflösung, dann Anreißer und Link, als Gast', (
      WidgetTester tester,
    ) async {
      // Wie in der PWA steht der Knopf in der Auflösung
      // (`daily-story.jsx:910-914`), und geteilt wird der Anreißer, nie die
      // Lösung. Ein Konto braucht es nicht: der Fake ist ein Gast.
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pump(tester, page(), sharer: sharer);
      expect(find.byKey(DailyPage.shareKey), findsNothing);

      await answer(tester);
      await tester.tap(find.byKey(DailyPage.shareKey));
      await tester.pump();

      final ShareMessage message = sharer.shared.single;
      expect(message.text, 'FACT · Geschichte des Tages: Anreißer h');
      expect(message.link.toString(), 'https://www.fact-guide.com/daily/h');
      expect(message.body, isNot(contains('Titel h')));
      expect(message.origin, isNotNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('mit Bild: Frage und eigenes Ergebnis (P131f)', (
      WidgetTester tester,
    ) async {
      final FakeLinkSharer sharer = FakeLinkSharer();
      final List<DailyShareCard> drawn = <DailyShareCard>[];
      await pump(
        tester,
        page(),
        sharer: sharer,
        renderer: (DailyShareCard card) async {
          drawn.add(card);
          return Uint8List.fromList(<int>[7]);
        },
      );
      await answer(tester);
      await tester.tap(find.byKey(DailyPage.shareKey));
      await tester.pump();

      expect(drawn.single.line, 'Ich lag richtig. Du auch?');
      expect(sharer.shared.single.image!.png, <int>[7]);
      expect(sharer.shared.single.image!.name, endsWith('.png'));
    });

    testWidgets('kommt kein Bild zustande, gehen Satz und Link (P131f)', (
      WidgetTester tester,
    ) async {
      final FakeLinkSharer sharer = FakeLinkSharer();
      await pump(
        tester,
        page(),
        sharer: sharer,
        renderer: (DailyShareCard card) => Completer<Uint8List>().future,
      );
      await answer(tester);
      await tester.tap(find.byKey(DailyPage.shareKey));
      // Ein zweiter Tipp beim Warten öffnet kein zweites Menü.
      await tester.tap(find.byKey(DailyPage.shareKey));
      await tester.pump(DailyShareButton.pictureTimeout);
      await tester.pump();

      expect(sharer.shared.single.image, isNull);
      expect(sharer.shared.single.link?.path, '/daily/h');
    });

    testWidgets('ohne Teilen-Menü: Text kopiert', (WidgetTester tester) async {
      final FakeLinkSharer sharer = FakeLinkSharer(
        outcome: ShareOutcome.copied,
      );
      await pump(tester, page(), sharer: sharer);
      await answer(tester);

      await tester.tap(find.byKey(DailyPage.shareKey));
      await tester.pump();
      await tester.pump();

      expect(find.text('Text kopiert'), findsOneWidget);
    });

    testWidgets('geht gar nichts, steht der Link selbst da', (
      WidgetTester tester,
    ) async {
      final FakeLinkSharer sharer = FakeLinkSharer(
        outcome: ShareOutcome.failed,
      );
      await pump(tester, page(), sharer: sharer);
      await answer(tester);

      await tester.tap(find.byKey(DailyPage.shareKey));
      await tester.pump();
      await tester.pump();

      expect(find.text('https://www.fact-guide.com/daily/h'), findsOneWidget);
    });
  });

  test('Zahlen wie toLocaleString', () {
    expect(numberText(4711, AppLanguage.de), '4.711');
    expect(numberText(1234567.5, AppLanguage.en), '1,234,567.5');
    expect(numberText(-12, AppLanguage.de), '-12');
  });
}
