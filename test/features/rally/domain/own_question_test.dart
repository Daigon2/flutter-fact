// Eigene Fragen als Daten: Art, Lösung, leer oder nicht (R15).
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const OwnQuestion empty = OwnQuestion(
    question: '',
    solution: OwnSolution.unset,
  );

  test('Leer ist nur, wo gar nichts steht', () {
    expect(empty.isBlank, isTrue);
    expect(empty.kind, isNull);
    expect(empty.copyWith(question: 'Wo?').isBlank, isFalse);
    expect(empty.copyWith(hint: 'Links').isBlank, isFalse);
    expect(
      empty.copyWith(solution: const TextSolution(<String>[''])).isBlank,
      isTrue,
    );
    expect(
      empty
          .copyWith(solution: const EstimateSolution(PlanNumber.whole(3)))
          .isBlank,
      isFalse,
    );
  });

  test('Andere Art, dieselbe Antwort: Niemand tippt sie zweimal', () {
    const TextSolution word = TextSolution(<String>['Hamburg', 'HH']);
    expect(
      word.as(AnswerKind.choice),
      const ChoiceSolution(<String>['Hamburg', ''], correct: 0),
    );
    expect(
      const ChoiceSolution(<String>[
        'Rot',
        'Blau',
      ], correct: 1).as(AnswerKind.text),
      const TextSolution(<String>['Blau']),
    );
    expect(
      const NumberSolution(
        PlanNumber.whole(12),
        tolerance: PlanNumber.whole(1),
      ).as(AnswerKind.estimate),
      const EstimateSolution(PlanNumber.whole(12)),
    );
    expect(word.as(AnswerKind.text), same(word));
    expect(OwnSolution.unset.as(AnswerKind.text).kind, AnswerKind.text);
  });

  test('Eine Schätzfrage hat keinen Hinweis, sie hat nur einen Versuch', () {
    final OwnQuestion asked = empty.copyWith(
      question: 'Wie viele?',
      hint: 'Viele',
    );
    expect(asked.hint, 'Viele');
    expect(
      asked.copyWith(solution: const EstimateSolution(null)).hint,
      isEmpty,
    );
  });
}
