import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pause_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_stop_list.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/unbroken_words.dart';

/// Der Pause-Bildschirm, `HuntPauseScreen` in
/// `02_Frontend/app/screen-challenge.jsx:2797-2895`. Schritt 39.
///
/// ## Der Rahmen
///
/// `MaterialApp` mit `FactTheme` über einem `Scaffold`, dasselbe Vorbild wie
/// `hunt_start_point_view_test.dart`. [HuntRun], Stadtname und beide
/// Rückrufe kommen als Parameter herein, `huntRunProvider` bleibt
/// unangetastet: nur `AppStrings` kommt über Riverpod.
void main() {
  Future<void> pumpPause(
    WidgetTester tester, {
    required HuntRun run,
    VoidCallback? onBackToMap,
    VoidCallback? onAbort,
    ValueChanged<int>? onOpenStory,
    List<int> collected = const <int>[],
    String? cityName = 'München',
    AppLanguage? language,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          if (collected.isNotEmpty)
            collectedFactsStoreProvider.overrideWithValue(
              InMemoryCollectedFactsStore(<FactId>[
                for (final int id in collected) FactId(id),
              ]),
            ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: Scaffold(
            body: HuntPauseView(
              run: run,
              cityName: cityName,
              onBackToMap: onBackToMap ?? () {},
              onAbort: onAbort ?? () {},
              onOpenStory: onOpenStory ?? (_) {},
            ),
          ),
        ),
      ),
    );
  }

  final AppStrings strings = AppStrings.of(AppLanguage.de);

  setUpAll(loadAppFonts);

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name, Stationsliste', (WidgetTester tester) async {
        tester.view
          ..physicalSize = const Size(390, 1600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpPause(tester, run: _mixedRun(), theme: theme());
        final Evaluation r = await specifiedTextContrastGuideline.evaluate(
          tester,
        );
        expect(r.passed, isTrue, reason: r.reason);
      });

      testWidgets('$name, Rückfrage', (WidgetTester tester) async {
        await pumpPause(tester, run: _mixedRun(), theme: theme());
        await tester.tap(find.byKey(HuntPauseView.abortButtonKey));
        await tester.pump();
        final Evaluation r = await specifiedTextContrastGuideline.evaluate(
          tester,
        );
        expect(r.passed, isTrue, reason: r.reason);
      });
    }
  });

  testWidgets('E-122: die Rückfrage verdunkelt den ganzen Bildschirm', (
    WidgetTester tester,
  ) async {
    // Am Emulator gesehen (P46): unter der Tab-Leiste blieb ein heller
    // Streifen, weil der Stapel nur so hoch war wie sein Inhalt.
    tester.view
      ..physicalSize = const Size(390, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPause(tester, run: _mixedRun());

    await tester.tap(find.byKey(HuntPauseView.abortButtonKey));
    await tester.pump();

    final Finder dimmer = find.byWidgetPredicate(
      (Widget w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).color == const Color(0xA6000000),
    );
    expect(tester.getSize(dimmer), const Size(390, 1600));
  });

  group('Unterzeile', () {
    final String difficulty =
        '${strings.text('challenge.difficulty')}: '
        '${strings.text('challenge.easy')}';

    testWidgets('E-337: die Stufe heißt wie bei der Auswahl', (
      WidgetTester tester,
    ) async {
      await pumpPause(tester, run: _mixedRun(), language: AppLanguage.en);
      expect(find.text('München · Difficulty: Visitor'), findsOneWidget);
      await pumpPause(tester, run: _mixedRun(), language: AppLanguage.de);
      expect(find.text('München · Schwierigkeit: Besucher'), findsOneWidget);
    });

    testWidgets('nennt Stadt und Schwierigkeit', (WidgetTester tester) async {
      await pumpPause(tester, run: _mixedRun(), cityName: 'Rom');
      expect(find.text('Rom · $difficulty'), findsOneWidget);
    });

    testWidgets('ohne Stadt steht nur die Schwierigkeit da', (
      WidgetTester tester,
    ) async {
      // `filter(Boolean)`, `screen-challenge.jsx:977`.
      await pumpPause(tester, run: _mixedRun(), cityName: null);
      expect(find.text(difficulty), findsOneWidget);
    });
  });

  testWidgets('die Kacheln zählen erledigte Stationen und gebuchte Coins', (
    WidgetTester tester,
  ) async {
    await pumpPause(tester, run: _mixedRun());

    // Gelöst und verpasst zählen, übersprungen nicht.
    expect(find.text('2/5'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('COINS'), findsOneWidget);
    // Keine Punkte (E-44) und keine laufende Uhr.
    expect(find.textContaining('PUNKTE'), findsNothing);
    expect(find.text('ZEIT'), findsNothing);
  });

  group('E-347: die Kacheln bei großer Schrift', () {
    Future<void> pumpAt(
      WidgetTester tester, {
      required double width,
      required double scale,
      required AppLanguage language,
    }) async {
      tester.view
        ..physicalSize = Size(width, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpPause(tester, run: _mixedRun(), language: language);
    }

    for (final AppLanguage language in AppLanguage.values) {
      for (final double width in <double>[320, 390]) {
        for (final double scale in <double>[1, 2, 2.3]) {
          testWidgets('kein Wort bricht in der Mitte, ${language.code}, '
              '$width breit, Schrift $scale', (WidgetTester tester) async {
            await pumpAt(
              tester,
              width: width,
              scale: scale,
              language: language,
            );
            final String stations = AppStrings.of(
              language,
            ).text('hunt.stat.stations').toUpperCase();
            for (final Finder f in <Finder>[
              find.text('2/5'),
              // Die Kachel und die Überschrift der Liste.
              find.text(stations).first,
              find.text(stations).last,
              find.text('COINS'),
            ]) {
              final RenderParagraph text = tester.renderObject(f);
              expect(
                text.getMinIntrinsicWidth(double.infinity),
                lessThanOrEqualTo(text.size.width),
                reason: text.text.toPlainText(),
              );
              // Nicht kleiner als eingestellt.
              expect(text.textScaler.scale(10), moreOrLessEquals(10 * scale));
            }
            expect(tester.takeException(), isNull);
            // E-348: auch „Schnitzeljagd“ in der Überschrift nicht.
            expectNoBrokenWords(tester);
          });
        }
      }
    }

    testWidgets('bei normaler Schrift nebeneinander und gleich breit', (
      WidgetTester tester,
    ) async {
      await pumpAt(tester, width: 320, scale: 1, language: AppLanguage.de);
      final Rect left = tester.getRect(find.text('2/5'));
      final Rect right = tester.getRect(find.text('20'));
      expect(left.top, right.top);
      // Zwei Kacheln je 135 Pixel, 10 dazwischen, ab Rand 20.
      expect(left.center.dx, moreOrLessEquals(87.5, epsilon: 0.5));
      expect(right.center.dx, moreOrLessEquals(232.5, epsilon: 0.5));
    });
  });

  testWidgets('Schriftgrößen und Tippflächen wie im Prototyp', (
    WidgetTester tester,
  ) async {
    await pumpPause(tester, run: _mixedRun());
    double sizeOf(Finder f) => tester.widget<Text>(f).style!.fontSize!;
    expect(sizeOf(find.textContaining('München · ')), 14);
    expect(sizeOf(find.text('STATIONEN').first), 11);
    expect(sizeOf(find.text('STATIONEN').last), 12);
    expect(sizeOf(find.text(strings.text('challenge.title'))), 26);
    expect(sizeOf(find.text(strings.text('hunt.abort'))), 14);
    expect(
      tester.getSize(find.byKey(HuntPauseView.abortButtonKey)).height,
      greaterThanOrEqualTo(44),
    );
    await tester.ensureVisible(find.byKey(HuntPauseView.abortButtonKey));
    await tester.tap(find.byKey(HuntPauseView.abortButtonKey));
    await tester.pump();
    expect(
      tester.getSize(find.byKey(HuntPauseView.cancelAbortKey)).height,
      greaterThanOrEqualTo(44),
    );
  });

  group('Die Stationsliste', () {
    for (final double scale in <double>[1, 3]) {
      testWidgets('E-337: zwischen Zeichen und Station ist Luft, '
          'Schrift $scale', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpPause(tester, run: _mixedRun());
        // Ein Bild und kein Schriftzeichen: „▶“ ist auf manchen Geräten ein
        // breites Emoji und klebte am Wort.
        final Rect icon = tester.getRect(find.byIcon(Icons.play_arrow_rounded));
        final Rect label = tester.getRect(find.text('Station 4 · aktuell'));
        expect(label.left - icon.right, greaterThanOrEqualTo(8));
        expect(icon.center.dy, inInclusiveRange(label.top, label.bottom));
      });
    }

    testWidgets('nur erledigte Stationen zeigen ihren Titel, die anderen einen '
        'Ersatztext', (WidgetTester tester) async {
      final HuntRun run = _mixedRun();

      await pumpPause(tester, run: run);

      // Anwesenheit des Titels an der gelösten Station …
      expect(find.text('Fakt 1'), findsOneWidget);
      // … und Abwesenheit an jeder anderen, **plus** der jeweils richtige
      // Ersatztext: ein Test, der nur die Abwesenheit des Titels prüft,
      // unterscheidet „nichts" nicht von „etwas anderem".
      expect(find.text('Fakt 2'), findsNothing);
      expect(find.text('Fakt 3'), findsOneWidget, reason: 'verpasst');
      expect(find.text('Fakt 4'), findsNothing);
      expect(find.text('Fakt 5'), findsNothing);
      expect(find.text('Station 2 · übersprungen'), findsOneWidget);
      expect(find.text('Station 4 · aktuell'), findsOneWidget);
      // Der Fakt von Station 3 ist nicht gesammelt, also steht das auch
      // nicht da.
      expect(find.text('Station verpasst'), findsOneWidget);
      expect(find.text('Rätsel verpasst, Fakt gesammelt'), findsNothing);
      expect(find.text('Station 5'), findsOneWidget);
    });

    testWidgets('auf Englisch trägt die gelöste Station ihren englischen '
        'Titel', (WidgetTester tester) async {
      // E-105: hier stand auch dann der deutsche.
      await pumpPause(tester, run: _mixedRun(), language: AppLanguage.en);

      expect(find.text('Fact 1'), findsOneWidget);
      expect(find.text('Fakt 1'), findsNothing);
    });

    testWidgets('E-520: gelöst und verpasst öffnen ihre Geschichte, '
        'offen und übersprungen nicht', (WidgetTester tester) async {
      final List<int> opened = <int>[];
      await pumpPause(
        tester,
        run: _mixedRun(),
        collected: <int>[1, 2, 3, 4, 5],
        onOpenStory: opened.add,
      );

      for (int i = 0; i < 5; i++) {
        final Finder row = find.byKey(HuntStopList.storyKey(i));
        expect(row, i == 0 || i == 2 ? findsOneWidget : findsNothing);
      }
      await tester.tap(find.text('Fakt 1'));
      await tester.tap(find.text('Fakt 3'));
      await tester.tap(find.text('Station 4 · aktuell'));
      expect(opened, <int>[1, 3]);
      expect(
        tester.getSemantics(find.byKey(HuntStopList.storyKey(0))),
        isSemantics(isButton: true, hint: 'Geschichte lesen'),
      );
      expect(
        tester.getSize(find.byKey(HuntStopList.storyKey(0))).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('E-520: verpasst und nicht gesammelt bleibt die Geschichte '
        'zu', (WidgetTester tester) async {
      await pumpPause(tester, run: _mixedRun());

      expect(find.byKey(HuntStopList.storyKey(0)), findsOneWidget);
      expect(find.byKey(HuntStopList.storyKey(2)), findsNothing);
    });

    testWidgets('nur gebuchte Coins stehen an der Station', (
      WidgetTester tester,
    ) async {
      await pumpPause(tester, run: _mixedRun());

      expect(find.text('+20 Coins'), findsOneWidget);
      expect(find.textContaining('+'), findsOneWidget);
    });
  });

  group('Die Knöpfe', () {
    testWidgets('E-522: der Weg weiter nennt die Station, zu der er führt', (
      WidgetTester tester,
    ) async {
      final HuntRun run = HuntRun.start(_plan(stopCount: 3), startedAt: _start);
      await pumpPause(tester, run: run);
      expect(find.text('Weiter zu Station 1'), findsOneWidget);
      await pumpPause(tester, run: run.skipStop(0, at: _start));
      expect(find.text('Weiter zu Station 2'), findsOneWidget);
    });

    testWidgets('„Weiter zu Station …“ ruft onBackToMap', (
      WidgetTester tester,
    ) async {
      bool tapped = false;
      await pumpPause(
        tester,
        run: HuntRun.start(_plan(stopCount: 1), startedAt: _start),
        onBackToMap: () => tapped = true,
      );

      await tester.tap(find.byKey(HuntPauseView.backToMapKey));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets(
      '„Schnitzeljagd beenden“ ruft onAbort nicht sofort, sondern erst nach der '
      'Rückfrage',
      (WidgetTester tester) async {
        bool aborted = false;
        await pumpPause(
          tester,
          run: HuntRun.start(_plan(stopCount: 1), startedAt: _start),
          onAbort: () => aborted = true,
        );

        await tester.tap(find.byKey(HuntPauseView.abortButtonKey));
        await tester.pump();
        expect(aborted, isFalse, reason: 'noch keine Bestätigung');
        expect(find.text(strings.text('hunt.abort.confirm')), findsOneWidget);

        await tester.tap(find.byKey(HuntPauseView.confirmAbortKey));
        await tester.pump();

        expect(aborted, isTrue);
      },
    );

    testWidgets('„Weiterspielen“ schließt die Rückfrage ohne onAbort', (
      WidgetTester tester,
    ) async {
      bool aborted = false;
      await pumpPause(
        tester,
        run: HuntRun.start(_plan(stopCount: 1), startedAt: _start),
        onAbort: () => aborted = true,
      );

      await tester.tap(find.byKey(HuntPauseView.abortButtonKey));
      await tester.pump();
      await tester.tap(find.byKey(HuntPauseView.cancelAbortKey));
      await tester.pump();

      expect(aborted, isFalse);
      expect(find.text(strings.text('hunt.abort.confirm')), findsNothing);
    });
  });
}

/// Fünf Stationen: gelöst mit 20 Coins, übersprungen, verpasst, die aktuelle,
/// offen.
HuntRun _mixedRun() {
  HuntRun run = HuntRun.start(_plan(stopCount: 5), startedAt: _start);
  run = run.solveStop(0, coins: 20, at: _start);
  run = run.skipStop(1, at: _start);
  run = run.missStop(2, at: _start);
  expect(run.currentStopIndex, 3, reason: 'Vorbedingung der Testdaten');
  return run;
}

HuntPlan _plan({required int stopCount}) {
  return HuntPlan(
    stops: <HuntStop>[
      for (int i = 1; i <= stopCount; i++)
        HuntStop(fact: _fact(i), puzzle: _puzzle()),
    ],
    difficulty: PuzzleDifficulty.leicht,
    duration: HuntDuration.thirty,
  );
}

Fact _fact(int id) => Fact(
  id: FactId(id),
  content: FactText(title: 'Fakt $id'),
  translations: <String, FactText>{'en': FactText(title: 'Fact $id')},
  coordinates: FactCoordinates(latitude: 48.0 + id, longitude: 11.0),
  puzzles: <FactPuzzle>[_puzzle()],
);

FactPuzzle _puzzle() => const FactPuzzle(
  question: 'Wie viele Löwen bewachen das Tor?',
  type: 'inschrift',
  confidence: 'curated',
);

final DateTime _start = DateTime(2026, 12, 16, 12);
