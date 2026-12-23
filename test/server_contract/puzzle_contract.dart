import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Rätsel beantworten, Hinweise öffnen, einmal belohnt werden.
void puzzleContract(World Function() world) {
  late Device dora;

  /// Nur Rätsel mit getippter Antwort. Die Reihenfolge ist nach jedem
  /// `db reset` eine andere, und bei Auswahl oder Zahl ist „ganz falsch“ für
  /// den Server unlesbar statt falsch.
  late List<Solution> withHints;

  setUpAll(() async {
    dora = await world().person('dora');
    withHints = world().solutions
        .where(
          (Solution s) =>
              s.language == 'de' && s.kind == 'text' && s.hints >= 3,
        )
        .toList();
  });

  Future<PuzzleAnswerResult> answer(Solution solution, [String? text]) =>
      dora.puzzles.submitAnswer(
        versionId: solution.versionId,
        languageCode: solution.language,
        answer: text ?? solution.answer,
        operationId: newOperationId(),
      );

  Future<PuzzleHintPurchase> reveal(Solution solution, int number) =>
      dora.puzzles.revealHint(
        versionId: solution.versionId,
        languageCode: solution.language,
        number: number,
        shownPrice: 0,
        operationId: newOperationId(),
      );

  for (int hints = 0; hints <= 3; hints++) {
    final int coins = <int>[10, 7, 4, 1][hints];
    test('mit $hints Hinweisen bringt ein Rätsel $coins Münzen', () async {
      // Je Zahl von Hinweisen ein eigenes Rätsel.
      final Solution solution = withHints[hints];
      final List<PuzzleHint> closed = await dora.puzzles.hints(
        versionId: solution.versionId,
        languageCode: solution.language,
      );
      expect(closed.map((PuzzleHint h) => h.isOpen), everyElement(isFalse));
      expect(closed.map((PuzzleHint h) => h.text), everyElement(isNull));
      for (int number = 1; number <= hints; number++) {
        final PuzzleHintPurchase opened = await reveal(solution, number);
        expect(opened.text, isNotEmpty);
        expect(opened.paidCoins, 0);
      }
      final List<PuzzleHint> after = await dora.puzzles.hints(
        versionId: solution.versionId,
        languageCode: solution.language,
      );
      expect(after.where((PuzzleHint h) => h.isOpen), hasLength(hints));

      final int before = (await dora.progress.read(dora.id)).coinBalance;
      final PuzzleAnswerResult solved = await answer(solution);
      expect(solved.correct, isTrue);
      expect(solved.creditedCoins, coins);
      expect(solved.coinBalance, before + coins);
      expect(solved.explanation, isNotEmpty);

      final PuzzleAnswerResult again = await answer(solution);
      expect(again.alreadySolved, isTrue);
      expect(again.creditedCoins, 0);
      expect((await dora.progress.read(dora.id)).coinBalance, before + coins);
    });
  }

  test('jede Art von Antwort wird auf Deutsch und Englisch erkannt', () async {
    final Set<String> used = <String>{
      for (final Solution s in withHints.take(7)) s.versionId,
    };
    for (final String language in <String>['de', 'en']) {
      for (final String kind in <String>['choice', 'text', 'count']) {
        final Solution? solution = world().solutions
            .where(
              (Solution s) =>
                  s.kind == kind &&
                  s.language == language &&
                  !used.contains(s.versionId),
            )
            .firstOrNull;
        if (solution == null) {
          // Der Seed hat nicht von jeder Art zwei.
          continue;
        }
        used.add(solution.versionId);
        expect(
          (await answer(solution)).correct,
          isTrue,
          reason: '$kind $language',
        );
      }
    }
  });

  test(
    'ein Hinweis kommt nur der Reihe nach und zum gezeigten Preis',
    () async {
      final Solution solution = withHints[4];
      await expectLater(reveal(solution, 2), throwsA(isA<PuzzleUnavailable>()));
      await expectLater(
        dora.puzzles.revealHint(
          versionId: solution.versionId,
          languageCode: solution.language,
          number: 1,
          shownPrice: 5,
          operationId: newOperationId(),
        ),
        throwsA(isA<PuzzleHintPriceChanged>()),
      );
      await expectLater(
        reveal(solution, 99),
        throwsA(isA<PuzzleNotAvailable>()),
      );
    },
  );

  test('falsche Antworten zählen herunter bis zur Sperre', () async {
    final Solution solution = withHints[5];
    PuzzleAnswerResult wrong = await answer(solution, 'ganz falsch');
    expect(wrong.correct, isFalse);
    expect(wrong.explanation, isNull);
    expect(wrong.creditedCoins, 0);
    for (int i = 0; i < 5 && wrong.lockedUntilUtc == null; i++) {
      expect(wrong.attemptsLeft, greaterThan(0));
      wrong = await answer(solution, 'wieder falsch $i');
    }
    expect(wrong.attemptsLeft, 0);
    final DateTime until = wrong.lockedUntilUtc!;
    expect(until.isUtc, isTrue);
    expect(until.isAfter(DateTime.now().toUtc()), isTrue);
    await expectLater(
      answer(solution),
      throwsA(
        isA<PuzzleAttemptsExhausted>().having(
          (PuzzleAttemptsExhausted f) =>
              f.lockedUntilUtc?.difference(until).abs(),
          'lockedUntilUtc',
          lessThan(const Duration(seconds: 1)),
        ),
      ),
    );

    final List<PuzzleProgress> progress = await dora.puzzles.myProgress();
    final DateTime now = DateTime.now().toUtc();
    final Iterable<PuzzleProgress> locked = progress.where(
      (PuzzleProgress p) => !p.isSolved,
    );
    expect(locked.single.isDoneAt(now), isTrue);
    expect(
      progress.where((PuzzleProgress p) => p.isSolved).length,
      greaterThanOrEqualTo(4),
    );
  });

  test('was der Server nicht kennt oder nicht lesen kann', () async {
    final Solution solution = withHints[6];
    await expectLater(
      dora.puzzles.submitAnswer(
        versionId: newOperationId(),
        languageCode: 'de',
        answer: 'egal',
        operationId: newOperationId(),
      ),
      throwsA(isA<PuzzleNotAvailable>()),
    );
    await expectLater(
      answer(solution, 'x' * 1001),
      throwsA(isA<PuzzleAnswerUnreadable>()),
    );
    await expectLater(
      dora.puzzles.submitAnswer(
        versionId: solution.versionId,
        languageCode: 'fr',
        answer: 'egal',
        operationId: newOperationId(),
      ),
      throwsA(isA<PuzzleNotAvailable>()),
    );
  });
}
