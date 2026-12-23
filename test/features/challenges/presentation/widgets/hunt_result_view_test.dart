import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_result_view.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/unbroken_words.dart';

/// Der Ergebnisbildschirm, `HuntResultScreen` in
/// `02_Frontend/app/screen-challenge.jsx:2952-2977`. Schritt 39.
void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpResult(
    WidgetTester tester, {
    required HuntRun run,
    VoidCallback? onClose,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: Scaffold(
            body: HuntResultView(run: run, onClose: onClose ?? () {}),
          ),
        ),
      ),
    );
  }

  testWidgets('zeigt die gebuchten Coins, jeden Ausgang und die Dauer', (
    WidgetTester tester,
  ) async {
    final HuntRun run = HuntRun.start(_plan(stopCount: 4), startedAt: _start)
        .solveStop(0, coins: 10, at: _start)
        .addFactCoins(1, 10)
        .solveStop(1, coins: 0, at: _start)
        .missStop(2, at: _start)
        .skipStop(3, at: _start.add(const Duration(minutes: 37)));

    await pumpResult(tester, run: run);

    expect(tester.widget<Text>(find.byKey(HuntResultView.coinsKey)).data, '20');
    expect(find.text('COINS VERDIENT'), findsOneWidget);
    expect(find.text('2 von 4 Rätseln gelöst'), findsOneWidget);
    // Der Fakt der verpassten Station ist hier nicht gesammelt.
    expect(find.text('1 verpasst'), findsOneWidget);
    expect(find.text('1 übersprungen'), findsOneWidget);
    expect(find.text('Du warst 37 Minuten unterwegs'), findsOneWidget);
    expect(find.textContaining('Punkte'), findsNothing);
  });

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    final HuntRun run = HuntRun.start(_plan(stopCount: 4), startedAt: _start)
        .solveStop(0, coins: 10, at: _start)
        .solveStop(1, coins: 0, at: _start)
        .missStop(2, at: _start)
        .skipStop(3, at: _start.add(const Duration(minutes: 37)));
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets(name, (WidgetTester tester) async {
        await pumpResult(tester, run: run, theme: theme());
        final Evaluation r = await specifiedTextContrastGuideline.evaluate(
          tester,
        );
        expect(r.passed, isTrue, reason: r.reason);
      });
    }
  });

  testWidgets('große Schrift auf kleinem Gerät läuft nicht über', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpResult(
      tester,
      run: HuntRun.start(
        _plan(stopCount: 1),
        startedAt: _start,
      ).missStop(0, at: _start),
    );
    expect(tester.takeException(), isNull);
    expectNoBrokenWords(tester);
    await tester.ensureVisible(find.byKey(HuntResultView.closeKey));
  });

  testWidgets('„Fertig" ruft onClose', (WidgetTester tester) async {
    bool closed = false;
    await pumpResult(
      tester,
      run: HuntRun.start(_plan(stopCount: 1), startedAt: _start),
      onClose: () => closed = true,
    );

    await tester.tap(find.byKey(HuntResultView.closeKey));
    await tester.pump();

    expect(closed, isTrue);
  });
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
  coordinates: FactCoordinates(latitude: 48.0 + id, longitude: 11.0),
  puzzles: <FactPuzzle>[_puzzle()],
);

FactPuzzle _puzzle() => const FactPuzzle(
  question: 'Wie viele Löwen bewachen das Tor?',
  type: 'inschrift',
  confidence: 'curated',
);

final DateTime _start = DateTime(2026, 12, 16, 12);
