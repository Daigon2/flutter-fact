import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_sheet.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/fact_puzzle_section.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_hint_panel.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../../../support/text_contrast.dart';
import '../../../support/text_layout.dart';
import '../../../support/unbroken_words.dart';
import '../fake_puzzle_repository.dart';

const Puzzle _text = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Welche Hausnummer steht über der Tür?',
  type: 'inschrift',
);

const Puzzle _choice = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Wer wohnte hier?',
  type: 'mcq',
  choices: <PuzzleChoice>[
    PuzzleChoice(id: 'c1', label: 'Eine Bäckerin'),
    PuzzleChoice(id: 'c2', label: 'Ein Physiker'),
  ],
);

/// Das Rätsel auf dem Bildschirm: was der Nutzer sieht, wenn der Server so oder
/// so antwortet.
void main() {
  late FakePuzzleRepository repository;
  late String? account;
  late DateTime now;
  late ProviderContainer container;
  final AppStrings strings = AppStrings.of(AppLanguage.de);

  final String noReply = strings.text(
    'puzzle.noReply',
    params: <String, String>{'button': strings.text('puzzle.answer')},
  );

  setUpAll(loadAppFonts);
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  setUp(() {
    repository = FakePuzzleRepository();
    account = 'anna';
    now = DateTime(2026, 12, 16, 12);
  });

  Future<void> pumpBody(
    WidgetTester tester,
    Widget body, {
    ThemeData? theme,
  }) async {
    container = ProviderContainer(
      overrides: [
        puzzleRepositoryProvider.overrideWithValue(repository),
        progressRepositoryProvider.overrideWithValue(const _Progress()),
        progressionAccountProvider.overrideWith((ref) => account),
        puzzleClockProvider.overrideWith(
          (ref) =>
              () => now,
        ),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          restorationScopeId: 'test',
          theme: theme ?? FactTheme.light(),
          home: Scaffold(body: body),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> pumpView(
    WidgetTester tester, {
    Puzzle puzzle = _text,
    VoidCallback? onSignIn,
    VoidCallback? onSkip,
    ThemeData? theme,
  }) {
    repository.puzzles.putIfAbsent('de', () => <Puzzle>[puzzle]);
    return pumpBody(
      tester,
      theme: theme,
      PuzzleView(
        factId: 7,
        puzzleId: 'p1',
        number: 1,
        onClose: () {},
        onSignIn: onSignIn ?? () {},
        onSkip: onSkip,
        outcome: (BuildContext context, {required bool solved}) =>
            Text(solved ? 'Ausgang: gelöst' : 'Ausgang: gesperrt'),
      ),
    );
  }

  Future<void> tapSubmit(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(PuzzleView.submitKey));
    await tester.tap(find.byKey(PuzzleView.submitKey));
    await tester.pump();
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), text);
    await tester.pump();
    await tapSubmit(tester);
  }

  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  /// Räumt die App ab und öffnet sie wieder, mit leerem Arbeitsspeicher.
  Future<void> killAndReopen(
    WidgetTester tester,
    Future<void> Function() open,
  ) async {
    final TestRestorationData data = await tester.getRestorationData();
    await tester.pumpWidget(const SizedBox());
    await tester.restoreFrom(data);
    await open();
    await tester.pumpAndSettle();
  }

  group('räumt Android die App ab (P121, E-726)', () {
    setUp(
      () => repository.onSubmit = (_) async => throw const PuzzleUnavailable(),
    );

    testWidgets('steht die getippte Antwort danach wieder da', (tester) async {
      await pumpView(tester);
      await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'vier');
      await tester.pump();

      await killAndReopen(tester, () => pumpView(tester));

      expect(typed(tester), 'vier');
      await tapSubmit(tester);
      expect(repository.answers.single.answer, 'vier');
    });

    testWidgets('ebenso die gewählte', (tester) async {
      await pumpView(tester, puzzle: _choice);
      await tester.tap(find.byKey(PuzzleAnswerInput.optionKey('c2')));
      await tester.pump();

      await killAndReopen(tester, () => pumpView(tester, puzzle: _choice));

      await tapSubmit(tester);
      expect(repository.answers.single.answer, 'c2');
    });

    testWidgets('sieht ein anderes Konto sie nicht', (tester) async {
      await pumpView(tester);
      await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'vier');
      await tester.pump();

      account = 'berta';
      await killAndReopen(tester, () => pumpView(tester));

      expect(typed(tester), isEmpty);
    });
  });

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    /// Hoch genug für alles ohne Scrollen: Text unter dem Rand des
    /// Scrollbereichs prüft die Kontrastprüfung nicht (P66).
    void useTallSurface(WidgetTester tester) {
      tester.view
        ..physicalSize = const Size(390 * 3, 1400 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }

    Future<void> expectReadable(WidgetTester tester) async {
      final Evaluation r = await specifiedTextContrastGuideline.evaluate(
        tester,
      );
      expect(r.passed, isTrue, reason: r.reason);
    }

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name, Frage mit Tipp-Knopf', (tester) async {
        useTallSurface(tester);
        repository.hintList = const <PuzzleHint>[
          PuzzleHint(number: 1, price: 5, isOpen: false),
        ];
        await pumpView(tester, theme: theme());
        expect(find.byKey(PuzzleHintPanel.buttonKey), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, Auswahl', (tester) async {
        useTallSurface(tester);
        await pumpView(tester, puzzle: _choice, theme: theme());
        await expectReadable(tester);
      });

      testWidgets('$name, richtig mit Erklärung', (tester) async {
        useTallSurface(tester);
        repository.onSubmit = (_) async =>
            right(explanation: 'Seit 1920 steht sie dort.');
        await pumpView(tester, theme: theme());
        await answer(tester, '16');
        expect(find.textContaining('Richtig!'), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, falsch mit Rest', (tester) async {
        useTallSurface(tester);
        repository.onSubmit = (_) async => wrong();
        await pumpView(tester, theme: theme());
        await answer(tester, '17');
        expect(find.text(strings.text('puzzle.tryAgain')), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, gesperrt', (tester) async {
        useTallSurface(tester);
        repository.onSubmit = (_) async =>
            wrong(left: 0, lockedUntil: DateTime(2026, 12, 17, 12, 5).toUtc());
        await pumpView(tester, theme: theme());
        await answer(tester, '17');
        expect(find.text('Ausgang: gesperrt'), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, ohne Netz', (tester) async {
        useTallSurface(tester);
        repository.onSubmit = (_) async => throw const PuzzleUnavailable();
        await pumpView(tester, theme: theme());
        await answer(tester, '16');
        expect(find.text(noReply), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, offener Tipp', (tester) async {
        useTallSurface(tester);
        repository
          ..hintList = const <PuzzleHint>[
            PuzzleHint(number: 1, price: 0, isOpen: false),
            PuzzleHint(number: 2, price: 5, isOpen: false),
          ]
          ..onReveal = (_) async => const PuzzleHintPurchase(
            number: 1,
            text: 'Schau hoch.',
            paidCoins: 0,
            coinBalance: 0,
          );
        await pumpView(tester, theme: theme());
        await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
        await tester.pump();
        await tester.pump();
        expect(find.text('Schau hoch.'), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, als Gast', (tester) async {
        useTallSurface(tester);
        account = null;
        await pumpView(tester, theme: theme());
        expect(find.byKey(PuzzleView.signInKey), findsOneWidget);
        await expectReadable(tester);
      });
    }
  });

  group('Antworten', () {
    testWidgets('richtig: Coins und Erklärung des Servers', (tester) async {
      repository.onSubmit = (_) async =>
          right(explanation: 'Seit 1920 steht sie dort.');
      await pumpView(tester);
      await answer(tester, '16');

      expect(find.textContaining('Richtig!'), findsOneWidget);
      expect(find.textContaining('+10 Coins'), findsOneWidget);
      expect(find.text('Seit 1920 steht sie dort.'), findsOneWidget);
      expect(find.text('Ausgang: gelöst'), findsOneWidget);
      expect(find.byKey(PuzzleView.submitKey), findsNothing);
    });

    testWidgets('schon gelöst: keine Coins versprochen', (tester) async {
      repository.onSubmit = (_) async => right(coins: 0, already: true);
      await pumpView(tester);
      await answer(tester, '16');

      expect(
        find.textContaining(strings.text('puzzle.alreadySolved')),
        findsOneWidget,
      );
      expect(find.textContaining('+'), findsNothing);
    });

    testWidgets('früher gelöst: steht sofort da, ohne Eingabe und ohne '
        'Coins (E-134)', (tester) async {
      await pumpView(tester);
      expect(find.byKey(PuzzleView.submitKey), findsOneWidget);

      container.read(puzzleProgressProvider('anna').notifier).complete(
        const <PuzzleProgress>[PuzzleProgress(puzzleId: 'p1', isSolved: true)],
      );
      await tester.pump();

      expect(
        find.textContaining(strings.text('puzzle.solved')),
        findsOneWidget,
      );
      expect(
        find.textContaining(strings.text('puzzle.alreadySolved')),
        findsOneWidget,
      );
      expect(find.textContaining('+'), findsNothing);
      expect(find.byKey(PuzzleView.submitKey), findsNothing);
      expect(find.text('Ausgang: gelöst'), findsOneWidget);
    });

    testWidgets('falsch mit Rest: noch einmal, die Eingabe bleibt', (
      tester,
    ) async {
      repository.onSubmit = (_) async => wrong();
      await pumpView(tester);
      await answer(tester, '17');

      expect(find.text(strings.text('puzzle.tryAgain')), findsOneWidget);
      expect(typed(tester), '17');
      expect(find.textContaining('Ausgang'), findsNothing);
    });

    testWidgets('falsch ohne Rest: gesperrt mit Uhrzeit', (tester) async {
      final DateTime until = DateTime(2026, 12, 17, 12, 5);
      repository.onSubmit = (_) async =>
          wrong(left: 0, lockedUntil: until.toUtc());
      await pumpView(tester);
      await answer(tester, '17');

      expect(find.textContaining('Leider nicht richtig.'), findsOneWidget);
      expect(find.textContaining('Morgen ab 12:05 Uhr'), findsOneWidget);
      expect(find.text('Ausgang: gesperrt'), findsOneWidget);
      expect(find.byKey(PuzzleView.submitKey), findsNothing);
    });

    testWidgets('nach der Sperre verspricht nichts einen Restversuch', (
      tester,
    ) async {
      repository.onSubmit = (_) async =>
          wrong(left: 0, lockedUntil: DateTime(2026, 12, 16, 13).toUtc());
      await pumpView(tester);
      await answer(tester, '17');
      now = DateTime(2026, 12, 16, 14);
      container.invalidate(puzzleClockProvider);
      await tester.pump();

      expect(find.byKey(PuzzleView.submitKey), findsOneWidget);
      expect(find.text(strings.text('puzzle.tryAgain')), findsNothing);
    });

    testWidgets('während der Auswertung steht kein Urteil da', (tester) async {
      final Completer<PuzzleAnswerResult> pending =
          Completer<PuzzleAnswerResult>();
      repository.onSubmit = (_) => pending.future;
      await pumpView(tester);
      await answer(tester, '16');

      expect(find.text(strings.text('puzzle.checking')), findsOneWidget);
      expect(find.byKey(PuzzleView.messageKey), findsNothing);
      await tester.tap(find.byKey(PuzzleView.submitKey));
      expect(repository.answers, hasLength(1));
      pending.complete(right());
      await tester.pump();
    });

    testWidgets('ohne Netz: Meldung, Eingabe bleibt, dieselbe Kennung', (
      tester,
    ) async {
      repository.onSubmit = (_) async => throw const PuzzleUnavailable();
      await pumpView(tester);
      await answer(tester, '16');

      expect(find.text(noReply), findsOneWidget);
      expect(typed(tester), '16');

      repository.onSubmit = (_) async => right();
      await tapSubmit(tester);
      expect(find.textContaining('Richtig!'), findsOneWidget);
      expect(
        repository.answers[0].operationId,
        repository.answers[1].operationId,
      );
    });

    testWidgets('überholte Fassung: neue Frage und ein Satz dazu', (
      tester,
    ) async {
      repository.onSubmit = (_) async {
        repository.puzzles['de'] = const <Puzzle>[
          Puzzle(
            id: 'p1',
            versionId: 'v2',
            languageCode: 'de',
            question: 'Welche Zahl steht über der linken Tür?',
            type: 'inschrift',
          ),
        ];
        throw const PuzzleOutdated();
      };
      await pumpView(tester);
      await answer(tester, '16');
      await tester.pump();

      expect(
        find.text('Welche Zahl steht über der linken Tür?'),
        findsOneWidget,
      );
      expect(find.text(strings.text('puzzle.outdated')), findsOneWidget);
    });

    testWidgets('Auswahl: geschickt wird die Kennung, nicht der Text', (
      tester,
    ) async {
      repository.onSubmit = (_) async => right();
      await pumpView(tester, puzzle: _choice);

      await tester.tap(find.byKey(PuzzleView.submitKey));
      expect(repository.answers, isEmpty, reason: 'nichts gewählt');

      await tester.tap(find.text('Ein Physiker'));
      await tester.pump();
      await tapSubmit(tester);
      expect(repository.answers.single.answer, 'c2');
    });

    testWidgets('Zähler und Kompass schicken Zahl und Richtung', (
      tester,
    ) async {
      repository.onSubmit = (_) async => wrong();
      await pumpView(
        tester,
        puzzle: const Puzzle(
          id: 'p1',
          versionId: 'v1',
          languageCode: 'de',
          question: 'Wie viele?',
          type: 'tap-counter',
        ),
      );
      await tester.tap(find.byKey(PuzzleAnswerInput.tapKey));
      await tester.pump();
      await tester.tap(find.byKey(PuzzleAnswerInput.tapKey));
      await tester.pump();
      await tapSubmit(tester);
      expect(repository.answers.last.answer, '2');

      repository.puzzles['de'] = const <Puzzle>[
        Puzzle(
          id: 'p1',
          versionId: 'v3',
          languageCode: 'de',
          question: 'Wohin?',
          type: 'kompass',
        ),
      ];
      container.invalidate(factPuzzlesProvider);
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.byKey(PuzzleAnswerInput.optionKey('NE')));
      await tester.tap(find.byKey(PuzzleAnswerInput.optionKey('NE')));
      await tester.pump();
      await tapSubmit(tester);
      expect(repository.answers.last.answer, 'NE');
    });
  });

  group('Konto', () {
    testWidgets('ein Gast sieht die Frage und den Weg zum Konto (P121)', (
      tester,
    ) async {
      account = null;
      int signIns = 0;
      await pumpView(tester, onSignIn: () => signIns++);

      expect(find.text(_text.question), findsOneWidget);
      expect(find.byKey(PuzzleAnswerInput.fieldKey), findsNothing);
      expect(find.byKey(PuzzleHintPanel.buttonKey), findsNothing);
      expect(find.text('Konto erstellen'), findsOneWidget);
      expect(find.text('Anmelden'), findsNothing);
      await tester.tap(find.byKey(PuzzleView.signInKey));
      expect(signIns, 1);
    });

    testWidgets('nach dem Kontowechsel ist nichts vom anderen Konto zu sehen', (
      tester,
    ) async {
      repository
        ..onSubmit = ((_) async => right(explanation: 'Annas Erklärung'))
        ..hintList = const <PuzzleHint>[
          PuzzleHint(number: 1, price: 0, isOpen: true, text: 'Annas Tipp'),
        ];
      await pumpView(tester);
      await answer(tester, '16');
      expect(find.text('Annas Erklärung'), findsOneWidget);

      account = 'ben';
      container.invalidate(progressionAccountProvider);
      await tester.pump();

      expect(find.text('Annas Erklärung'), findsNothing);
      expect(find.byKey(PuzzleView.messageKey), findsNothing);
      expect(typed(tester), isEmpty);
    });
  });

  group('Tipps', () {
    /// Beschriftung und Satz in beiden Sprachen (J78).
    const Map<AppLanguage, String> reward = <AppLanguage, String>{
      AppLanguage.de: 'Ohne Tipp bringt dir das Rätsel 10 Coins.',
      AppLanguage.en: 'Without a hint, the puzzle earns you 10 coins.',
    };
    const Map<AppLanguage, ({String first, String more, String cost})> wording =
        <AppLanguage, ({String first, String more, String cost})>{
          AppLanguage.de: (
            first: 'Tipp anzeigen',
            more: 'Noch einen Tipp anzeigen',
            cost: 'Jeder Tipp senkt deine Belohnung um 3 Coins.',
          ),
          AppLanguage.en: (
            first: 'Show a hint',
            more: 'Show another hint',
            cost: 'Each hint lowers your reward by 3 coins.',
          ),
        };

    for (final MapEntry<AppLanguage, ({String first, String more, String cost})>
        entry
        in wording.entries) {
      testWidgets('${entry.key.code}: der Knopf ohne „kostenlos“, darunter '
          'der Satz zur Belohnung', (tester) async {
        tester.view
          ..physicalSize = const Size(390 * 3, 1400 * 3)
          ..devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        repository
          ..puzzles['en'] = const <Puzzle>[
            Puzzle(
              id: 'p1',
              versionId: 'v1',
              languageCode: 'en',
              question: 'Which number is above the door?',
              type: 'inschrift',
            ),
          ]
          ..hintList = const <PuzzleHint>[
            PuzzleHint(number: 1, price: 0, isOpen: false),
            PuzzleHint(number: 2, price: 0, isOpen: false),
          ]
          ..onReveal = (sent) async => PuzzleHintPurchase(
            number: sent.number,
            text: 'T${sent.number}',
            paidCoins: 0,
            coinBalance: 0,
          );
        await pumpView(tester);
        unawaited(
          container.read(appLanguageProvider.notifier).select(entry.key),
        );
        await tester.pump();
        await tester.pump();

        // Bevor jemand gefragt hat.
        expect(findSymbolText(entry.value.first), findsOneWidget);
        expect(find.text(entry.value.cost), findsOneWidget);
        expect(find.text(reward[entry.key]!), findsOneWidget);

        // Einer offen, einer zu.
        await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
        await tester.pump();
        await tester.pump();
        expect(findSymbolText(entry.value.more), findsOneWidget);
        expect(find.text(entry.value.cost), findsOneWidget);
        expect(find.text(reward[entry.key]!), findsNothing);

        // Alle offen: kein Knopf, also auch kein Satz.
        await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
        await tester.pump();
        await tester.pump();
        expect(find.byKey(PuzzleHintPanel.buttonKey), findsNothing);
        expect(find.text(entry.value.cost), findsNothing);
      });
    }

    testWidgets('kein Satz, wo der nächste Tipp nichts mehr abzieht', (
      tester,
    ) async {
      // 10, 7, 4, 1: nach dem dritten Tipp ist der Mindestlohn erreicht. Der
      // Server erlaubt mehr als drei, und beim vierten wäre der Satz falsch.
      repository.hintList = const <PuzzleHint>[
        PuzzleHint(number: 1, price: 0, isOpen: true, text: 'A'),
        PuzzleHint(number: 2, price: 0, isOpen: true, text: 'B'),
        PuzzleHint(number: 3, price: 0, isOpen: true, text: 'C'),
        PuzzleHint(number: 4, price: 5, isOpen: false),
      ];
      await pumpView(tester);
      await tester.pump();

      expect(find.byKey(PuzzleHintPanel.buttonKey), findsOneWidget);
      expect(find.byKey(PuzzleHintPanel.rewardNoteKey), findsNothing);
    });

    testWidgets('ein schon geholter Tipp steht gleich wieder da (P121)', (
      tester,
    ) async {
      repository.hintList = const <PuzzleHint>[
        PuzzleHint(number: 1, price: 0, isOpen: true, text: 'Zähl die Bögen.'),
        PuzzleHint(number: 2, price: 0, isOpen: false),
      ];
      await pumpView(tester);
      await tester.pump();

      expect(find.text('Zähl die Bögen.'), findsOneWidget);
      expect(repository.reveals, isEmpty);
    });

    testWidgets('der erste kostenlose kommt mit einem Tipp', (tester) async {
      repository
        ..hintList = const <PuzzleHint>[
          PuzzleHint(number: 1, price: 0, isOpen: false),
        ]
        ..onReveal = (_) async => const PuzzleHintPurchase(
          number: 1,
          text: 'Schau nach oben.',
          paidCoins: 0,
          coinBalance: 0,
        );
      await pumpView(tester);
      await tester.ensureVisible(find.byKey(PuzzleHintPanel.buttonKey));
      await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
      await tester.pump();
      await tester.pump();

      expect(find.text('Schau nach oben.'), findsOneWidget);
      expect(find.byKey(PuzzleHintPanel.buttonKey), findsNothing);
    });

    testWidgets('kostet er etwas, steht erst der Preis da', (tester) async {
      repository
        ..hintList = const <PuzzleHint>[
          PuzzleHint(number: 1, price: 5, isOpen: false),
        ]
        ..onReveal = (_) async => const PuzzleHintPurchase(
          number: 1,
          text: 'Schau nach oben.',
          paidCoins: 5,
          coinBalance: 45,
        );
      await pumpView(tester);
      await tester.ensureVisible(find.byKey(PuzzleHintPanel.buttonKey));
      await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
      await tester.pump();
      await tester.pump();

      expect(repository.reveals, isEmpty);
      final Finder buy = findSymbolText('Tipp anzeigen für 5 $symbolPlace');
      expect(buy, findsOneWidget);
      expect(
        find.descendant(of: buy, matching: find.byType(AppCoin)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Tipp anzeigen für 5 Coins'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(PuzzleHintPanel.buttonKey));
      await tester.pump();
      await tester.pump();
      expect(repository.reveals.single.shownPrice, 5);
      expect(find.text('Schau nach oben.'), findsOneWidget);
    });
  });

  group('Laden und Sprache', () {
    testWidgets('umschalten lädt die andere Fassung', (tester) async {
      repository.puzzles['en'] = const <Puzzle>[
        Puzzle(
          id: 'p1',
          versionId: 'v1',
          languageCode: 'en',
          question: 'Which number is above the door?',
          type: 'inschrift',
        ),
      ];
      await pumpView(tester);
      unawaited(
        container.read(appLanguageProvider.notifier).select(AppLanguage.en),
      );
      await tester.pump();
      await tester.pump();

      expect(repository.loads, <(int, String)>[(7, 'de'), (7, 'en')]);
      expect(find.text('Which number is above the door?'), findsOneWidget);
      expect(find.text(_text.question), findsNothing);
    });

    testWidgets('gibt es sie nicht, steht das da, und die Jagd geht weiter', (
      tester,
    ) async {
      repository.puzzles['de'] = const <Puzzle>[];
      int skips = 0;
      await pumpView(tester, onSkip: () => skips++);

      expect(find.text(strings.text('puzzle.notInLanguage')), findsOneWidget);
      await tester.tap(find.byKey(PuzzleView.skipKey));
      expect(skips, 1);
    });

    testWidgets('Ladefehler: Knopf lädt noch einmal', (tester) async {
      repository.loadError = const PuzzleUnavailable();
      await pumpView(tester);
      expect(
        find.textContaining(strings.text('puzzle.loadFailed')),
        findsOneWidget,
      );

      repository.loadError = null;
      await tester.tap(find.byKey(PuzzleView.retryKey));
      await tester.pump();
      await tester.pump();
      expect(find.text(_text.question), findsOneWidget);
    });
  });

  group('Wie im Prototyp (P123)', () {
    testWidgets('ohne Antwort ist der Knopf grau, mit Antwort rot', (
      tester,
    ) async {
      await pumpView(tester);
      expect(find.byType(PrimaryButton), findsNothing);
      expect(find.text(strings.text('puzzle.answer')), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(PuzzleView.submitKey)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      final double top = tester.getTopLeft(find.byKey(PuzzleView.submitKey)).dy;

      await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'vier');
      await tester.pump();
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(PuzzleView.submitKey)).dy, top);
    });

    testWidgets('der Tipp-Knopf hat einen gestrichelten Rand', (tester) async {
      await pumpView(tester);
      final CustomPaint paint = tester.widget<CustomPaint>(
        find
            .ancestor(
              of: find.byKey(PuzzleHintPanel.buttonKey),
              matching: find.byType(CustomPaint),
            )
            .first,
      );
      expect(paint.foregroundPainter, isA<DashedBorderPainter>());
    });

    testWidgets('größte Schrift auf 320 Pixeln bricht kein Wort', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 1600)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpView(tester, onSkip: () {});
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
    });

    testWidgets('Schrift 3,0 auf 320 Pixeln: „Deine Antwort“ steht ganz da', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 1600)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpView(tester, puzzle: _text, onSkip: () {});
      expect(find.byKey(PuzzleAnswerInput.fieldKey), findsOneWidget);
      expect(labelsCutOff(), isEmpty);
    });
  });

  group('Bedienbarkeit', () {
    for (final Puzzle puzzle in <Puzzle>[_text, _choice]) {
      testWidgets('große Schrift, ${puzzle.type}: alles erreichbar', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(360, 640)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpView(tester, puzzle: puzzle, onSkip: () {});
        for (final Key key in <Key>[
          PuzzleView.submitKey,
          PuzzleHintPanel.buttonKey,
          PuzzleView.skipKey,
        ]) {
          await tester.ensureVisible(find.byKey(key));
          await tester.tap(find.byKey(key), warnIfMissed: true);
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('die Tastatur verdeckt weder Feld noch Knopf', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpView(tester);
      await tester.ensureVisible(find.byKey(PuzzleAnswerInput.fieldKey));
      await tester.tap(find.byKey(PuzzleAnswerInput.fieldKey));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      const double keyboardTop = 640 - 300;
      expect(
        tester.getRect(find.byKey(PuzzleAnswerInput.fieldKey)).bottom,
        lessThanOrEqualTo(keyboardTop),
      );
      expect(
        tester.getRect(find.byKey(PuzzleView.submitKey)).bottom,
        lessThanOrEqualTo(keyboardTop),
      );
    });

    testWidgets('eine Auswahl ist für die Sprachausgabe eine Auswahl', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpView(tester, puzzle: _choice);
      await tester.tap(find.text('Ein Physiker'));
      await tester.pump();

      expect(
        tester.getSemantics(find.byKey(PuzzleAnswerInput.optionKey('c2'))),
        isSemantics(
          label: 'Ein Physiker',
          isButton: true,
          hasCheckedState: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      handle.dispose();
    });
  });

  group('Abschnitt in der Akte', () {
    Future<void> pumpSection(
      WidgetTester tester, {
      void Function(Puzzle, {required int number})? onOpen,
    }) => pumpBody(
      tester,
      FactPuzzleSection(factId: 7, onOpen: onOpen ?? (_, {required number}) {}),
    );

    testWidgets('nennt Art und öffnet, verrät die Frage aber nicht', (
      tester,
    ) async {
      repository.puzzles['de'] = const <Puzzle>[_text];
      (String, int)? opened;
      await pumpSection(
        tester,
        onOpen: (Puzzle puzzle, {required int number}) =>
            opened = (puzzle.id, number),
      );

      expect(find.text(_text.question), findsNothing);
      await tester.tap(find.byKey(FactPuzzleSection.rowKey('p1')));
      expect(opened, ('p1', 1));
    });

    testWidgets('leicht steht oben, ohne Stufe zuletzt', (tester) async {
      Puzzle of(String id, PuzzleDifficulty? difficulty) => Puzzle(
        id: id,
        versionId: id,
        languageCode: 'de',
        question: 'Frage',
        difficulty: difficulty,
      );
      repository.puzzles['de'] = <Puzzle>[
        of('ohne', null),
        of('schwer', PuzzleDifficulty.schwer),
        of('leicht', PuzzleDifficulty.leicht),
      ];
      await pumpSection(tester);
      double top(String id) =>
          tester.getTopLeft(find.byKey(FactPuzzleSection.rowKey(id))).dy;
      expect(top('leicht'), lessThan(top('schwer')));
      expect(top('schwer'), lessThan(top('ohne')));
    });

    testWidgets('ohne Rätsel bleibt er weg', (tester) async {
      await pumpSection(tester);
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('ein gesperrtes Rätsel sagt, ab wann es wieder geht (E-638)', (
      tester,
    ) async {
      repository
        ..puzzles['de'] = const <Puzzle>[_text]
        ..onSubmit = (_) async => wrong(
          left: 0,
          lockedUntil: now.add(const Duration(hours: 2)).toUtc(),
        );
      await pumpSection(tester);
      const String locked = 'Ab 14:00 Uhr darfst du es wieder versuchen.';
      expect(find.text(locked), findsNothing);

      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider((account: 'anna', puzzleId: 'p1')).notifier,
      )..setDraft('17');
      await notifier.submit(_text);
      await tester.pump();
      expect(find.text(locked), findsOneWidget);
    });

    testWidgets('gelöst gilt nur für das Konto, das gelöst hat', (
      tester,
    ) async {
      repository
        ..puzzles['de'] = const <Puzzle>[_text]
        ..onSubmit = (_) async => right();
      await pumpSection(tester);
      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider((account: 'anna', puzzleId: 'p1')).notifier,
      )..setDraft('16');
      await notifier.submit(_text);
      await tester.pump();
      expect(findSymbolText(strings.text('puzzle.solved')), findsOneWidget);

      account = 'ben';
      container.invalidate(progressionAccountProvider);
      await tester.pump();
      expect(findSymbolText(strings.text('puzzle.solved')), findsNothing);
    });
  });

  group('der letzte Versuch nach einem Neustart (E-637)', () {
    const String oneLeft = 'Du hast noch einen Versuch.';

    Future<void> pumpAfterStart(
      WidgetTester tester, {
      required int left,
    }) async {
      await pumpView(tester);
      container.read(puzzleProgressProvider('anna').notifier).complete(
        <PuzzleProgress>[
          PuzzleProgress(puzzleId: 'p1', isSolved: false, attemptsLeft: left),
        ],
      );
      await tester.pump();
    }

    testWidgets('steht da, solange nichts ausgewertet ist', (tester) async {
      repository.onSubmit = (_) async => right();
      await pumpAfterStart(tester, left: 1);
      expect(find.text(oneLeft), findsOneWidget);

      await answer(tester, '16');
      expect(find.text(oneLeft), findsNothing);
    });

    testWidgets('steht nicht da, solange alle Versuche frei sind', (
      tester,
    ) async {
      await pumpAfterStart(tester, left: 2);
      expect(find.text(oneLeft), findsNothing);
    });

    testWidgets('nach einer falschen Antwort nur der Satz dazu', (
      tester,
    ) async {
      repository.onSubmit = (_) async => wrong(left: 1);
      await pumpAfterStart(tester, left: 2);
      await answer(tester, '17');
      expect(find.text(strings.text('puzzle.tryAgain')), findsOneWidget);
      expect(find.text(oneLeft), findsNothing);
    });
  });

  testWidgets('geschlossen wird über den Knopf im Kopf', (tester) async {
    await pumpView(tester);
    expect(find.byKey(PuzzleSheet.closeButtonKey), findsOneWidget);
  });
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 50, xp: 0, score: 0);
}
