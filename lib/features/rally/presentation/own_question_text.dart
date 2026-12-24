/// Wie man eine eigene Frage und ihre Lösung liest, im Planer wie nach dem
/// Spiel.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';

/// Die Lösung von [question], leer, solange keine dasteht.
String ownSolutionText(OwnQuestion question, AppStrings strings) {
  String number(PlanNumber? value) =>
      value == null ? '' : planNumberText(value, strings.language);
  return switch (question.solution) {
    ChoiceSolution(:final List<String> choices, :final int? correct)
        when correct != null && correct < choices.length =>
      choices[correct],
    ChoiceSolution() => '',
    // Weitere Schreibweisen wären nur Futter für Haarspalterei.
    TextSolution(:final List<String> accepted) => accepted.firstOrNull ?? '',
    NumberSolution(:final PlanNumber? value, :final PlanNumber? tolerance)
        when tolerance != null && tolerance.thousandths > 0 =>
      strings.text(
        'rally.own.solution.range',
        params: <String, String>{
          'n': number(value),
          'range': number(tolerance),
        },
      ),
    NumberSolution(:final PlanNumber? value) => number(value),
    EstimateSolution(:final PlanNumber? value) => number(value),
  };
}

/// „Richtig ist: Den Ring“, `null` ohne Lösung.
String? solutionLine(OwnQuestion question, AppStrings strings) {
  final String solution = ownSolutionText(question, strings);
  return solution.isEmpty
      ? null
      : strings.text(
          'rally.own.solution',
          params: <String, String>{'answer': solution},
        );
}
