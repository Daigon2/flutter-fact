import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_genre_filter.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_setup_view.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/unbroken_words.dart';

/// Der Spielen-Reiter im Wortlaut und in den Maßen des Prototyps von heute
/// (P123, `SnjdSetupView` in `screen-challenge.jsx:385-830`).
void main() {
  setUpAll(loadAppFonts);

  Future<void> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 2400),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(body: ChallengeSetupView(onStart: (_, _, _) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double fontSize(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.fontSize!;

  testWidgets('Titel und Beschreibungen wie im Prototyp', (tester) async {
    await pump(tester);
    expect(find.text('Spielen'), findsOneWidget);
    expect(find.text('Challenge'), findsNothing);
    const String easy =
        'Pfeil und Entfernung zeigen dir den Weg. Gut für die erste Runde.';
    expect(find.text(easy), findsOneWidget);
    expect(
      find.text(
        'Nur die Entfernung, kein Pfeil. Für Neugierige, die sich gern '
        'umsehen.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Nur das Rätsel, keine Navigation. Pro Station kannst du Hinweise '
        'aufdecken.',
      ),
      findsOneWidget,
    );
    expect(find.text('30 Min.'), findsOneWidget);
    expect(find.text('BIS ZU 4 STATIONEN'), findsOneWidget);
    expect(fontSize(tester, easy), 14);
    expect(fontSize(tester, 'BIS ZU 4 STATIONEN'), 11);
    expect(fontSize(tester, 'Themen (optional)'), 14);
    expect(fontSize(tester, 'Mythos'), 11);
  });

  testWidgets('auf Englisch', (tester) async {
    await pump(tester, language: AppLanguage.en);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);
    expect(find.text('Topics (optional)'), findsOneWidget);
  });

  testWidgets('über dem Knopf steht, was noch fehlt', (tester) async {
    await pump(tester);
    const String both = 'Wähle oben Schwierigkeit und Dauer, dann geht es los.';
    expect(find.text(both), findsOneWidget);
    expect(fontSize(tester, both), 13);

    await tester.tap(
      find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.leicht)),
    );
    await tester.pump();
    expect(find.text(both), findsNothing);
    expect(
      find.text('Wähle oben noch, wie viel Zeit du hast.'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(ChallengeSetupView.durationKey(HuntDuration.thirty)),
    );
    await tester.pump();
    expect(find.byKey(ChallengeSetupView.missingKey), findsNothing);
  });

  testWidgets('was gewählt ist, hört man auch (P121, E-621)', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(tester);
    for (final Key key in <Key>[
      ChallengeSetupView.difficultyKey(PuzzleDifficulty.mittel),
      ChallengeSetupView.durationKey(HuntDuration.values.first),
      ChallengeGenreFilter.tileKey(FactTopic.myth),
    ]) {
      expect(
        tester.getSemantics(find.byKey(key)),
        isSemantics(
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
          hasTapAction: true,
        ),
        reason: '$key',
      );
      await tester.tap(find.byKey(key));
      await tester.pump();
      expect(
        tester.getSemantics(find.byKey(key)),
        isSemantics(isButton: true, isSelected: true),
        reason: '$key',
      );
    }
    handle.dispose();
  });

  testWidgets('„Alle Themen“ ist mit dem Finger zu treffen', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(ChallengeGenreFilter.tileKey(FactTopic.myth)));
    await tester.pump();
    expect(find.text('Alle Themen'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(ChallengeGenreFilter.clearKey)).height,
      greaterThanOrEqualTo(44),
    );
  });

  for (final (Size size, double scale) in <(Size, double)>[
    (const Size(390, 3000), 1),
    (const Size(320, 3000), 1),
    (const Size(390, 5000), 2),
    (const Size(320, 6000), 2),
    (const Size(320, 7000), 2.3),
  ]) {
    testWidgets('kein Wort bricht mittendrin, ${size.width} bei $scale', (
      tester,
    ) async {
      await pump(tester, size: size, scale: scale);
      await tester.tap(
        find.byKey(ChallengeGenreFilter.tileKey(FactTopic.myth)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
    });
  }
}
